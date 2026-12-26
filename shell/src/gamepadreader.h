#pragma once
#include <QObject>
#include <QString>
// Linux joystick API (/dev/input/js*) reader. Qt6 has no official Gamepad
// module on Ubuntu, so talk to the kernel device directly.
// Standard mapping (Xbox-style): 0=A(확인) 1=B(뒤로) 2=X(메뉴) 3=Y(홈) 4=LB 5=RB 6=Back 7=Start
class GamepadReader : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(QString deviceName READ deviceName NOTIFY connectedChanged)
public:
    explicit GamepadReader(QObject *parent = nullptr);
    bool connected() const { return m_connected; }
    QString deviceName() const { return m_deviceName; }
    Q_INVOKABLE void rescan();
signals:
    void connectedChanged();
    void dpadLeft(); void dpadRight(); void dpadUp(); void dpadDown();
    void buttonA(); void buttonB(); void buttonX(); void buttonY();
    void buttonBack(); void buttonStart();
    void leftTrigger(); void rightTrigger();
    void axisMoved(qreal x, qreal y);
private:
    void openDevice(const QString &path);
    void closeDevice();
    void onReadyRead();
    bool m_connected = false;
    QString m_deviceName;
    int m_fd = -1;
    class QSocketNotifier *m_notifier = nullptr;
    quint16 m_prevButtons = 0;
    qreal m_axisX = 0, m_axisY = 0;
};
