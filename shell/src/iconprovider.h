#pragma once
#include <QQuickImageProvider>
#include <QIcon>
// Resolves icon-theme names ("image://icons/<name>") to pixmaps so QML
// Image elements can display freedesktop app icons.
class IconProvider : public QQuickImageProvider {
public:
    IconProvider();
    QPixmap requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) override;
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
};
