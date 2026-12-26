#pragma once
#include <QObject>
#include <QString>
#include <QUrl>

// Generates a QR PNG (via libqrencode when available) for the pairing payload text.
class QrProvider : public QObject {
    Q_OBJECT
    Q_PROPERTY(QUrl imageUrl READ imageUrl NOTIFY imageUrlChanged)
public:
    explicit QrProvider(QObject *parent = nullptr);
    QUrl imageUrl() const { return m_url; }
    Q_INVOKABLE bool generate(const QString &text);

signals:
    void imageUrlChanged();
    void generationFailed(const QString &message);

private:
    QUrl m_url;
    int m_counter = 0;
};
