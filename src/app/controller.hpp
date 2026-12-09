#pragma once
#include <QGuiApplication>
#include <QSettings>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QFutureWatcher>
#include <QtConcurrentRun>
#include <libusb-1.0/libusb.h>
#include "reader.hpp"

#include "profile_settings.hpp"
#include "macros.hpp"
#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QSaveFile>
#include <QStandardPaths>
#include <QColor>
#include <QRegularExpression>
#include <QJsonDocument>
#include <QJsonObject>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QVersionNumber>
#include <QTimer>
#include <QProcess>

using namespace padloom;

struct QueryResult {
    Reading reading;
    int error = 0;
    QString detail;
    bool fullRead=false;
    bool hardwareWrite=false;
    QString savedObject;
    bool saved = false;
    std::optional<Reading> preview;
    std::optional<Lights> lights;
    std::optional<ProfileList> profiles;
    bool activeRead=false;
    QVariantList hardware;
};

class Controller final : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool stale READ stale NOTIFY changed)
    Q_PROPERTY(QString installedFirmware READ installedFirmware NOTIFY changed)
    Q_PROPERTY(bool usbAccessDenied READ usbAccessDenied NOTIFY changed)
    Q_PROPERTY(bool usbSetupRunning READ usbSetupRunning NOTIFY usbSetupChanged)
    Q_PROPERTY(QString usbSetupStatus READ usbSetupStatus NOTIFY usbSetupChanged)
    Q_PROPERTY(QStringList lightPalette READ lightPalette NOTIFY changed)
    Q_PROPERTY(QString lightSignature READ lightSignature NOTIFY changed)
    Q_PROPERTY(bool busy READ busy NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(int viewedSlot READ viewedSlot NOTIFY changed)
    Q_PROPERTY(QVariantList assignments READ assignments NOTIFY changed)
    Q_PROPERTY(QVariantList activeAssignments READ activeAssignments NOTIFY changed)
    Q_PROPERTY(int slot READ slot NOTIFY changed)
    Q_PROPERTY(QStringList slotNames READ slotNames NOTIFY changed)
    Q_PROPERTY(QVariantList hardware READ hardware NOTIFY changed)
    Q_PROPERTY(QString backupFolder READ backupFolder CONSTANT)
    Q_PROPERTY(QVariantList lightSettings READ lightSettings NOTIFY changed)
    Q_PROPERTY(bool lightsReading READ lightsReading NOTIFY changed)
    Q_PROPERTY(int currentTarget READ currentTarget NOTIFY changed)
    Q_PROPERTY(QStringList buttons READ buttons CONSTANT)
    Q_PROPERTY(QString targetLabel READ targetLabel NOTIFY changed)
    Q_PROPERTY(bool simple READ simple NOTIFY changed)
    Q_PROPERTY(bool editable READ editable NOTIFY changed)
    Q_PROPERTY(bool firmwareCheckBusy READ firmwareCheckBusy NOTIFY firmwareCheckChanged)
    Q_PROPERTY(QString firmwareCheckStatus READ firmwareCheckStatus NOTIFY firmwareCheckChanged)
    Q_PROPERTY(bool firmwareSimulationRunning READ firmwareSimulationRunning NOTIFY firmwareSimulationChanged)
    Q_PROPERTY(int firmwareSimulationProgress READ firmwareSimulationProgress NOTIFY firmwareSimulationChanged)
    Q_PROPERTY(QString firmwareSimulationStatus READ firmwareSimulationStatus NOTIFY firmwareSimulationChanged)
public:
    Controller() {
        connect(&simulationTimer,&QTimer::timeout,this,&Controller::advanceFirmwareSimulation);
        connect(&usbSetup,&QProcess::errorOccurred,this,[this](QProcess::ProcessError error) {
            if (error!=QProcess::FailedToStart) return;
            finishUsbSetup(tr("Não foi possível abrir a autenticação do sistema: %1").arg(usbSetup.errorString()));
        });
        connect(&usbSetup,&QProcess::finished,this,[this](int code,QProcess::ExitStatus status) {
            if (status==QProcess::NormalExit && code==0) {
                retryAfterUsbSetup(tr("Regra USB aplicada. Consultando os perfis…"));
                return;
            }
            if (status==QProcess::NormalExit && code==126) {
                finishUsbSetup(tr("Autenticação cancelada."));
                return;
            }
            const auto detail=QString::fromLocal8Bit(usbSetup.readAllStandardError()).trimmed();
            finishUsbSetup(detail.isEmpty() ? tr("A instalação da regra USB falhou.")
                : tr("A instalação da regra USB falhou: %1").arg(detail.left(420)));
        });
        connect(&reader, &QFutureWatcher<QueryResult>::finished, this, [this] {
            const auto response = reader.result();
            if (response.error) {
                if (response.activeRead) {
                    snapshot=response.reading;
                    viewed.reset();
                    leds.reset();
                    deviceOptions.clear();
                    names=QStringList(4,QString{});
                    names[slot()-1]=profileName(snapshot->profile.name);
                }
                outdated=snapshot.has_value();
                profiles={};
            }
            if(response.fullRead && !response.error) {
                profiles=response.profiles.value_or(ProfileList{});
                names.clear();
                for(const auto &entry:profiles)
                    names << (entry ? profileName(entry->name) : QString{});
            }
            lastUsbError = response.error;
            switch (response.error) {
            case 0:
                result = describe(response.reading);
                if (response.reading.header[3]) {
                    bool switched=slot()!=response.reading.header[3];
                    if (switched || response.fullRead || response.saved) leds.reset();
                    if (response.lights) leds=response.lights;
                    if (response.fullRead) deviceOptions.clear();
                    if (!response.hardware.isEmpty()) deviceOptions=response.hardware;
                    snapshot = response.reading;
                    profiles[slot()-1]=snapshot->profile;
                    outdated=false;
                    while(names.size()<4) names<<QString();
                    names[slot()-1]=profileName(snapshot->profile.name);
                    if (response.preview || switched || response.fullRead || response.saved) viewed = response.preview;
                    if (viewed) { names[viewedSlot()-1]=profileName(viewed->profile.name); profiles[viewedSlot()-1]=viewed->profile; }
                }
                else if (snapshot && !std::equal(snapshot->header.begin(),snapshot->header.begin()+3,response.reading.header.begin())) outdated=true;
                if (response.saved) result = tr("%1 · salvo e verificado no slot %2.").arg(response.savedObject).arg(slot());
                break;
            case LIBUSB_ERROR_IO:
            case LIBUSB_ERROR_TIMEOUT:
                result = tr("A comunicação USB falhou (%1). Reconecte o cabo e consulte o perfil.")
                    .arg(QString::fromLatin1(libusb_error_name(response.error)));
                break;
            case LIBUSB_ERROR_BUSY: result = tr("Consulte o perfil novamente. O dispositivo está ocupado ou o perfil mudou."); break;
            case LIBUSB_ERROR_ACCESS: result = tr("Acesso USB negado. Verifique as permissões do dispositivo."); break;
            case LIBUSB_ERROR_NO_DEVICE: result = tr("Controle desconectado. Conecte o Vader 4 Pro por cabo USB."); break;
            case LIBUSB_ERROR_NOT_SUPPORTED: result = tr("Consulta incompatível com este modelo ou formato."); break;
            default: result = tr("Consulta USB: %1").arg(libusb_error_name(response.error));
            }
            if (!response.detail.isEmpty()) result += "\n"+response.detail;
            successMessage=!response.error && (response.saved || response.hardwareWrite);
            pending = false;
            readingLights = false;
            if (std::exchange(usbSetupReadPending,false)) {
                if (response.error==LIBUSB_ERROR_ACCESS)
                    finishUsbSetup(tr("A regra está instalada. Reconecte o cabo USB e tente novamente."));
                else if (response.error)
                    finishUsbSetup(tr("A regra está instalada. %1").arg(result));
                else
                    finishUsbSetup(tr("A regra USB está instalada e o controle respondeu."));
            }
            if (std::exchange(firmwareIdentityPending,false)) {
                if (response.error) finishFirmwareCheck(result);
                else queryFirmwareCatalog(response.reading);
            }
            if (response.hardwareWrite && response.error) emit hardwareInterrupted();
            if (!response.error && response.reading.header[3]) emit profileUpdated();
            emit changed();
            if (!response.error && response.lights) emit lightsRead();
            if (!response.error && !response.hardware.isEmpty()) emit hardwareRead();
            if (!response.error && response.fullRead) emit profileRead();
        });
    }
    ~Controller() override { reader.waitForFinished(); }
    bool stale() const { return outdated; }
    QString installedFirmware() const { return snapshot ? firmwareVersion(*snapshot) : QString{}; }
    bool usbAccessDenied() const { return lastUsbError == LIBUSB_ERROR_ACCESS; }
    bool usbSetupRunning() const { return usbInstalling; }
    QString usbSetupStatus() const { return usbInstallResult; }
    Q_INVOKABLE void grantUsbAccess() {
        if (usbInstalling || busy()) return;
        const QByteArray rule=QByteArrayLiteral(
            "# Allow the active local user to access the Flydigi Vader 4 over USB.\n"
            "SUBSYSTEM==\"usb\", ENV{DEVTYPE}==\"usb_device\", ATTR{idVendor}==\"045e\", ATTR{idProduct}==\"028e\", ATTR{product}==\"Flydigi VADER4\", TAG+=\"uaccess\"\n");
        QFile installed(QStringLiteral("/etc/udev/rules.d/71-padloom-vader4.rules"));
        if (!usbAccessDenied() && installed.open(QIODevice::ReadOnly) && installed.readAll()==rule) {
            retryAfterUsbSetup(tr("A regra USB já está instalada. Consultando os perfis…"));
            return;
        }

        // The privileged shell receives only a fixed rule. The file is published atomically.
        const auto script=QStringLiteral(R"SH(
set -eu
target=/etc/udev/rules.d/71-padloom-vader4.rules
temporary=$(/usr/bin/mktemp /etc/udev/rules.d/.padloom-vader4.XXXXXXXX)
trap '/usr/bin/rm -f -- "$temporary"' EXIT
printf '%s' "$1" > "$temporary"
/usr/bin/chmod 0644 "$temporary"
if [ -e "$target" ] || [ -L "$target" ]; then
    if [ -L "$target" ] || ! /usr/bin/cmp -s -- "$temporary" "$target"; then
        printf '%s\n' 'Já existe uma regra diferente nesse caminho. O arquivo foi preservado.' >&2
        exit 1
    fi
else
    /usr/bin/ln -T -- "$temporary" "$target"
fi
/usr/bin/udevadm control --reload-rules
/usr/bin/udevadm trigger --settle --action=change --subsystem-match=usb \
    --attr-match=idVendor=045e --attr-match=idProduct=028e '--attr-match=product=Flydigi VADER4'
)SH");
        usbInstalling=true;
        usbInstallResult=tr("Aguardando autenticação do administrador…");
        emit usbSetupChanged();
        usbSetup.start(QStringLiteral("/usr/bin/pkexec"),
            {QStringLiteral("/bin/sh"),QStringLiteral("-c"),script,QStringLiteral("padloom-usb"),QString::fromLatin1(rule)});
    }
    Q_INVOKABLE void dismissSuccess() {
        if (successMessage && !pending) { successMessage=false; result.clear(); emit changed(); }
    }
    bool busy() const { return pending; }
    QString status() const { return result; }
    Q_INVOKABLE bool darkAppearance() const {
        return QSettings("Padloom", "Padloom").value("appearance/dark", true).toBool();
    }
    Q_INVOKABLE void storeDarkAppearance(bool dark) {
        QSettings("Padloom", "Padloom").setValue("appearance/dark", dark);
    }
    Q_INVOKABLE void identify() { start(false); }
    bool firmwareCheckBusy() const { return firmwareLookupRunning; }
    QString firmwareCheckStatus() const { return firmwareLookupResult; }
    Q_INVOKABLE void checkFirmwareUpdate() {
        if (busy() || firmwareLookupRunning) return;
        firmwareIdentityPending=true;
        firmwareLookupRunning=true;
        firmwareLookupResult=tr("Consultando o modelo e a versão do controle…");
        emit firmwareCheckChanged();
        start(false);
    }
    bool firmwareSimulationRunning() const { return simulationTimer.isActive(); }
    int firmwareSimulationProgress() const {
        return simulationImage.isEmpty() ? 0 : int(100 * simulationFlash.size() / simulationImage.size());
    }
    QString firmwareSimulationStatus() const { return simulationStatus; }
    Q_INVOKABLE void simulateFirmwareUpdate(bool corruptReadback) {
        if (firmwareSimulationRunning()) return;
        // This fixture is synthetic and never passes through the controller transport.
        simulationImage=QByteArray(2048,'\0');
        for (qsizetype i=0; i<simulationImage.size(); ++i)
            simulationImage[i]=char((i * 31 + i / 256) & 255);
        simulationFlash.clear();
        simulationCorruptReadback=corruptReadback;
        simulationStatus=tr("Simulação · Modelo 85 · Reinstalação da versão 6.9.3.0");
        simulationTimer.start(60);
        emit firmwareSimulationChanged();
    }
    Q_INVOKABLE void cancelFirmwareSimulation() {
        if (!firmwareSimulationRunning()) return;
        simulationTimer.stop();
        simulationFlash.clear();
        simulationStatus=tr("Simulação cancelada.");
        emit firmwareSimulationChanged();
    }
    Q_INVOKABLE void readProfile() { start(true); }
    QStringList buttons() const {
        // Wire order matches the classic XInput key table.
        return {tr("Direcional ↑"), tr("Direcional →"), tr("Direcional ↓"), tr("Direcional ←"),
                "A", "B", "Select", "X", "Y", "Start", "LB", "RB", "LT", "RT",
                tr("Clique esquerdo (LS)"), tr("Clique direito (RS)"), "C", "Z", "M1", "M2", "M3", "M4"};
    }
    Q_INVOKABLE void selectButton(int id) {
        if (busy() || !validButton(id)) return;
        button = static_cast<GamepadButton>(id);
        dismissSuccess();
        emit selectionChanged();
        emit changed();
    }
    int currentTarget() const { return snapshot ? snapshot->profile.prefix[targetOffset(button)] : -1; }
    bool simple() const {
        if (!snapshot || !validDestination(currentTarget())) return false;
        const auto offset = targetOffset(button);
        return !snapshot->profile.prefix[offset+1] && !snapshot->profile.prefix[offset+2];
    }
    QString targetLabel() const {
        const int id = currentTarget();
        if (id < 0) return {};
        if (id == 32) return tr("Macro");
        if (id == 254) return tr("Teclado / mouse");
        QString label;
        if (id == identityTarget) label = tr("Função original");
        else if (validButton(id)) label = buttons().at(id);
        else return tr("Código %1").arg(id);
        if (!simple()) return tr("%1 (configuração de repetição)").arg(label);
        return label;
    }
    bool editable() const { return !outdated && snapshot && canEditMapping(button, *snapshot); }
    int slot() const { return snapshot ? snapshot->header[3] : 0; }
    QString backupFolder() const {
        return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation)+"/backups";
    }
    Q_INVOKABLE int field(int offset) const {
        return snapshot && offset>=0 && offset<static_cast<int>(nameOffset) ? snapshot->profile.prefix[offset] : 0;
    }
    Q_INVOKABLE void applyMapping(int target, int mode=0, int hz=0,bool removeMacro=false) {
        if (!ready() || !validDestination(target) || mode<0 || mode>2 || (mode && (hz<1 || hz>30))) return;
        auto bytes=snapshot->profile.encode();
        const auto pos=targetOffset(button);
        if (removeMacro && !setMacro(bytes,button,{},1)) return notify(tr("Falha ao liberar a macro deste botão."));
        bytes[pos]=target; bytes[pos+1]=mode; bytes[pos+2]=mode ? hz : 0;
        commit(bytes,false,buttons().at(int(button))+" → "+buttons().at(target==identityTarget?int(button):target));
    }
    QStringList slotNames() const {
        QStringList out;
        for (int i=0;i<4;++i) {
            QString entry=tr("Slot %1").arg(i+1);
            if (!names.value(i).isEmpty()) entry+=" · "+names[i];
            out<<entry;
        }
        return out;
    }
    QVariantList hardware() const { return deviceOptions; }
    Q_INVOKABLE void queryHardware() {
        if (!ready()) return;
        launch(tr("Consultando ajustes do dispositivo…"),[r=*snapshot]{
            QueryResult res; res.reading=r;
            HardwareSettings hw;
            res.error=hardwareSettings(r,hw);
            if (!res.error) for (auto byte:hw) res.hardware<<int(byte);
            return res;
        });
    }
    Q_INVOKABLE void applyHardware(const QVariantList &input) {
        if (!ready() || deviceOptions.size()!=11 || input.size()!=11) return;
        HardwareSettings baseline{},desired{};
        for (int i=0;i<11;++i) {
            bool ok=false; int v=input[i].toInt(&ok);
            if (!ok || v<0 || v>255) return notify(tr("Ajuste inválido."));
            desired[i]=v; baseline[i]=deviceOptions[i].toInt();
        }
        launch(tr("Aplicando ajustes globais…"),[r=*snapshot,baseline,desired] {
            QueryResult res; res.reading=r;
            HardwareSettings actual{}; int verified=0;
            res.hardwareWrite=true;
            res.error=applyHardwareSettings(r,baseline,desired,actual,verified);
            if (!res.error) for (auto v:actual) res.hardware<<int(v);
            res.detail=res.error ? tr("%1 ajuste(s) confirmado(s). Releia o perfil e os ajustes globais antes de tentar novamente.").arg(verified)
                                 : tr("Ajustes globais verificados no dispositivo.");
            return res;
        });
    }
    int viewedSlot() const { return viewed ? viewed->header[3] : slot(); }

    QVariantList assignments() const {
        return viewed ? assignmentsFor(viewed->profile) : activeAssignments();
    }
    QVariantList activeAssignments() const {
        return snapshot ? assignmentsFor(snapshot->profile) : QVariantList{};
    }
