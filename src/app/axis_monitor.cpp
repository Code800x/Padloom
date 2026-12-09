#include "axis_monitor.hpp"

#include <QDir>
#include <QFile>
#include <cerrno>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/uinput.h>
#include <cstring>
#include <utility>
#include <sys/ioctl.h>
#include <unistd.h>

static QByteArray attribute(const QDir &dir, const char *name) {
    QFile file(dir.filePath(name));
    return file.open(QIODevice::ReadOnly) ? file.readLine().trimmed() : QByteArray{};
}

AxisMonitor::AxisMonitor() {
    connect(&timer, &QTimer::timeout, this, &AxisMonitor::poll);
}

AxisMonitor::~AxisMonitor() {
    if (virtualDevice >= 0) ::close(virtualDevice);
    virtualDevice = -1;
    disconnectInput();
}

void AxisMonitor::disconnectInput() {
    if (device >= 0) ::close(device);
    device = -1;
    sample.clear(); buttons.clear(); history={};
    reportCounter={}; sinceReport.invalidate(); measuredRate=0;
    releaseVirtualKeys();
}

void AxisMonitor::setActive(bool active) {
    viewActive = active;
    syncActivity();
}

void AxisMonitor::syncActivity() {
    if (!viewActive && !hostMappingActive()) {
        timer.stop();
        disconnectInput();
        message.clear();
        emit changed();
    } else if (!timer.isActive()) {
        poll();
    }
}

namespace {
constexpr std::array letterCodes{KEY_A,KEY_B,KEY_C,KEY_D,KEY_E,KEY_F,KEY_G,KEY_H,KEY_I,KEY_J,
    KEY_K,KEY_L,KEY_M,KEY_N,KEY_O,KEY_P,KEY_Q,KEY_R,KEY_S,KEY_T,KEY_U,KEY_V,KEY_W,KEY_X,KEY_Y,KEY_Z};
constexpr std::array extraCodes{KEY_SPACE,KEY_ENTER,KEY_ESC,KEY_LEFTCTRL,KEY_LEFTSHIFT,KEY_LEFTALT,
    KEY_UP,KEY_RIGHT,KEY_DOWN,KEY_LEFT,BTN_LEFT,BTN_RIGHT,BTN_MIDDLE};

bool supportedTarget(int code) {
    return std::ranges::find(letterCodes,code)!=letterCodes.end()
        || std::ranges::find(extraCodes,code)!=extraCodes.end();
}
}

QVariantList AxisMonitor::hostTargets() const {
    QVariantList targets;
    auto add = [&](int code, const QString &label) {
        targets.append(QVariantMap{{"code",code},{"label",label}});
    };
    add(0,tr("Sem saída adicional"));
    for (size_t i=0; i<letterCodes.size(); ++i) add(letterCodes[i],QString(QChar(static_cast<char16_t>(u'A'+i))));
    const QStringList labels{tr("Espaço"),tr("Enter"),tr("Escape"),tr("Ctrl"),tr("Shift"),tr("Alt"),
        tr("Seta para cima"),tr("Seta para direita"),tr("Seta para baixo"),tr("Seta para esquerda"),
        tr("Clique esquerdo"),tr("Clique direito"),tr("Clique do meio")};
    for (size_t i=0; i<extraCodes.size(); ++i) add(extraCodes[i],labels[i]);
    return targets;
}

QString AxisMonitor::hostMappingKey(int source) const {
    if (!hostProfile) return QStringLiteral("hostMapping/%1").arg(source);
    return QStringLiteral("hostProfiles/%1/%2").arg(hostProfile).arg(source);
}

void AxisMonitor::setHostProfile(int slot) {
    if (slot < 0 || slot > 4 || slot == hostProfile) return;
    releaseVirtualKeys();
    hostProfile=slot;
    emit hostMappingChanged();
}

int AxisMonitor::hostMapping(int source) const {
    if (source < 0 || source >= int(heldOutputs.size())) return 0;
    const int target = mappings.value(hostMappingKey(source),0).toInt();
    return supportedTarget(target) ? target : 0;
}

