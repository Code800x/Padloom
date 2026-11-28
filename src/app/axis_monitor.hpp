#pragma once

#include "input_history.hpp"
#include <QObject>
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
public:
    AxisMonitor();
    ~AxisMonitor() override;
    QVariantList values() const { return sample; }
    QVariantList pressed() const { return buttons; }
    int lastKey() const {return history.last;}
    int duration() const {return history.duration;}
    QString status() const { return message; }
    Q_INVOKABLE void setActive(bool active);
signals:
    void changed();
    void outputPressed(int key);
private:
    void poll();
    void disconnectInput();
    int openInput();
    void captureEvents();
    InputHistory history;
    QTimer timer;
    int device = -1;
    QVariantList sample, buttons;
    QString message;
};
