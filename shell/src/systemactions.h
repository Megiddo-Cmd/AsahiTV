#pragma once
#include <QObject>
#include <QString>
class SystemActions : public QObject {
    Q_OBJECT
public:
    explicit SystemActions(QObject *parent = nullptr);
    Q_INVOKABLE void powerOff();
    Q_INVOKABLE void reboot();
    Q_INVOKABLE void suspend();
    Q_INVOKABLE void logout();
    Q_INVOKABLE void openUrl(const QString &url);
    Q_INVOKABLE void runCommand(const QString &program, const QStringList &args);
    Q_INVOKABLE QString userName() const;
    Q_INVOKABLE QString hostName() const;
    Q_INVOKABLE QString systemInfo() const;
    Q_INVOKABLE QString networkAddress() const;
    Q_INVOKABLE bool authenticateCurrentUser(const QString &password);
    Q_INVOKABLE void launchSteamClient();
    // --- Control Center (real system state, no fake toggles) ---
    Q_INVOKABLE int volumePercent() const;
    Q_INVOKABLE void setVolumePercent(int percent);
    Q_INVOKABLE bool sinkMuted() const;
    Q_INVOKABLE void setSinkMuted(bool muted);
    Q_INVOKABLE bool wifiEnabled() const;
    Q_INVOKABLE void setWifiEnabled(bool enabled);
    Q_INVOKABLE bool bluetoothEnabled() const;
    Q_INVOKABLE void setBluetoothEnabled(bool enabled);
    Q_INVOKABLE int brightnessPercent() const;
    Q_INVOKABLE void setBrightnessPercent(int percent);
signals:
    void actionFailed(const QString &message);
};
