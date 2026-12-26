#include "iconprovider.h"
#include <QIcon>
#include <QPixmap>
IconProvider::IconProvider() : QQuickImageProvider(QQuickImageProvider::Pixmap) {}
static QString cleanName(const QString &id) {
    QString name = id;
    const int slash = name.lastIndexOf('/');
    if (slash > 0 && name.mid(slash + 1).toInt() > 0) name = name.left(slash);
    return name;
}
static QPixmap iconPixmap(const QString &id, const QSize &requestedSize) {
    int want = requestedSize.isValid() && requestedSize.width() > 0 ? requestedSize.width() : 256;
    QPixmap pm = QIcon::fromTheme(cleanName(id)).pixmap(want);
    if (pm.isNull()) pm = QIcon::fromTheme(QStringLiteral("application-x-executable")).pixmap(want);
    return pm;
}
QPixmap IconProvider::requestPixmap(const QString &id, QSize *size, const QSize &requestedSize) {
    QPixmap pm = iconPixmap(id, requestedSize);
    if (size) *size = pm.size();
    return pm;
}
QImage IconProvider::requestImage(const QString &id, QSize *size, const QSize &requestedSize) {
    QPixmap pm = iconPixmap(id, requestedSize);
    if (size) *size = pm.size();
    return pm.toImage();
}