private:
    QVariantList assignmentsFor(const ProfileV31 &profile) const {
        QVariantList entries;
        const auto bytes = profile.encode();
        const auto labels = buttons();
        const auto macros = readMacros(bytes);
        for (int i = 0; i < labels.size(); ++i) {
            const auto offset = targetOffset(static_cast<GamepadButton>(i));
            const int dest = bytes[offset], mode = bytes[offset+1], rate = bytes[offset+2];
            QString target;
            if (dest == identityTarget) target = labels[i];
            else if (validButton(dest)) target = labels[dest];
            else if (dest == 32) target = tr("Macro");
            else if (dest == 254) target = tr("Teclado / mouse");
            else target = tr("Código %1").arg(dest);
            QString detail = target;
            if (dest == identityTarget) detail += tr(" · função original");
            if (dest == 32 && macros) {
                for (const auto &m : *macros)
                    if (m.button == i) detail += tr(" · %1 eventos").arg(m.events.size());
            }
            const bool turbo = (mode == 1 || mode == 2) && rate >= 1 && rate <= 30 && validDestination(dest);
            if (turbo) {
                detail += tr(" · turbo %1 Hz").arg(rate);
                target += tr(" · turbo");
            }
            entries << QVariantMap{{"target",target},{"detail",detail},{"destination",dest},{"turbo",turbo},
                                    {"custom",dest != identityTarget || turbo}};
        }
        return entries;
    }
