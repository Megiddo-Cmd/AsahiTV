#include "remotebridge.h"
#include <QJsonDocument>
#include <QJsonObject>
#include <QTimer>

static const QString kSocketPath = QStringLiteral("/run/asahitv/remote.sock");

RemoteBridge::RemoteBridge(QObject *parent) : QObject(parent) {
    m_socket = new QLocalSocket(this);
    connect(m_socket, &QLocalSocket::readyRead, this, &RemoteBridge::onReadyRead);
    connect(m_socket, &QLocalSocket::connected, this, &RemoteBridge::onConnected);
    connect(m_socket, &QLocalSocket::disconnected, this, &RemoteBridge::onDisconnected);
connect(m_socket, &QLocalSocket::errorOccurred, this, &RemoteBridge::onSocketError);
    // auto-connect attempt shortly after start; server may not be up yet on first boot
    QTimer::singleShot(300, this, &RemoteBridge::connectToServer);
}

void RemoteBridge::connectToServer() {
    if (m_socket->state() == QLocalSocket::ConnectedState) return;
    m_socket->connectToServer(kSocketPath, QIODevice::ReadWrite);
}

void RemoteBridge::disconnectFromServer() {
    m_socket->disconnectFromServer();
}

void RemoteBridge::onConnected() {
    m_connected = true;
    m_reconnectDelayMs = 1000;
    emit connectedChanged();
    emit serverLog(QStringLiteral("Remote Server 연결됨"));
    sendJson(QJsonObject{{QStringLiteral("type"), QStringLiteral("hello")},
                         {QStringLiteral("role"), QStringLiteral("shell")}});
}

void RemoteBridge::onDisconnected() {
    if (m_connected) {
        m_connected = false;
        emit connectedChanged();
        emit serverLog(QStringLiteral("Remote Server 연결 끊김 — 재연결 시도 중"));
    }
    scheduleReconnect();
}

void RemoteBridge::onSocketError(QLocalSocket::LocalSocketError) {
    if (!m_connected) scheduleReconnect();
}

void RemoteBridge::scheduleReconnect() {
    QTimer::singleShot(m_reconnectDelayMs, this, &RemoteBridge::connectToServer);
    m_reconnectDelayMs = qMin(m_reconnectDelayMs * 2, 10000);
}

void RemoteBridge::sendJson(const QJsonObject &obj) {
    if (m_socket->state() != QLocalSocket::ConnectedState) return;
    m_socket->write(QJsonDocument(obj).toJson(QJsonDocument::Compact) + '\n');
}

void RemoteBridge::requestPairingPayload() {
    sendJson(QJsonObject{{QStringLiteral("type"), QStringLiteral("request_pairing_payload")}});
}

void RemoteBridge::approvePairing() {
    sendJson(QJsonObject{{QStringLiteral("type"), QStringLiteral("approve_pairing")}});
}

void RemoteBridge::denyPairing() {
    sendJson(QJsonObject{{QStringLiteral("type"), QStringLiteral("deny_pairing")}});
}

void RemoteBridge::sendShellCommand(const QString &cmd) {
    sendJson(QJsonObject{{QStringLiteral("type"), QStringLiteral("shell_command")},
                         {QStringLiteral("command"), cmd}});
}

void RemoteBridge::onReadyRead() {
    m_buffer += m_socket->readAll();
    while (true) {
        const int nl = m_buffer.indexOf('\n');
        if (nl < 0) break;
        const QByteArray line = m_buffer.left(nl);
        m_buffer.remove(0, nl + 1);
        if (line.trimmed().isEmpty()) continue;
        QJsonParseError err;
        const QJsonDocument doc = QJsonDocument::fromJson(line, &err);
        if (err.error != QJsonParseError::NoError || !doc.isObject()) continue;
        handleMessage(doc.object());
    }
}

void RemoteBridge::handleMessage(const QJsonObject &obj) {
    const QString type = obj.value(QStringLiteral("type")).toString();
    if (type == QLatin1String("pairing_payload")) {
        m_pairingPayload = obj.value(QStringLiteral("payload")).toString();
        emit pairingPayloadChanged();
    } else if (type == QLatin1String("pairing_request")) {
        m_peerDevice = obj.value(QStringLiteral("device")).toString();
        emit peerChanged();
        emit pairingRequested(m_peerDevice);
    } else if (type == QLatin1String("pairing_result")) {
        const bool ok = obj.value(QStringLiteral("success")).toBool();
        const QString msg = obj.value(QStringLiteral("message")).toString();
        if (ok) { m_peerDevice = obj.value(QStringLiteral("device")).toString(); emit peerChanged(); }
        emit pairingResult(ok, msg);
    } else if (type == QLatin1String("remote_key")) {
        emit remoteKey(obj.value(QStringLiteral("key")).toString());
    } else if (type == QLatin1String("remote_pointer")) {
        emit remotePointer(obj.value(QStringLiteral("dx")).toDouble(),
                           obj.value(QStringLiteral("dy")).toDouble());
    } else if (type == QLatin1String("remote_click")) {
        emit remoteClick();
    } else if (type == QLatin1String("remote_scroll")) {
        emit remoteScroll(obj.value(QStringLiteral("dy")).toDouble());
    } else if (type == QLatin1String("remote_text")) {
        emit remoteText(obj.value(QStringLiteral("text")).toString());
    } else if (type == QLatin1String("remote_volume")) {
        emit remoteVolume(obj.value(QStringLiteral("delta")).toDouble());
    } else if (type == QLatin1String("peer_disconnected")) {
        m_peerDevice.clear();
        emit peerChanged();
    } else if (type == QLatin1String("log")) {
        emit serverLog(obj.value(QStringLiteral("message")).toString());
    }
}
