#include "axis_monitor.hpp"

#include <QDir>
#include <QFile>
#include <cerrno>
#include <fcntl.h>
#include <linux/input.h>
#include <sys/ioctl.h>
#include <unistd.h>

static QByteArray attribute(const QDir &dir, const char *name) {
    QFile file(dir.filePath(name));
    return file.open(QIODevice::ReadOnly) ? file.readLine().trimmed() : QByteArray{};
}

AxisMonitor::AxisMonitor() {
    connect(&timer, &QTimer::timeout, this, &AxisMonitor::poll);
}

AxisMonitor::~AxisMonitor() { disconnectInput(); }

void AxisMonitor::disconnectInput() {
    if (device >= 0) ::close(device);
    device = -1;
    sample.clear(); buttons.clear(); history={};
}

void AxisMonitor::setActive(bool active) {
    if (!active) {
        timer.stop();
        disconnectInput();
        message.clear();
        emit changed();
    } else if (!timer.isActive()) {
        poll();
    }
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
    while ((size=::read(device,buffer,sizeof(buffer)))>0)
        for(size_t i=0;i<size_t(size)/sizeof(input_event);++i)
            if (auto key=history.consume(buffer[i],thresholds)) emit outputPressed(*key);
}

void AxisMonitor::poll() {
    const int previousKey=lastKey(),previousDuration=duration();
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
    timer.start(device >= 0 ? 40 : 1000);
    if (previousKey!=lastKey() || previousDuration!=duration() || previousMessage != message || previousSample != sample || previousButtons!=buttons) emit changed();
}
