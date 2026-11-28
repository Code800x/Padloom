#include "reader.hpp"
#include <libusb-1.0/libusb.h>
#include <QTemporaryFile>
#include <cerrno>
#include <cstdio>
#include <cstring>
#include <string_view>
#include <unistd.h>

using namespace padloom;

static void printIdentity(const Reading &reading) {
    const auto [model, major, minor, slot] = reading.header;
    std::printf("Modelo %u, firmware %u.%u.%u.%u\n", model, major >> 4, major & 15, minor >> 4, minor & 15);
}

static int reportError(int rc, bool summary) {
    std::fprintf(stderr, "Consulta USB: %s\n", libusb_error_name(rc));
    if (rc == LIBUSB_ERROR_ACCESS) return 3;
    if (rc == LIBUSB_ERROR_NO_DEVICE) return 4;
    if (rc == LIBUSB_ERROR_NOT_SUPPORTED && summary) return 5;
    return 1;
}

static int exportProfile(const Reading &first, const char *destination) {
    Reading second;
    if (int rc = readController(Query::profile, second)) return reportError(rc, false);
    const auto bytes = first.profile.encode();
    if (first.header != second.header || bytes != second.profile.encode()) {
        std::fputs("As duas leituras divergiram.\n", stderr);
        return 1;
    }
    // Publish only a complete file, with exclusive creation even for concurrent exports.
    QTemporaryFile temp(QFile::decodeName(destination) + ".XXXXXX");
    if (!temp.open() || temp.write(reinterpret_cast<const char *>(bytes.data()), bytes.size()) != bytes.size()
        || !temp.flush()) {
        std::fprintf(stderr, "Falha ao salvar: %s\n", qPrintable(temp.errorString()));
        return 1;
    }
    if (::link(QFile::encodeName(temp.fileName()).constData(), destination) != 0) {
        std::fprintf(stderr, "Falha ao criar %s: %s\n", destination, std::strerror(errno));
        return 1;
    }
    printIdentity(first);
    std::printf("Slot informado: %u\nPerfil verificado: %zu bytes em %s\n", first.header[3], bytes.size(), destination);
    return 0;
}

int main(int argc, char **argv) {
    std::string_view command = argc > 1 ? argv[1] : "";
    if (argc == 3 && (command == "testar-m1" || command == "restaurar-m1" ||
                      command == "testar-m2" || command == "restaurar-m2")) {
        QFile file(QFile::decodeName(argv[2]));
        if (!file.open(QIODevice::ReadOnly)) {
            std::fprintf(stderr, "Backup: %s\n", qPrintable(file.errorString()));
            return 1;
        }
        ProfileBytes bytes;
        if (file.size() != bytes.size() || file.read(reinterpret_cast<char *>(bytes.data()), bytes.size()) != bytes.size()) {
            std::fputs("Backup incompleto.\n", stderr);
            return 1;
        }
        ProfileV31 original;
        if (ProfileV31::decode(bytes, original) != ProfileStatus::ok) {
            std::fputs("Formato de backup desconhecido.\n", stderr);
            return 1;
        }
        auto button = command.ends_with("m2") ? GamepadButton::m2 : GamepadButton::m1;
        auto action = command.starts_with("testar-") ? MappingAction::apply : MappingAction::restore;
        if (int rc = testMapping(button, original, action)) return reportError(rc, false);
        std::puts(action == MappingAction::apply ? (button == GamepadButton::m1 ? "Slot 1: M1 → A confirmado." : "Slot 1: M2 → A confirmado.") : "Slot 1: original confirmado.");
        return 0;
    }
    bool exporting = argc == 3 && command == "exportar";
    Query query;
    if (argc == 1) query = Query::identify;
    else if (argc == 2 && command == "perfil") query = Query::fragments;
    else if (exporting || (argc == 2 && (command == "resumo" || command == "backup"))) query = Query::profile;
    else {
        std::fputs("Uso: vader4 [perfil|resumo|backup|exportar DESTINO|testar-m1 BACKUP|restaurar-m1 BACKUP|testar-m2 BACKUP|restaurar-m2 BACKUP]\n", stderr);
        return 2;
    }
    Reading reading;
    if (int rc = readController(query, reading)) return reportError(rc, command == "resumo");
    if (exporting) return exportProfile(reading, argv[2]);
    if (query == Query::profile) {
        auto bytes = reading.profile.encode();
        std::span<const Byte> data = bytes;
        if (command == "resumo") data = data.subspan(nameOffset, 2 * reading.profile.name.size());
        if (std::fwrite(reading.header.data(), 1, reading.header.size(), stdout) != reading.header.size()
            || std::fwrite(data.data(), 1, data.size(), stdout) != data.size() || std::fflush(stdout)) return 1;
        return 0;
    }
    printIdentity(reading);
    if (query == Query::fragments) {
        std::printf("Slot informado: %u\nFragmentos distintos recebidos: %u\n", reading.header[3], reading.fragments.count());
        const auto &parts = reading.fragments.entries();
        for (std::size_t i = 0; i < parts.size(); ++i) {
            if (!parts[i]) continue;
            std::printf("%03zu ", i);
            for (auto byte : *parts[i]) std::printf("%02x", byte);
            std::puts("");
        }
    }
    return 0;
}