public:
    Q_INVOKABLE void inspectSlot(int target) {
        if (!ready() || target < 1 || target > 4) return;
        if (target == slot()) { viewed.reset(); emit changed(); return; }
        if (const auto &profile=profiles[target-1]) {
            viewed.emplace();
            viewed->header=snapshot->header;
            viewed->header[3]=static_cast<Byte>(target);
            viewed->profile=*profile;
            emit changed();
            return;
        }
        launch(tr("Lendo o mapa do slot %1…").arg(target), [active=*snapshot,target] {
            QueryResult res;
            res.reading=active;
            Reading preview;
            res.error=previewSlot(active,target,preview);
            if (!res.error) res.preview=std::move(preview);
            return res;
        });
    }
    Q_INVOKABLE void switchSlot(int target) {
        if (!ready() || target==slot()) return;
        launch(tr("Selecionando slot %1…").arg(target), [r=*snapshot,target] {
            QueryResult res; res.error=selectSlot(r,target,res.reading); return res;
        });
    }
    Q_INVOKABLE void renameProfile(QString name) {
        if (!ready()) return;
        if (name.isEmpty() || name.size()>10 || name.contains(QChar(0)) || name.contains(QChar(0xffff)))
            return notify(tr("Use um nome de 1 a 10 unidades UTF-16."));
        auto copy=snapshot->profile;
        copy.name.fill(0xffff);
        for (int i=0;i<name.size();++i) copy.name[i]=name[i].unicode();
        commit(copy.encode(),false,tr("Nome do perfil"));
    }
    Q_INVOKABLE QString localPath(const QUrl &url) const { return url.toLocalFile(); }
    Q_INVOKABLE QUrl backupUrl() const { QDir().mkpath(backupFolder()); return QUrl::fromLocalFile(backupFolder()); }
    Q_INVOKABLE void exportFile(const QString &file) {
        if (!snapshot || busy()) return;
        const auto data=snapshot->profile.encode();
        QSaveFile f(file);
        if (!f.open(QIODevice::WriteOnly)) return notify(f.errorString());
        if (f.write(reinterpret_cast<const char*>(data.data()),data.size())!=data.size() || !f.commit()) {
            return notify(tr("Falha ao exportar o perfil."));
        }
        notify(tr("Perfil exportado para %1").arg(file));
    }
    Q_INVOKABLE QVariantList backupHistory() const {
        QVariantList list;
        QDir dir(backupFolder());
        for (const auto &file : dir.entryInfoList({"slot-*.bin","slot-*.led"},QDir::Files,QDir::Time)) {
            const auto slotNumber=file.fileName().section('-',1,1);
            const bool lighting=file.suffix()=="led";
            const auto modified=file.lastModified().toString("dd/MM/yyyy HH:mm:ss");
            const auto label=tr("Slot %1 · %2 · %3").arg(slotNumber,lighting ? tr("Iluminação") : tr("Perfil"),modified);
            list << QVariantMap{{"path",file.absoluteFilePath()},{"slot",slotNumber.toInt()},
                                {"lighting",lighting},{"modified",modified},{"label",label}};
        }
        return list;
    }
    Q_INVOKABLE QVariantMap previewBackup(QString file,bool lighting) {
        stagedFile.clear();
        if (!ready()) return {};
        QFile f(file); if (!f.open(QIODevice::ReadOnly)) {notify(f.errorString());return {};}
        QByteArray raw=f.read(841);
        QString summary;
        bool identical=false;
        if (lighting) {
            if (!leds || raw.size()!=500 || raw[0]!=char((*leds)[0]) || raw[1]!=char((*leds)[1]) || raw[7]!=char((*leds)[7])) {
                notify(tr("Leia a iluminação do slot e selecione um backup compatível."));return {};
            }
            identical=memcmp(raw.constData(),leds->data(),leds->size())==0;
            const QStringList effects{tr("Padrão"),tr("Fluxo"),tr("Respiração"),tr("Gradiente"),tr("Por acionamento"),tr("Cor fixa"),tr("Desligado")};
            auto effect=[&](int mode){ return effects.value(mode,tr("Código %1").arg(mode)); };
            summary=tr("Iluminação · %1 → %2\nBrilho · %3% → %4%\nCiclo · %5 → %6")
                .arg(effect((*leds)[8]),effect(Byte(raw[8]))).arg((*leds)[6]).arg(Byte(raw[6])).arg((*leds)[5]).arg(Byte(raw[5]));
            if(memcmp(raw.constData()+20,leds->data()+20,480)) summary+=tr("\nA tabela de cores também muda.");
        } else {
            ProfileV31 decoded;
            if(ProfileV31::decode({reinterpret_cast<const Byte*>(raw.constData()),size_t(raw.size())},decoded)!=ProfileStatus::ok) {
                notify(tr("Selecione um perfil v3.1 de 840 bytes."));return {};
            }
            const auto original=snapshot->profile.encode(); int buttonsChanged=0, bytesChanged=0;
            for(int i=0;i<22;++i) { auto pos=targetOffset(static_cast<GamepadButton>(i)); if(memcmp(raw.constData()+pos,original.data()+pos,3)) ++buttonsChanged; }
            for(int i=0;i<raw.size();++i) if(Byte(raw[i])!=original[i]) ++bytesChanged;
            identical=bytesChanged==0;
            QStringList changes;
            if(decoded.name!=snapshot->profile.name) changes<<tr("Nome do perfil");
            if(buttonsChanged) changes<<tr("Botões e turbo (%1)").arg(buttonsChanged);
            for(size_t i=0;i<sections.size();++i) {
                const bool changedCircularity = i < stickCircularityOffsets.size()
                    && Byte(raw[stickCircularityOffsets[i]]) != original[stickCircularityOffsets[i]];
                const bool changedTriggerVibration = i == size_t(Section::vibration)
                    && std::ranges::any_of(triggerVibrationOffsets,[&](int offset) {
                        return Byte(raw[offset]) != original[offset];
                    });
                if(changedCircularity || changedTriggerVibration || memcmp(raw.constData()+sections[i].offset,original.data()+sections[i].offset,sections[i].count))
                    changes<<sectionLabels().at(i);
            }
            if(memcmp(raw.constData()+230,original.data()+230,538)) changes<<tr("Área de macros");
            summary=tr("%1\n%2\nDiferença técnica · %3").arg(profileName(decoded.name),
                    changes.isEmpty() ? (bytesChanged ? tr("Diferenças em campos técnicos do perfil") : tr("Perfil idêntico")) : changes.join(", ")).arg(bytesChanged==1 ? tr("1 byte") : tr("%1 bytes").arg(bytesChanged));
        }
        stagedFile=raw; stagedSlot=slot(); stagedProfile=snapshot->profile.encode(); stagedLights=leds;
        return {{"path",file},{"fileName",QFileInfo(file).fileName()},{"summary",summary},
                {"destination",slotNames()[slot()-1]},{"identical",identical}};
    }
    Q_INVOKABLE void restorePreview() {
        if (!ready() || stagedSlot!=slot() || stagedProfile!=snapshot->profile.encode() || stagedFile.isEmpty()) return;
        auto raw=std::exchange(stagedFile,{});
        if(raw.size()==500) {
            if(!leds || leds!=stagedLights) return notify(tr("A iluminação mudou. Confira o backup novamente."));
            Lights bytes; memcpy(bytes.data(),raw.constData(),bytes.size()); commitLights(bytes);
        } else { ProfileBytes bytes; memcpy(bytes.data(),raw.constData(),bytes.size()); commit(bytes,true); }
    }
    Q_INVOKABLE QVariantList sectionValues(int section) const {
        QVariantList values;
        if (!snapshot || section<0 || section>=int(sections.size())) return values;
        const auto &s=sections[section];
        for (int i=0;i<s.count;++i) values<<int(snapshot->profile.prefix[s.offset+i]);
        if (section < int(stickCircularityOffsets.size()))
            values << int(snapshot->profile.encode()[stickCircularityOffsets[section]]);
        if (section == int(Section::vibration))
            for (int offset:triggerVibrationOffsets) values << int(snapshot->profile.prefix[offset]);
        return values;
    }
    Q_INVOKABLE void saveSection(int section,const QVariantList &input) {
        if (!ready()) return;
        std::vector<int> values;
        for (const auto &v:input) { bool ok; int n=v.toInt(&ok); if (!ok) return notify(tr("Valor inválido.")); values.push_back(n); }
        auto bytes=snapshot->profile.encode();
        if (!updateSection(bytes,section,values)) return notify(tr("Confira os limites e a ordem dos pontos da curva."));
        commit(bytes,false,sectionLabels().at(section));
    }
    Q_INVOKABLE QVariantMap macroFor(int key) const {
        if (!snapshot) return {};
        auto macros=readMacros(snapshot->profile.encode());
        if (!macros) return {{"invalid",true}};
        for (const auto &m:*macros) if (m.button==key) {
            QStringList lines;
            for (const auto &e:m.events) lines<<QString("%1 %2 %3").arg((e[0]|e[1]<<8)*10).arg(e[2]).arg(e[3]?"+":"-");
            return {{"text",lines.join('\n')},{"mode",m.mode},{"exists",true},{"active",snapshot->profile.prefix[targetOffset(static_cast<GamepadButton>(key))]==32}};
        }
        return {};
    }
    Q_INVOKABLE int macroCapacity(int key) const {
        if (!snapshot) return 0;
        auto list=readMacros(snapshot->profile.encode());
        if (!list) return 0;
        int records=132, others=0;
        for (const auto &m:*list) if (m.button!=key) { ++others; records-=1+int(m.events.size()); }
        return others>=5 ? 0 : std::clamp(records,0,64);
    }
    Q_INVOKABLE void saveMacro(int key,int mode,QString text,bool remove) {
        if (!ready() || !validButton(key) || mode<1 || mode>3) return;
        std::vector<std::array<Byte,4>> events;
        int previous=0;
        if (!remove) {
            const QRegularExpression re(QStringLiteral(R"(^([0-9]+)\s+([0-9]+)\s+([+-])$)"));
            for (auto line:text.trimmed().split('\n')) {
                auto match=re.match(line.trimmed());
                bool okTime=false,okKey=false;
                auto ms=match.captured(1).toLongLong(&okTime);
                auto id=match.captured(2).toInt(&okKey);
                if (!match.hasMatch() || !okTime || !okKey || ms<previous || ms>655350 || ms%10 || !validButton(id))
                    return notify(tr("Cada evento precisa de tempo crescente em múltiplos de 10 ms, botão e + ou −."));
                previous=ms;
                auto t=ms/10;
                events.push_back({static_cast<Byte>(t),static_cast<Byte>(t>>8),static_cast<Byte>(id),static_cast<Byte>(match.captured(3)=="+")});
            }
        }
        auto bytes=snapshot->profile.encode();
        if (!setMacro(bytes,static_cast<GamepadButton>(key),events,mode))
            return notify(tr("Macro incompatível ou memória insuficiente (até 5 macros e 64 eventos por macro)."));
        commit(bytes,false,tr("Macro de %1").arg(buttons().at(key)));
    }
    QVariantList lightSettings() const {
        if (!leds) return {};
        return {int((*leds)[8]),int((*leds)[6]),int((*leds)[5])};
    }
    QString lightSignature() const {
        if (!leds) return {};
        return QString::fromLatin1(QCryptographicHash::hash(QByteArrayView(reinterpret_cast<const char*>(leds->data()),leds->size()),QCryptographicHash::Sha256).toHex());
    }
    QStringList lightPalette() const {
        if (!leds) return {};
        const auto &b=*leds; int mode=b[8], raw=b[4];
        int n=mode==2 && raw%2 ? (raw+1)/2 : mode==3 ? raw+1 : mode==4 ? raw : mode==5 && !raw ? 1 : 0;
        if (n<1 || n>5 || !b[7] || b[7]>16) return {};
        QStringList palette;
        for (int color=0;color<n;++color) {
            int pos=20+3*(mode==2 ? 2*color : color);
            auto expand=[](int v){ return (255*v+99)/100; };
            if (std::max({b[pos],b[pos+1],b[pos+2]})>100) return {};
            palette<<QColor(expand(b[pos]),expand(b[pos+1]),expand(b[pos+2])).name();
        }
        for(int g=0;g<b[7];++g) for(int i=0;i<10;++i) {
            int color=mode==5 ? 0 : mode==2 ? (i%2 ? -1 : i/2) : i;
            QColor c=color>=0 && color<n ? QColor(palette[color]) : QColor(Qt::black);
            int pos=20+30*g+3*i;
            if(b[pos]!=c.red()*100/255 || b[pos+1]!=c.green()*100/255 || b[pos+2]!=c.blue()*100/255) return {};
        }
        return palette;
    }
    bool lightsReading() const { return readingLights; }
    Q_INVOKABLE void loadLights() {
        if (ready()) queryLights(snapshot, false);
    }
    Q_INVOKABLE void loadActiveLights() {
        if (!busy()) queryLights(outdated ? std::nullopt : snapshot, true);
    }
    Q_INVOKABLE bool lightsDiffer(int mode,int brightness,int speed,const QString &palette) const {
        auto block=editedLights(mode,brightness,speed,palette);
        return block && block!=leds;
    }
    Q_INVOKABLE void applyLights(int mode,int brightness,int speed,const QString &palette) {
        if (!ready()) return;
        auto block=editedLights(mode,brightness,speed,palette);
        if (!block) return notify(tr("Confira o efeito e a paleta escolhida."));
        if (block!=leds) commitLights(*block);
    }
