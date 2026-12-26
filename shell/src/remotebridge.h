#pragma once
#include <QLocalSocket>
#include <QObject>
#include <QString>

// Talks to asahitv-remote-server over a Unix stream socket.
// Server -> Shell: pairing_request / pairing_result / remote_key / pointer / text / media commands
// Shell  -> Server: approve / deny / request_pairing_payload / status
class RemoteBridge : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool connected READ connected NOTIFY connectedChanged)
    Q_PROPERTY(QString peerDevice READ peerDevice NOTIFY peerChanged)
    Q_PROPERTY(QString pairingPayload READ pairingPayload NOTIFY pairingPayloadChanged)
public:
    explicit RemoteBridge(QObject *parent = nullptr);
    bool connected() const { return m_connected; }
    QString peerDevice() const { return m_peerDevice; }
    QString pairingPayload() const { return m_pairingPayload; }

    Q_INVOKABLE void connectToServer();
    Q_INVOKABLE void disconnectFromServer();
    Q_INVOKABLE void requestPairingPayload();   // asks server for fresh one-time QR payload
    Q_INVOKABLE void approvePairing();
    Q_INVOKABLE void denyPairing();
    Q_INVOKABLE void sendShellCommand(const QString &cmd); // e.g. "home","back"

signals:
    void connectedChanged();
    void peerChanged();
    void pairingPayloadChanged();
    void pairingRequested(const QString &deviceName);
    void pairingResult(bool success, const QString &message);
    void remoteKey(const QString &key);          // up/down/left/right/enter/back/home/menu/playpause/...
    void remotePointer(qreal dx, qreal dy);      // relative touchpad delta
    void remoteClick();
    void remoteScroll(qreal dy);
    void remoteText(const QString &text);
    void remoteVolume(qreal delta);
    void serverLog(const QString &message);

private slots:
    void onReadyRead();
    void onConnected();
    void onDisconnected();
    void onSocketError(QLocalSocket::LocalSocketError err);

private:
    void sendJson(const QJsonObject &obj);
    void handleMessage(const QJsonObject &obj);
    QLocalSocket *m_socket = nullptr;
    bool m_connected = false;
    QString m_peerDevice;
    QString m_pairingPayload;
    QByteArray m_buffer;
    int m_reconnectDelayMs = 1000;
    void scheduleReconnect();
};