void AxisMonitor::setHostMapping(int source, int target) {
    if (hostMappingActive() || source < 0 || source >= int(heldOutputs.size())
        || (target != 0 && !supportedTarget(target))) return;
    mappings.setValue(hostMappingKey(source),target);
    emit hostMappingChanged();
}

void AxisMonitor::setHostMappingActive(bool active) {
    if (active == hostMappingActive()) return;
    if (active) {
        int fd = ::open("/dev/uinput",O_WRONLY | O_CLOEXEC | O_NONBLOCK);
        if (fd < 0) {
            mappingMessage=tr("Não foi possível abrir /dev/uinput: %1").arg(QString::fromLocal8Bit(std::strerror(errno)));
            emit hostMappingChanged();
            return;
        }
        uinput_setup setup{};
        std::strncpy(setup.name,"Padloom Keyboard and Mouse",sizeof(setup.name)-1);
        setup.id.bustype=BUS_VIRTUAL;
        bool ready=::ioctl(fd,UI_SET_EVBIT,EV_KEY)==0
            && ::ioctl(fd,UI_SET_EVBIT,EV_REL)==0
            && ::ioctl(fd,UI_SET_RELBIT,REL_X)==0 && ::ioctl(fd,UI_SET_RELBIT,REL_Y)==0;
        for (int code:letterCodes) ready=ready && ::ioctl(fd,UI_SET_KEYBIT,code)==0;
        for (int code:extraCodes) ready=ready && ::ioctl(fd,UI_SET_KEYBIT,code)==0;
        if (!ready || ::ioctl(fd,UI_DEV_SETUP,&setup)<0 || ::ioctl(fd,UI_DEV_CREATE)<0) {
            mappingMessage=tr("Não foi possível criar o dispositivo virtual: %1").arg(QString::fromLocal8Bit(std::strerror(errno)));
            ::close(fd);
            emit hostMappingChanged();
            return;
        }
        virtualDevice=fd;
        mappingMessage.clear();
    } else {
        ::close(virtualDevice);
        virtualDevice=-1;
        heldOutputs.fill(0);
    }
    syncActivity();
    emit hostMappingChanged();
}

bool AxisMonitor::sendVirtualKey(int target, bool pressed) {
    input_event events[2]{};
    events[0].type=EV_KEY;
    events[0].code=target;
    events[0].value=pressed;
    events[1].type=EV_SYN;
    events[1].code=SYN_REPORT;
    if (::write(virtualDevice,events,sizeof(events))==sizeof(events)) return true;
    mappingMessage=tr("A saída virtual foi interrompida.");
    ::close(virtualDevice);
    virtualDevice=-1;
    heldOutputs.fill(0);
    emit hostMappingChanged();
    return false;
}

void AxisMonitor::publishVirtualKey(int source, bool pressed) {
    if (!hostMappingActive()) return;
    auto &held=heldOutputs.at(source);
    if (pressed) {
        const int target=hostMapping(source);
        if (!target || held) return;
        const bool alreadyHeld=std::ranges::find(heldOutputs,target)!=heldOutputs.end();
        if (alreadyHeld || sendVirtualKey(target,true)) held=target;
    } else if (held) {
        const int target=std::exchange(held,0);
        if (std::ranges::find(heldOutputs,target)==heldOutputs.end()) sendVirtualKey(target,false);
    }
}

void AxisMonitor::releaseVirtualKeys() {
    for (size_t source=0; source<heldOutputs.size(); ++source)
        if (heldOutputs[source]) publishVirtualKey(source,false);
}

int AxisMonitor::openInput() {
    const QDir inputs("/sys/class/input");
    int failure = ENODEV;
    for (const auto &event : inputs.entryList({"event*"}, QDir::Dirs | QDir::NoDotAndDotDot)) {
        QDir input(inputs.filePath(event + "/device"));
        if (attribute(input, "id/vendor") != "045e" || attribute(input, "id/product") != "028e") continue;
        QDir usb(input.canonicalPath());
        while (!usb.exists("idVendor") && usb.cdUp()) {}
        if (attribute(usb, "product") != "Flydigi VADER4") continue;
        const auto node = QFile::encodeName("/dev/input/" + event);
        int fd = ::open(node.constData(), O_RDONLY | O_NONBLOCK | O_CLOEXEC);
        if (fd < 0) { failure = errno; continue; }
        input_id id{};
        if (::ioctl(fd, EVIOCGID, &id) == 0 && id.vendor == 0x045e && id.product == 0x028e) return fd;
        ::close(fd);
    }
    return -failure;
}