signals:
    void usbSetupChanged();
    void firmwareCheckChanged();
    void firmwareSimulationChanged();
    void lightsRead();
    void hardwareRead();
    void hardwareInterrupted();
    void profileRead();
    void selectionChanged();
    void backupsChanged();
    void profileUpdated();
    void changed();
private:
    static QStringList sectionLabels() { return {tr("Analógico esquerdo"),tr("Analógico direito"),tr("Gatilho esquerdo"),tr("Gatilho direito"),tr("Giroscópio"),tr("Vibração")}; }
    std::optional<Lights> editedLights(int mode,int brightness,int speed,const QString &palette) const {
        if (!leds || mode<0 || mode>6 || brightness<0 || brightness>100 || speed<0 || speed>255) return {};
        auto edited=*leds;
        edited[5]=speed; edited[6]=brightness;
        if (mode) {
            std::vector<QColor> colors;
            for (const auto &word:palette.split(' ',Qt::SkipEmptyParts)) {
                QColor color(word); if (!color.isValid()) return {};
                colors.push_back(color);
            }
            if (mode>=2 && mode<=5 && (colors.empty() || colors.size()>5 || (mode==5 && colors.size()!=1)))
                return {};
            edited[2]=mode==4; edited[3]=0; edited[8]=mode;
            int n=colors.size();
            edited[4]=mode==1?edited[7]:mode==2?2*n-1:mode==3?n-1:mode==4?n:0;
            if (mode!=1) for (int group=0;group<edited[7];++group) for (int i=0;i<10;++i) {
                QColor c(Qt::black);
                if (mode==5) c=colors.front();
                else if (mode==2 && i%2==0 && i/2<n) c=colors[i/2];
                else if ((mode==3 || mode==4) && i<n) c=colors[i];
                int pos=20+30*group+i*3;
                edited[pos]=c.red()*100/255; edited[pos+1]=c.green()*100/255; edited[pos+2]=c.blue()*100/255;
            }
        }
        return edited;
    }
    void queryLights(std::optional<Reading> cached, bool followActiveSlot) {
        readingLights=true;
        launch(tr("Lendo a iluminação…"),[cached,followActiveSlot] {
            QueryResult res;
            Lights block{};
            if (cached) {
                res.reading=*cached;
                res.error=readLights(res.reading,block);
            }
            if (!cached || (followActiveSlot && res.error==LIBUSB_ERROR_BUSY)) {
                res.error=readController(Query::profile,res.reading);
                if (!res.error) res.error=readLights(res.reading,block);
            }
            if (!res.error && (block[0]!=0 || block[1]!=2 || block[7]<1 || block[7]>16))
                res.error=LIBUSB_ERROR_NOT_SUPPORTED;
            if (!res.error) res.lights=block;
            return res;
        });
    }
    bool ready() const { return editable() && !pending; }
    void notify(const QString &msg) { successMessage=false; result=msg; emit changed(); }
    template<class Job> void launch(QString message,Job job) {
        pending=true; notify(message); reader.setFuture(QtConcurrent::run(std::move(job)));
    }
    bool backup(std::span<const Byte> bytes, QString suffix) {
        QByteArray raw(reinterpret_cast<const char*>(bytes.data()),bytes.size());
        auto hash=QCryptographicHash::hash(raw,QCryptographicHash::Sha256).toHex();
        QDir folder(backupFolder());
        QString path=folder.filePath(QString("slot-%1-%2.%3").arg(slot()).arg(QString::fromLatin1(hash),suffix));
        if (!folder.mkpath(".")) {notify(tr("Falha ao criar pasta de backups."));return false;}
        QFile existing(path);
        if (existing.open(QIODevice::ReadOnly) && existing.readAll()==raw) return true;
        QSaveFile f(path);
        if (!f.open(QIODevice::WriteOnly) || f.write(raw)!=raw.size() || !f.commit()) {notify(f.errorString());return false;}
        emit backupsChanged();
        return true;
    }
    void commitLights(const Lights &edited) {
        if (!backup(*leds,"led") || !backup(snapshot->profile.encode(),"bin")) return;
        launch(tr("Salvando iluminação no slot %1…").arg(slot()),[r=*snapshot,original=*leds,edited] {
            QueryResult res; res.error=saveLights(r,original,edited,res.reading);
            if (!res.error) {res.lights=edited;res.saved=true;res.savedObject=tr("Iluminação");}
            return res;
        });
    }
    void commit(ProfileBytes bytes,bool restoreVersion=false,QString subject=tr("Perfil")) {
        auto original=snapshot->profile.encode();
        if (bytes==original) return notify(tr("O perfil já contém esses valores."));
        if (!backup(original,"bin")) return;
        launch(tr("Salvando e verificando o slot %1…").arg(slot()),[r=*snapshot,bytes,restoreVersion,subject] {
            QueryResult res;res.error=applyProfile(r,bytes,res.reading,restoreVersion);res.saved=!res.error;res.savedObject=subject;return res;
        });
    }
    std::optional<Lights> leds;
    QStringList names;
    QVariantList deviceOptions;
    static QString profileName(const Name &units) {
        QString name;
        for (auto unit:units) { if (!unit || unit==0xffff) break; name.append(QChar(unit)); }
        return name.isEmpty()?tr("Sem nome"):name;
    }
    void retryAfterUsbSetup(QString message) {
        usbSetupReadPending=!busy();
        finishUsbSetup(std::move(message));
        if (usbSetupReadPending) readProfile();
    }
    void finishUsbSetup(QString message) {
        usbInstalling=false;
        usbInstallResult=std::move(message);
        emit usbSetupChanged();
    }
    void advanceFirmwareSimulation() {
        const auto offset=simulationFlash.size();
        if (offset < simulationImage.size()) {
            simulationFlash.append(simulationImage.mid(offset,256));
            simulationStatus = simulationFlash.size() < simulationImage.size()
                ? tr("Simulação · Transferindo blocos de teste…")
                : tr("Simulação · Verificando a leitura de retorno…");
        } else {
            simulationTimer.stop();
            QByteArray readback=simulationFlash;
            if (simulationCorruptReadback) readback[0]=char(readback[0] ^ 1);
            const auto digest=[](const QByteArray &data) { return QCryptographicHash::hash(data,QCryptographicHash::Sha256); };
            simulationStatus=digest(readback)==digest(simulationImage)
                ? tr("Simulação concluída · Dados conferidos · Versão simulada 6.9.3.0")
                : tr("Simulação interrompida · A leitura de retorno não confere.");
        }
        emit firmwareSimulationChanged();
    }
    static QString firmwareVersion(const Reading &reading) {
        const auto major=reading.header[1], minor=reading.header[2];
        return QStringLiteral("%1.%2.%3.%4").arg(major >> 4)
            .arg(major & 15).arg(minor >> 4).arg(minor & 15);
    }
    void finishFirmwareCheck(QString message) {
        firmwareLookupRunning=false;
        firmwareLookupResult=std::move(message);
        emit firmwareCheckChanged();
    }
    void queryFirmwareCatalog(const Reading &reading) {
        const int model=reading.header[0];
        if (model!=85) {
            finishFirmwareCheck(tr("O catálogo do Padloom não está configurado para o modelo %1.").arg(model));
            return;
        }
        const auto installed=firmwareVersion(reading);
        const auto summary=tr("Modelo %1 · Firmware instalado %2").arg(model).arg(installed);
        firmwareLookupResult=summary+'\n'+tr("Consultando o catálogo da Flydigi…");
        emit firmwareCheckChanged();

        const QString appVersion=QStringLiteral("4.2.3.1");
        QNetworkRequest request(QUrl(QStringLiteral("https://api.flydigi.com/pc/Update/firmware")));
        request.setHeader(QNetworkRequest::ContentTypeHeader,QStringLiteral("application/json"));
        request.setRawHeader("appversion",appVersion.toLatin1());
        request.setAttribute(QNetworkRequest::RedirectPolicyAttribute,QNetworkRequest::ManualRedirectPolicy);
        request.setTransferTimeout(10000);
        const QJsonObject body{{"device_code","f4"},{"device_id",model},
            {"app_version",appVersion},{"main_chip",installed}};
        auto *reply=firmwareNetwork.post(request,QJsonDocument(body).toJson(QJsonDocument::Compact));
        connect(reply,&QNetworkReply::finished,this,[this,reply,installed,summary] {
            reply->deleteLater();
            QString outcome;
            if (reply->error()!=QNetworkReply::NoError) {
                outcome=tr("Falha ao consultar a Flydigi: %1").arg(reply->errorString());
            } else {
                const auto response=QJsonDocument::fromJson(reply->readAll()).object();
                const auto data=response.value("data").toObject();
                const auto version=data.value("chip_list").toObject().value("main_chip").toObject().value("version").toString();
                static const QRegularExpression format(QStringLiteral("^[0-9]+[.][0-9]+[.][0-9]+[.][0-9]+$"));
                const int code=response.value("code").toInt(-1);
                if (code==0 && data.value("device_code").toString()==QStringLiteral("f4") && format.match(version).hasMatch()) {
                    outcome = QVersionNumber::fromString(version)>QVersionNumber::fromString(installed)
                        ? tr("Versão %1 disponível. Use o atualizador oficial para instalar.").arg(version)
                        : tr("O catálogo informou a versão %1.").arg(version);
                } else if (code==1 && response.value("data").isNull()) {
                    outcome=tr("A Flydigi não forneceu uma imagem para esta combinação de modelo e versão.");
                } else {
                    outcome=tr("O catálogo não retornou uma versão que o Padloom pudesse verificar.");
                }
            }
            finishFirmwareCheck(summary+'\n'+outcome);
        });
    }
    QString describe(const Reading &reading) const {
        const int model=reading.header[0], slot=reading.header[3];
        const auto identity=tr("Modelo %1, firmware %2").arg(model).arg(firmwareVersion(reading));
        if (slot == 0) return identity;
        auto name=profileName(reading.profile.name);
        return tr("Perfil ativo · Slot %1 · %2").arg(slot).arg(name) + '\n' + identity;
    }
    void start(bool profile) {
        if (busy()) return;
        pending = true;
        result = profile ? tr("Lendo o perfil ativo…") : tr("Consultando o controle…");
        emit changed();
        reader.setFuture(QtConcurrent::run([this,profile] {
            QueryResult response;
            response.fullRead=profile;
            response.error = readController(profile ? Query::profile : Query::identify, response.reading);
            response.activeRead=profile && !response.error;
            if (response.activeRead && supportedProfile(response.reading)) {
                response.error=listSlots(response.reading,response.profiles.emplace(),[this](int n) {
                    QMetaObject::invokeMethod(this,[this,n] { if(pending) notify(tr("Carregando perfil %1 de 4…").arg(n)); },Qt::QueuedConnection);
                });
            }
            return response;
        }));
    }
    ProfileList profiles{};
    std::optional<Reading> snapshot;
    std::optional<Reading> viewed;
    GamepadButton button = GamepadButton::up;
    QByteArray stagedFile;
    int stagedSlot=0;
    ProfileBytes stagedProfile{};
    std::optional<Lights> stagedLights;
    int lastUsbError=0;
    bool outdated=false;
    bool successMessage=false;
    bool pending = false;
    bool readingLights=false;
    QProcess usbSetup;
    bool usbInstalling=false;
    bool usbSetupReadPending=false;
    QString usbInstallResult;
    QNetworkAccessManager firmwareNetwork;
    QTimer simulationTimer;
    QByteArray simulationImage, simulationFlash;
    bool simulationCorruptReadback=false;
    QString simulationStatus;
    bool firmwareIdentityPending=false;
    bool firmwareLookupRunning=false;
    QString firmwareLookupResult;
    QFutureWatcher<QueryResult> reader;
    QString result;
};

