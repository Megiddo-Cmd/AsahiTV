#include "gamepadreader.h"
#include <QDir>
#include <QSocketNotifier>
#include <QTimer>
#include <cerrno>
#include <fcntl.h>
#include <linux/joystick.h>
#include <sys/ioctl.h>
#include <unistd.h>
GamepadReader::GamepadReader(QObject *parent) : QObject(parent) { QTimer::singleShot(500, this, &GamepadReader::rescan); }
void GamepadReader::rescan() {
    if (m_fd >= 0) return;
    const QDir dir(QStringLiteral("/dev/input"));
    const QStringList names = dir.entryList({QStringLiteral("js*")}, QDir::Files | QDir::System);
    for (const QString &name : names) { openDevice(dir.absoluteFilePath(name)); if (m_fd >= 0) return; }
}
void GamepadReader::openDevice(const QString &path) {
    m_fd = ::open(path.toUtf8().constData(), O_RDONLY | O_NONBLOCK);
    if (m_fd < 0) return;
    char devName[128] = {0};
    m_deviceName = (::ioctl(m_fd, JSIOCGNAME(sizeof(devName)), devName) >= 0) ? QString::fromUtf8(devName) : path;
    m_connected = true; emit connectedChanged();
    m_notifier = new QSocketNotifier(m_fd, QSocketNotifier::Read, this);
    connect(m_notifier, &QSocketNotifier::activated, this, &GamepadReader::onReadyRead);
}
void GamepadReader::closeDevice() {
    if (m_notifier) { m_notifier->setEnabled(false); delete m_notifier; m_notifier = nullptr; }
    if (m_fd >= 0) { ::close(m_fd); m_fd = -1; }
    m_connected = false; m_deviceName.clear(); emit connectedChanged();
}
void GamepadReader::onReadyRead() {
    if (m_fd < 0) return;
    js_event ev; ssize_t n = 0; bool gotAny = false;
    while ((n = ::read(m_fd, &ev, sizeof(ev))) == static_cast<ssize_t>(sizeof(ev))) {
        gotAny = true;
        const quint16 type = ev.type & ~JS_EVENT_INIT;
        if (type == JS_EVENT_BUTTON) {
            const quint16 mask = static_cast<quint16>(1u << qMin<int>(ev.number, 15));
            const bool down = ev.value != 0, wasDown = (m_prevButtons & mask) != 0;
            if (down && !wasDown) {
                switch (ev.number) {
                case 0: emit buttonA(); break;
                case 1: emit buttonB(); break;
                case 2: emit buttonX(); break;
                case 3: emit buttonY(); break;
                case 4: emit leftTrigger(); emit buttonBack(); break;
                case 5: emit rightTrigger(); emit buttonStart(); break;
                case 6: emit buttonBack(); break;
                case 7: emit buttonStart(); break;
                default: break;
                }
            }
            if (down) m_prevButtons |= mask; else m_prevButtons &= ~mask;
        } else if (type == JS_EVENT_AXIS) {
            const qreal v = qBound(-1.0, ev.value / 32767.0, 1.0);
            // D-pad often reported as axes 6/7 on some pads; left stick is 0/1
            if (ev.number == 6 || ev.number == 7) {
                static qint32 prevHat = 0;
                const qint32 cur = (ev.number == 6 ? (ev.value > 12000 ? 1 : ev.value < -12000 ? -1 : 0)
                                                   : (ev.value > 12000 ? 2 : ev.value < -12000 ? -2 : 0));
                if (cur != 0 && prevHat != cur) { if (cur==1) emit dpadRight(); else if (cur==-1) emit dpadLeft(); else if (cur==2) emit dpadDown(); else emit dpadUp(); }
                prevHat = cur; continue;
            }
            if (ev.number == 0) m_axisX = v; else if (ev.number == 1) m_axisY = v; else continue;
            const qreal dead = 0.35;
            const qreal ax = qAbs(m_axisX) > dead ? m_axisX : 0.0;
            const qreal ay = qAbs(m_axisY) > dead ? m_axisY : 0.0;
            if (ax != 0.0 || ay != 0.0) emit axisMoved(ax, ay);
        }
    }
    if (!gotAny && n < 0 && errno != EAGAIN) { closeDevice(); QTimer::singleShot(2000, this, &GamepadReader::rescan); }
}