void AxisMonitor::captureEvents() {
    std::array<std::optional<int>,2> thresholds{};
    if(sample.size()==6) for(int i=0;i<2;++i) {
        const auto range=sample[i+4].toMap();
        thresholds[i]=(range["minimum"].toInt()+range["maximum"].toInt())/2;
    }
    input_event buffer[128];
    ssize_t size;
    const InputHistory::Observer publish = [this](int key, bool pressed, int64_t time) {
        emit transition(key,pressed,time);
        publishVirtualKey(key,pressed);
    };
    while ((size=::read(device,buffer,sizeof(buffer)))>0) {
        for(size_t i=0;i<size_t(size)/sizeof(input_event);++i) {
            const auto &event=buffer[i];
            if (const auto rate=reportCounter.consume(event)) measuredRate=*rate;
            if (event.type==EV_SYN && event.code==SYN_REPORT) sinceReport.restart();
            if (event.type==EV_SYN && event.code==SYN_DROPPED) {
                releaseVirtualKeys();
                emit eventsLost();
            }
            if (auto key=history.consume(event,thresholds,publish)) emit outputPressed(*key);
        }
    }
}

void AxisMonitor::poll() {
    const int previousKey=lastKey(),previousDuration=duration();
    const int previousRate=measuredRate;
    const auto previousMessage = message;
    const auto previousButtons=buttons;
    const auto previousSample = sample;
    if (device < 0) device = openInput();
    if (device < 0) {
        message = device == -EACCES || device == -EPERM
            ? tr("Acesso negado à entrada do controle no Linux.")
            : tr("Aguardando o Vader 4 Pro por cabo…");
    } else {
        captureEvents();
        if (sinceReport.isValid() && sinceReport.elapsed()>1000) {
            measuredRate=0;
            reportCounter={};
            sinceReport.invalidate();
        }
        constexpr std::array axes{ABS_X, ABS_Y, ABS_RX, ABS_RY, ABS_Z, ABS_RZ};
        QVariantList next;
        for (int code : axes) {
            input_absinfo axis{};
            if (::ioctl(device, EVIOCGABS(code), &axis) < 0 || axis.maximum <= axis.minimum) {
                disconnectInput();
                message = tr("Entrada indisponível. Aguardando reconexão…");
                break;
            }
            next.append(QVariantMap{{"raw", axis.value}, {"minimum", axis.minimum}, {"maximum", axis.maximum}});
        }
        if (device >= 0) {
            std::array<unsigned char,(KEY_MAX+8)/8> bits{};
            if (::ioctl(device,EVIOCGKEY(bits.size()),bits.data())<0) {
                disconnectInput(); message=tr("Aguardando reconexão…");
            } else {

                QVariantList active;
                for(size_t i=0;i<InputHistory::keys.size();++i) {
                    int k=InputHistory::keys[i]; if(k && (bits[k/8] & (1u<<(k%8)))) active<<int(i);
                }
                for(int axis:{ABS_HAT0X,ABS_HAT0Y}) {
                    input_absinfo hat{};
                    if (::ioctl(device,EVIOCGABS(axis),&hat)==0 && hat.value) {
                        int key=axis==ABS_HAT0X ? (hat.value>0?1:3) : (hat.value>0?2:0);
                        if (!active.contains(key)) active<<key;
                    }
                }
                sample=next; buttons=active; message.clear();
            }
        }
    }
    if (viewActive || hostMappingActive()) timer.start(device >= 0 ? 40 : 1000);
    else {
        timer.stop();
        disconnectInput();
    }
    if (previousRate!=measuredRate || previousKey!=lastKey() || previousDuration!=duration() || previousMessage != message || previousSample != sample || previousButtons!=buttons) emit changed();
}
