#include "reader.hpp"
#include "partial_write.hpp"
#include <libusb-1.0/libusb.h>
#include <chrono>
#include <cstring>
#include <algorithm>
#include <cstdio>
#include <numeric>
#include <thread>

namespace padloom {
using Clock = std::chrono::steady_clock;
using namespace std::chrono_literals;

static int sendPacket(libusb_device_handle *h, Packet packet) {
    packet.back() = std::accumulate(packet.begin(), packet.end()-1, 0);
    int n = 0;
    int rc = libusb_interrupt_transfer(h, 0x05, packet.data(), packet.size(), &n, 500);
    return rc ? rc : n == packet.size() ? 0 : LIBUSB_ERROR_IO;
}

static int request(libusb_device_handle *h, Byte command, Byte arg) {
    return sendPacket(h, {0xa5, command, arg});
}

static int receive(libusb_device_handle *h, int command, unsigned char report[64], Clock::time_point end, int minimumSize = 27, int alternate = -1) {
    while (Clock::now() < end) {
        int n = 0;
        int rc = libusb_interrupt_transfer(h, 0x81, report, 64, &n, 100);
        if (rc == LIBUSB_ERROR_TIMEOUT) continue;
        if (rc) return rc;
        if (n >= minimumSize && report[14] == 0xa5 && (report[15] == command || report[15] == alternate)) return 0;
    }
    return LIBUSB_ERROR_TIMEOUT;
}



static int inspect(libusb_device_handle *h, Query query, Reading &reading, int requestedSlot = -1) {
    unsigned char r[64];
    int rc = request(h, 0x10, 0);
    if (!rc) rc = receive(h, 0x10, r, Clock::now() + 2s);
    if (rc) return rc;
    reading.header = {r[16], r[22], r[21], 0};
    if (query == Query::identify) return 0;
    if (r[16] != 85 && r[16] != 91 && r[16] != 105) return LIBUSB_ERROR_NOT_SUPPORTED;
    rc = request(h, 0x20, 0);
    if (!rc) rc = receive(h, 0x20, r, Clock::now() + 2s);
    if (rc) return rc;
    unsigned slot = r[16];
    if (slot > 3) return LIBUSB_ERROR_IO;
    if (requestedSlot>=0) slot=requestedSlot;
    reading.header[3] = static_cast<Byte>(slot+1);
    rc = request(h, 0x21, slot);
    if (rc) return rc;
    auto &parts = reading.fragments;
    Clock::time_point end = Clock::now() + 2500ms;
    while ((rc = receive(h, 0x22, r, end)) == 0) {
        if (!parts.add(r[16], std::span{r}.subspan<17, 10>())) return LIBUSB_ERROR_IO;
        if (parts.count()==84 && parts.assemble(reading.profile)==ProfileStatus::ok) return 0;
    }
    if (rc != LIBUSB_ERROR_TIMEOUT || !parts.count()) return rc;
    if (query == Query::fragments) return 0;
    auto status = parts.assemble(reading.profile);
    if (status == ProfileStatus::unknownFormat) return LIBUSB_ERROR_NOT_SUPPORTED;
    return status == ProfileStatus::ok ? 0 : LIBUSB_ERROR_IO;
}

template<class Operation>
static int withController(Operation operation) {
    libusb_context *ctx;
    int rc = libusb_init(&ctx);
    if (rc) return rc;
    libusb_device **devices = nullptr;
    ssize_t n = libusb_get_device_list(ctx,&devices);
    rc = n < 0 ? static_cast<int>(n) : LIBUSB_ERROR_NO_DEVICE;
    for (ssize_t i=0; i<n; ++i) {
        libusb_device_descriptor d;
        if (libusb_get_device_descriptor(devices[i],&d) || d.idVendor!=0x045e || d.idProduct!=0x028e) continue;
        libusb_device_handle *h = nullptr;
        int opened = libusb_open(devices[i],&h);
        if (opened) {
            if (rc == LIBUSB_ERROR_NO_DEVICE || opened == LIBUSB_ERROR_ACCESS) rc = opened;
            continue;
        }
        unsigned char product[64];
        int len = libusb_get_string_descriptor_ascii(h,d.iProduct,product,sizeof product);
        if (len!=14 || memcmp(product,"Flydigi VADER4",14)) { libusb_close(h); if (len < 0 && rc == LIBUSB_ERROR_NO_DEVICE) rc = len; continue; }
        rc = libusb_set_auto_detach_kernel_driver(h,1);
        if (!rc) rc = libusb_claim_interface(h,0);
        if (!rc) {
            rc = operation(h);
            int release = libusb_release_interface(h,0);
            if (!rc) rc=release;
        }
        libusb_close(h);
        break;
    }
    if (devices) libusb_free_device_list(devices,1);
    libusb_exit(ctx);
    return rc;
}

// Reopen the interface and restart the entire read after a transient USB fault.
template<class Operation>
static int readWithRetry(Operation operation) {
    constexpr unsigned attempts = 3;
    for (unsigned attempt = 1; ; ++attempt) {
        int rc = withController(operation);
        if (attempt == attempts || (rc != LIBUSB_ERROR_IO && rc != LIBUSB_ERROR_TIMEOUT))
            return rc;
        std::this_thread::sleep_for(150ms * attempt);
    }
}

int readController(Query query, Reading &reading) {
    return readWithRetry([&](auto *h) {
        reading = {};
        return inspect(h, query, reading);
    });
}

static int writeMapping(libusb_device_handle *h, const MappingRun &run) {
    Byte report[64]{};
    int rc = sendPacket(h, run.start);
    if (!rc) rc = receive(h, 0x23, report, Clock::now() + 2s, 17);
    for (unsigned i = 0; !rc && i < run.count; ++i) {
        rc = sendPacket(h, run.data[i]);
        if (!rc) rc = receive(h, 0x24, report, Clock::now() + 2s, 19);
    }
    return rc;
}

static int subcommand(libusb_device_handle *h, Packet packet, Byte (&reply)[64],
                      int minimum, Clock::duration timeout) {
    int rc = sendPacket(h, packet);
    if (rc) return rc;
    const auto deadline = Clock::now() + timeout;
    do {
        rc = receive(h, 0x50, reply, deadline, minimum);
        if (rc) return rc;
    } while (reply[16] != packet[2]);
    return 0;
}

static int checkActiveSlot(libusb_device_handle *h, Byte slot) {
    Byte reply[64]{};
    int rc=request(h,0x20,0);
    if (!rc) rc=receive(h,0x20,reply,Clock::now()+2s);
    return rc ? rc : reply[16]==slot ? 0 : LIBUSB_ERROR_BUSY;
}

static int prepareSlot(libusb_device_handle *h, const Reading &current, const ProfileBytes &observed) {
    const Byte slot=current.header[3]-1;
    Byte reply[64]{};
    int rc=subcommand(h,{0xa5,0x50,0x02,slot},reply,20,2s);
    if (rc) return rc;
    if (reply[17]!=observed[versionOffset] || reply[18]!=observed[versionOffset+1])
        return LIBUSB_ERROR_BUSY;
    // Firmware 6.9.3.3 may report zero here even when a different slot is active.
    if (current.header[2]==0x33) return checkActiveSlot(h,slot);
    return reply[19]==slot ? 0 : LIBUSB_ERROR_BUSY;
}

static void waitForFlash(const Reading &current) {
    // On 6.9.3.3 the save acknowledgement arrives before the write completes.
    // Reloading the active slot immediately can bring back the previous profile.
    if (current.header[2]==0x33) std::this_thread::sleep_for(8500ms);
}

static int saveMapping(libusb_device_handle *h, const Reading &current, const ProfileBytes &observed,
                  const ProfileBytes &target, Reading &active) {
    const Byte slot = current.header[3]-1;
    const auto run = profilePackets(slot, observed, target);
    Byte reply[64]{};
    int rc = prepareSlot(h,current,observed);
    if (rc) return rc;
    if (run.count) {
        rc = writeMapping(h, run);
        if (rc) return rc;
    }
    if (observed != target) {
        if (current.header[2]==0x33 && (rc=checkActiveSlot(h,slot))) return rc;
        rc = subcommand(h, {0xa5, 0x50, 0x03, target[versionOffset], target[versionOffset+1]}, reply, 18, 10s);
        if (rc) return rc;
        if (reply[17] != 1) {
            std::fputs("O controle recusou salvar o perfil.\n", stderr);
            return LIBUSB_ERROR_IO;
        }
        std::fputs("Salvamento do perfil reconhecido pelo controle.\n", stderr);
        waitForFlash(current);
    }
    Reading persisted;
    rc = inspect(h, Query::profile, persisted);
    if (rc) return rc;
    if (persisted.header != current.header) return LIBUSB_ERROR_NOT_SUPPORTED;
    const auto beforeActivation = persisted.profile.encode();
    if (beforeActivation != target) return LIBUSB_ERROR_IO;
    rc = subcommand(h, {0xa5, 0x50, 0x05, slot}, reply, 17, 2s);
    if (rc) return rc;
    std::fputs("Ativação do perfil reconhecida pelo controle.\n", stderr);

    rc = inspect(h, Query::profile, active);
    if (rc) return rc;
    if (active.header != current.header) return LIBUSB_ERROR_NOT_SUPPORTED;
    const auto activeBytes = active.profile.encode();
    return activeBytes == target ? 0 : LIBUSB_ERROR_IO;
}

static int readLightBlock(libusb_device_handle *h, Byte slot, Lights &block) {
    int rc = request(h, 0x26, slot);
    if (rc) return rc;
    Fragments parts;
    Byte report[64]{};
    const auto end = Clock::now()+2500ms;
    while (parts.count()<50) {
        rc = receive(h, 0x27, report, end);
        if (rc) return rc;
        if (report[16]>=50 || !parts.add(report[16],std::span{report}.subspan<17,10>())) return LIBUSB_ERROR_IO;
    }
    for (int i=0;i<50;++i) std::ranges::copy(*parts.entries()[i],block.begin()+10*i);
    return 0;
}

static int checkSnapshot(libusb_device_handle *h, const Reading &profile) {
    Reading actual;
    int rc = inspect(h,Query::profile,actual);
    if (rc) return rc;
    return actual.header==profile.header && actual.profile.encode()==profile.profile.encode() ? 0 : LIBUSB_ERROR_BUSY;
}

int readLights(const Reading &profile, Lights &lights) {
    if (!supportedProfile(profile)) return LIBUSB_ERROR_NOT_SUPPORTED;
    return readWithRetry([&](auto *h) -> int {
        int rc=checkSnapshot(h,profile);
        return rc ? rc : readLightBlock(h,profile.header[3]-1,lights);
    });
}

int saveLights(const Reading &profile, const Lights &original, const Lights &edited, Reading &verified) {
    if (!supportedProfile(profile) || original[0]!=0 || original[1]!=2 || original[7]<1 ||
        original[7]>16 || original[7]!=edited[7]) return LIBUSB_ERROR_NOT_SUPPORTED;
    return withController([&](auto *h) -> int {
        int rc=checkSnapshot(h,profile);
        if (rc) return rc;
        const Byte slot=profile.header[3]-1;
        Lights actual{};
        rc=readLightBlock(h,slot,actual);
        if (rc || actual!=original) return rc ? rc : LIBUSB_ERROR_BUSY;
        if (actual==edited) { verified=profile; return 0; }
        Byte report[64]{};
        auto bytes=profile.profile.encode();
        rc=prepareSlot(h,profile,bytes);
        if (rc) return rc;
        // In classic XInput a config write must precede the LED write.
        auto sendBlock=[&](Packet start, Byte code, std::span<const Byte> block) -> int {
            int status=sendPacket(h,start);
            if (!status) status=receive(h,start[1],report,Clock::now()+2s,17,start[1]==0x25 ? 0x23 : -1);
            for (unsigned i=0; !status && i<block.size()/10; ++i) {
                Packet packet{0xa5,code};
                std::copy_n(block.begin()+10*i,10,packet.begin()+2);
                packet[12]=0xa0; packet[13]=i;
                status=sendPacket(h,packet);
                if (!status) status=receive(h,code,report,Clock::now()+2s,17);
            }
            return status;
        };
        rc=sendBlock({0xa5,0x25,84,0xa0,slot},0x24,bytes);
        if (rc) return rc;
        std::this_thread::sleep_for(500ms);
        rc=sendBlock({0xa5,0x2a,slot,50},0x29,edited);
        if (rc) return rc;
        auto next=static_cast<std::uint16_t>((bytes[225]<<8 | bytes[226])+1);
        bytes[225]=next>>8; bytes[226]=static_cast<Byte>(next);
        if (profile.header[2]==0x33 && (rc=checkActiveSlot(h,slot))) return rc;
        rc=subcommand(h,{0xa5,0x50,3,bytes[225],bytes[226]},report,18,10s);
        if (rc || report[17]!=1) return rc ? rc : LIBUSB_ERROR_IO;
        waitForFlash(profile);
        rc=subcommand(h,{0xa5,0x50,5,slot},report,17,2s);
        if (!rc) rc=inspect(h,Query::profile,verified);
        if (rc) return rc;
        if (verified.header!=profile.header) return LIBUSB_ERROR_IO;
        const auto returned=verified.profile.encode();
        // Some firmware keeps the mapping version when saving the separate LED block.
        if (returned!=bytes && returned!=profile.profile.encode()) {
            std::fputs("O perfil mudou durante a gravação de iluminação.\n",stderr);
            return LIBUSB_ERROR_IO;
        }
        rc=readLightBlock(h,slot,actual);
        return rc ? rc : actual==edited ? 0 : LIBUSB_ERROR_IO;
    });
}

// Reading a non-active slot can change the firmware's working selection.
int previewSlot(const Reading &active, int slot, Reading &preview) {
    if (!supportedProfile(active) || slot < 1 || slot > 4) return LIBUSB_ERROR_INVALID_PARAM;
    return withController([&](auto *handle) -> int {
        int rc = checkSnapshot(handle, active);
        if (rc) return rc;
        rc = inspect(handle, Query::profile, preview, slot - 1);
        Byte ack[64]{};
        int restored = subcommand(handle, {0xa5, 0x50, 5, static_cast<Byte>(active.header[3]-1)}, ack, 17, 2s);
        if (!restored) restored = checkSnapshot(handle, active);
        return restored ? restored : rc;
    });
}

int listSlots(const Reading &original, ProfileList &profiles,const std::function<void(int)> &progress) {
    if (!supportedProfile(original)) return LIBUSB_ERROR_NOT_SUPPORTED;
    return withController([&](auto *h)->int {
        int rc=checkSnapshot(h,original);
        if (rc) return rc;
        for (int slot=0;slot<4;++slot) {
            if (progress) progress(slot+1);
            if (slot+1==original.header[3]) { profiles[slot]=original.profile; continue; }
            Reading read;
            rc=inspect(h,Query::fragments,read,slot);
            if (rc) break;
            if (read.fragments.assemble(read.profile)==ProfileStatus::ok) profiles[slot]=std::move(read.profile);
            else profiles[slot].reset();
        }
        Byte ack[64]{};
        int restored=subcommand(h,{0xa5,0x50,5,static_cast<Byte>(original.header[3]-1)},ack,17,2s);
        if (!restored) restored=checkSnapshot(h,original);
        return restored ? restored : rc;
    });
}

int hardwareSettings(const Reading &original, HardwareSettings &settings) {
    if (!supportedProfile(original)) return LIBUSB_ERROR_NOT_SUPPORTED;
    return withController([&](auto *h)->int {
        int rc=checkSnapshot(h,original);
        Byte reply[64]{};
        if (!rc) rc=subcommand(h,{0xa5,0x50,7},reply,28,2s);
        if (!rc) std::copy_n(reply+17,settings.size(),settings.begin());
        return rc;
    });
}

int applyHardwareSettings(const Reading &original,const HardwareSettings &baseline,
                          const HardwareSettings &desired,HardwareSettings &actual,int &verified) {
    constexpr std::array<int,11> commands{0,8,9,0,0,10,11,13,14,0,0};
    verified=0;
    if (!supportedProfile(original)) return LIBUSB_ERROR_NOT_SUPPORTED;
    for (size_t i=0;i<desired.size();++i) {
        if (baseline[i]==desired[i]) continue;
        const int v=desired[i];
        switch(commands[i]) {
        case 8: case 9: case 14: if (baseline[i]>1 || v>1) return LIBUSB_ERROR_INVALID_PARAM; break;
        case 10: if (v!=1 && v!=2 && v!=4 && v!=8) return LIBUSB_ERROR_INVALID_PARAM; break;
        case 11: if (v<1 || v>7) return LIBUSB_ERROR_INVALID_PARAM; break;
        case 13: if (v<14 || v>20) return LIBUSB_ERROR_INVALID_PARAM; break;
        default: return LIBUSB_ERROR_INVALID_PARAM;
        }
    }
    return withController([&](auto *h)->int {
        int rc=checkSnapshot(h,original);
        auto read=[&] {
            Byte reply[64]{};
            int result=subcommand(h,{0xa5,0x50,7},reply,28,2s);
            if (!result) std::copy_n(reply+17,actual.size(),actual.begin());
            return result;
        };
        if (rc || (rc=read())) return rc;
        if (actual!=baseline) return LIBUSB_ERROR_BUSY;
        for (size_t i=0;i<desired.size();++i) {
            if (baseline[i]==desired[i]) continue;
            rc=sendPacket(h,{0xa5,0x50,static_cast<Byte>(commands[i]),desired[i]});
            if (rc) return rc;
            std::this_thread::sleep_for(150ms);
            if ((rc=read())) return rc;
            if (actual[i]!=desired[i]) return LIBUSB_ERROR_IO;
            ++verified;
        }
        return 0;
    });
}

int selectSlot(const Reading &original, int slot, Reading &selected) {
    if (!supportedProfile(original) || slot < 1 || slot > 4) return LIBUSB_ERROR_INVALID_PARAM;
    return withController([&](auto *h) -> int {
        Reading current;
        int rc = inspect(h, Query::profile, current);
        if (rc) return rc;
        if (current.header != original.header || current.profile.encode() != original.profile.encode())
            return LIBUSB_ERROR_BUSY;
        Byte reply[64]{};
        rc = subcommand(h, {0xa5, 0x50, 0x05, static_cast<Byte>(slot-1)}, reply, 17, 2s);
        if (rc) return rc;
        rc = inspect(h, Query::profile, selected);
        auto expected = original.header;
        expected[3] = slot;
        if (!rc && selected.header == expected) return 0;
        int restore=subcommand(h,{0xa5,0x50,5,static_cast<Byte>(original.header[3]-1)},reply,17,2s);
        if (!restore) restore=checkSnapshot(h,original);
        return restore ? restore : rc ? rc : LIBUSB_ERROR_IO;
    });
}

int applyProfile(const Reading &original, ProfileBytes edited, Reading &verified, bool restoreVersion) {
    if (!supportedProfile(original)) return LIBUSB_ERROR_NOT_SUPPORTED;
    ProfileV31 decoded;
    if (ProfileV31::decode(edited, decoded) != ProfileStatus::ok) return LIBUSB_ERROR_INVALID_PARAM;
    return withController([&](auto *h) -> int {
        Reading current;
        int rc = inspect(h, Query::profile, current);
        if (rc) return rc;
        const auto observed = current.profile.encode();
        if (current.header != original.header || observed != original.profile.encode()) return LIBUSB_ERROR_BUSY;
        if (!restoreVersion) {
            edited[versionOffset] = observed[versionOffset];
            edited[versionOffset+1] = observed[versionOffset+1];
            if (edited == observed) { verified = current; return 0; }
            const auto next = static_cast<std::uint16_t>((observed[versionOffset]<<8 | observed[versionOffset+1])+1);
            edited[versionOffset] = next >> 8;
            edited[versionOffset+1] = static_cast<Byte>(next);
        }
        if (edited == observed) { verified=current; return 0; }
        return saveMapping(h, current, observed, edited, verified);
    });
}

bool canEditMapping(GamepadButton button, const Reading &reading) {
    return validButton(static_cast<int>(button)) && supportedProfile(reading);
}

int changeMapping(GamepadButton button, const Reading &original, Byte destination, Reading &verified) {
    if (!canEditMapping(button, original) || !validDestination(destination)) return LIBUSB_ERROR_NOT_SUPPORTED;
    return applyProfile(original, newMapping(original.profile.encode(), button, destination), verified);
}

int testMapping(GamepadButton button, const ProfileV31 &original, MappingAction action) {
    const auto baseline = original.encode();
    if (baseline[targetOffset(button)] == buttonA || baseline[targetOffset(button)+1] || baseline[targetOffset(button)+2])
        return LIBUSB_ERROR_INVALID_PARAM;
    auto modified = baseline;
    modified[targetOffset(button)] = buttonA;
    const auto saved = newMapping(baseline, button, buttonA);
    const auto &target = action == MappingAction::apply ? saved : baseline;
    return withController([&](auto *h) -> int {
        Reading current;
        int rc = inspect(h, Query::profile, current);
        if (rc) return rc;
        if (current.header != editableDevice) return LIBUSB_ERROR_NOT_SUPPORTED;
        auto observed = current.profile.encode();
        auto restoredWithTestVersion = saved;
        restoredWithTestVersion[targetOffset(button)] = baseline[targetOffset(button)];
        if (observed != baseline && observed != modified && observed != saved &&
            observed != restoredWithTestVersion) {
            std::fputs("O perfil atual diverge do estado esperado para este teste.\n", stderr);
            return LIBUSB_ERROR_INVALID_PARAM;
        }

        Reading verified;
        return saveMapping(h, current, observed, target, verified);
    });
}
}
