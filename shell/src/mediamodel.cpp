#include "mediamodel.h"
#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>
#include <algorithm>
static const QSet<QString> kVideo = {"mp4","mkv","avi","mov","webm","m4v","ts","mpg","mpeg"};
static const QSet<QString> kAudio = {"mp3","flac","ogg","wav","m4a","aac","opus"};
static const QSet<QString> kImage = {"jpg","jpeg","png","gif","webp","bmp"};
MediaModel::MediaModel(QObject *parent) : QAbstractListModel(parent) { rescan(); }
int MediaModel::rowCount(const QModelIndex &) const { return m_filtered.size(); }
QVariant MediaModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_filtered.size()) return {};
    const Item &it = m_filtered.at(index.row());
    switch (role) {
    case TitleRole: return it.title;
    case UrlRole: return QUrl::fromLocalFile(it.path).toString();
    case KindRole: return it.kind;
    case DurationRole: return QString();
    }
    return {};
}
QHash<int, QByteArray> MediaModel::roleNames() const {
    return {{TitleRole,"title"},{UrlRole,"url"},{KindRole,"kind"},{DurationRole,"duration"}};
}
void MediaModel::rescan() {
    m_all.clear();
    QStringList roots;
    const QString home = QStandardPaths::writableLocation(QStandardPaths::HomeLocation);
    roots << home + QStringLiteral("/Videos") << home + QStringLiteral("/Music") << home + QStringLiteral("/Pictures") << home;
    for (const QString &r : {QStringLiteral("/media"), QStringLiteral("/run/media")}) {
        QDir d(r);
        if (d.exists()) for (const QFileInfo &fi : d.entryInfoList(QDir::Dirs|QDir::NoDotAndDotDot)) roots << fi.absoluteFilePath();
    }
    roots.removeDuplicates();
    QSet<QString> seen;
    for (const QString &root : roots) {
        if (!QDir(root).exists()) continue;
        QDirIterator it(root, QDir::Files|QDir::Readable, QDirIterator::Subdirectories);
        int guard = 0;
        while (it.hasNext() && guard++ < 20000) {
            const QString path = it.next();
            if (seen.contains(path)) continue;
            const QString ext = QFileInfo(path).suffix().toLower();
            QString kind;
            if (kVideo.contains(ext)) kind = QStringLiteral("video");
            else if (kAudio.contains(ext)) kind = QStringLiteral("audio");
            else if (kImage.contains(ext)) kind = QStringLiteral("image");
            else continue;
            seen.insert(path);
            m_all.append({QFileInfo(path).completeBaseName(), path, kind});
        }
    }
    std::sort(m_all.begin(), m_all.end(), [](const Item &a, const Item &b){ return a.title.toLower() < b.title.toLower(); });
    applyFilter();
}
void MediaModel::setKindFilter(const QString &kind) { m_filter = kind; applyFilter(); }
QString MediaModel::kindAt(int index) const {
    if (index < 0 || index >= m_filtered.size()) return QString();
    return m_filtered.at(index).kind;
}
QString MediaModel::titleAt(int index) const { return (index>=0 && index<m_filtered.size()) ? m_filtered.at(index).title : QString(); }
QString MediaModel::urlAt(int index) const { return (index>=0 && index<m_filtered.size()) ? QUrl::fromLocalFile(m_filtered.at(index).path).toString() : QString(); }
void MediaModel::applyFilter() {
    beginResetModel(); m_filtered.clear();
    for (const Item &it : m_all) if (m_filter == QLatin1String("all") || it.kind == m_filter) m_filtered.append(it);
    endResetModel();
    emit countChanged();
}
