#pragma once

#include "input_history.hpp"
#include <QObject>
#include <QElapsedTimer>
#include <QSettings>
#include <QTimer>
#include <QVariantList>
#include <array>

class AxisMonitor final : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList values READ values NOTIFY changed)
    Q_PROPERTY(QVariantList pressed READ pressed NOTIFY changed)
    Q_PROPERTY(int lastKey READ lastKey NOTIFY changed)
    Q_PROPERTY(int duration READ duration NOTIFY changed)
    Q_PROPERTY(QString status READ status NOTIFY changed)
    Q_PROPERTY(int reportRate READ reportRate NOTIFY changed)
    Q_PROPERTY(bool hostMappingActive READ hostMappingActive NOTIFY hostMappingChanged)
    Q_PROPERTY(QString hostMappingStatus READ hostMappingStatus NOTIFY hostMappingChanged)
public:
    AxisMonitor();
    ~AxisMonitor() override;
    QVariantList values() const { return sample; }
    QVariantList pressed() const { return buttons; }
    int lastKey() const {return history.last;}
    int duration() const {return history.duration;}
    QString status() const { return message; }
    int reportRate() const { return measuredRate; }
    bool hostMappingActive() const { return virtualDevice >= 0; }
    QString hostMappingStatus() const { return mappingMessage; }
    Q_INVOKABLE void setActive(bool active);
    Q_INVOKABLE QVariantList hostTargets() const;
    Q_INVOKABLE int hostMapping(int source) const;
    Q_INVOKABLE void setHostMapping(int source, int target);
    Q_INVOKABLE void setHostProfile(int slot);
    Q_INVOKABLE void setHostMappingActive(bool active);
signals:
    void changed();
    void outputPressed(int key);
    void transition(int key, bool pressed, qint64 microseconds);
    void eventsLost();
    void hostMappingChanged();
private:
    void poll();
    void disconnectInput();
    int openInput();
    void captureEvents();
    void syncActivity();
    void publishVirtualKey(int source, bool pressed);
    bool sendVirtualKey(int target, bool pressed);
    void releaseVirtualKeys();
    QString hostMappingKey(int source) const;
    InputHistory history;
    InputReportRate reportCounter;
    QElapsedTimer sinceReport;
    int measuredRate = 0;
    QTimer timer;
    bool viewActive = false;
    int virtualDevice = -1;
    int hostProfile = 0;
    QSettings mappings{"Padloom", "Padloom"};
    std::array<int, InputHistory::keys.size()> heldOutputs{};
    QString mappingMessage;
    int device = -1;
    QVariantList sample, buttons;
    QString message;
};
