#include "appmodel.h"
#include <QCoreApplication>
#include <algorithm>
#include <QDir>
#include <QDirIterator>
#include <QFile>
#include <QProcess>
#include <QStandardPaths>
#include <QTextStream>

AppModel::AppModel(QObject *parent)
    : QAbstractListModel(parent), m_settings(QStringLiteral("AsahiTV"), QStringLiteral("Shell")) {
    m_favorites = m_settings.value(QStringLiteral("favorites"),
        QStringList{QStringLiteral("asahitv-media"), QStringLiteral("org.gnome.Nautilus"),
                    QStringLiteral("org.gnome.Terminal"), QStringLiteral("asahitv-settings")}).toStringList();
    rescan();
}

int AppModel::rowCount(const QModelIndex &) const { return m_apps.size(); }

QVariant AppModel::data(const QModelIndex &index, int role) const {
    if (!index.isValid() || index.row() < 0 || index.row() >= m_apps.size()) return {};
    const AppEntry &a = m_apps.at(index.row());
    switch (role) {
    case IdRole: return a.id;
    case NameRole: return a.name;
    case GenericRole: return a.genericName;
    case ExecRole: return a.exec;
    case IconRole: return a.icon;
    case CategoriesRole: return a.categories.join(QStringLiteral(";"));
    case FavoriteRole: return m_favorites.contains(a.id);
    }
    return {};
}

QHash<int, QByteArray> AppModel::roleNames() const {
    return {{IdRole, "appId"}, {NameRole, "appName"}, {GenericRole, "genericName"},
            {ExecRole, "execCmd"}, {IconRole, "iconName"}, {CategoriesRole, "categories"},
            {FavoriteRole, "isFavorite"}};
}

AppEntry AppModel::parseDesktopFile(const QString &path) {
    AppEntry e;
    e.id = QFileInfo(path).baseName();
    QFile f(path);
    if (!f.open(QIODevice::ReadOnly | QIODevice::Text)) return e;
    QTextStream in(&f);
    bool inEntry = false;
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line == QLatin1String("[Desktop Entry]")) { inEntry = true; continue; }
        if (line.startsWith(QLatin1Char('['))) { inEntry = false; continue; }
        if (!inEntry) continue;
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq < 0) continue;
        const QString key = line.left(eq).trimmed();
        const QString val = line.mid(eq + 1).trimmed();
        if (key == QLatin1String("Name")) e.name = val;
        else if (key == QLatin1String("GenericName")) e.genericName = val;
        else if (key == QLatin1String("Exec")) e.exec = val;
        else if (key == QLatin1String("Icon")) e.icon = val;
        else if (key == QLatin1String("Categories")) e.categories = val.split(QLatin1Char(';'), Qt::SkipEmptyParts);
        else if (key == QLatin1String("NoDisplay")) e.noDisplay = (val == QLatin1String("true"));
        else if (key == QLatin1String("Terminal")) e.terminal = (val == QLatin1String("true"));
    }
    return e;
}

void AppModel::rescan() {
    beginResetModel();
    m_apps.clear();
    QStringList dirs;
    dirs << QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + QStringLiteral("/applications");
    for (const QString &d : QStandardPaths::standardLocations(QStandardPaths::GenericDataLocation))
        dirs << d + QStringLiteral("/applications");
    dirs.removeDuplicates();

    QHash<QString, AppEntry> byId;
    for (const QString &dir : dirs) {
        QDirIterator it(dir, QStringList{QStringLiteral("*.desktop")}, QDir::Files);
        while (it.hasNext()) {
            AppEntry e = parseDesktopFile(it.next());
            if (e.noDisplay || e.name.isEmpty() || e.exec.isEmpty()) continue;
            byId.insert(e.id, e); // user-local entries override system ones (later dirs first wins below)
        }
    }
    // Re-scan in priority order: user dir last so it wins
    for (auto it = byId.begin(); it != byId.end(); ++it) m_apps.append(it.value());
    std::sort(m_apps.begin(), m_apps.end(), [](const AppEntry &a, const AppEntry &b) {
        return a.name.toLower() < b.name.toLower();
    });
    endResetModel();
    emit countChanged();
}

QString AppModel::idAt(int index) const { return (index>=0 && index<m_apps.size()) ? m_apps.at(index).id : QString(); }
QString AppModel::nameAt(int index) const { return (index>=0 && index<m_apps.size()) ? m_apps.at(index).name : QString(); }
QString AppModel::genericAt(int index) const { return (index>=0 && index<m_apps.size()) ? m_apps.at(index).genericName : QString(); }
QString AppModel::iconAt(int index) const { return (index>=0 && index<m_apps.size()) ? m_apps.at(index).icon : QString(); }
QString AppModel::categoriesAt(int index) const { return (index>=0 && index<m_apps.size()) ? m_apps.at(index).categories.join(QStringLiteral(";")) : QString(); }

void AppModel::launch(int index) {
    if (index < 0 || index >= m_apps.size()) return;
    launchById(m_apps.at(index).id);
}

void AppModel::launchById(const QString &id) {
    const auto it = std::find_if(m_apps.begin(), m_apps.end(), [&](const AppEntry &a) { return a.id == id; });
    if (it == m_apps.end()) { emit launchFailed(QStringLiteral("앱을 찾을 수 없습니다: %1").arg(id)); return; }
    QString cmd = it->exec;
    // Strip desktop field codes
    cmd.replace(QLatin1String("%f"), QString());
    cmd.replace(QLatin1String("%F"), QString());
    cmd.replace(QLatin1String("%u"), QString());
    cmd.replace(QLatin1String("%U"), QString());
    cmd.replace(QLatin1String("%i"), QString());
    cmd.replace(QLatin1String("%c"), QStringLiteral("\"") + it->name + QStringLiteral("\""));
    cmd.replace(QLatin1String("%k"), QString());
    cmd.replace(QLatin1String("%%"), QStringLiteral("%"));
    cmd = cmd.trimmed();

    if (it->terminal) {
        const QString term = QStandardPaths::findExecutable(QStringLiteral("kgx"));
        const QString term2 = QStandardPaths::findExecutable(QStringLiteral("gnome-terminal"));
        const QString term3 = QStandardPaths::findExecutable(QStringLiteral("xterm"));
        const QString t = !term.isEmpty() ? term : (!term2.isEmpty() ? term2 : term3);
        if (!t.isEmpty()) { QProcess::startDetached(t, {QStringLiteral("-e"), QStringLiteral("sh"), QStringLiteral("-c"), cmd}); return; }
    }
    // Use a shell for quoting safety of already-parsed Exec line (desktop spec allows quoting)
    const bool ok = QProcess::startDetached(QStringLiteral("sh"), {QStringLiteral("-c"), QStringLiteral("exec ") + cmd});
    if (!ok) emit launchFailed(QStringLiteral("실행 실패: %1").arg(it->name));
}

void AppModel::toggleFavorite(int index) {
    if (index < 0 || index >= m_apps.size()) return;
    const QString id = m_apps.at(index).id;
    if (m_favorites.contains(id)) m_favorites.removeAll(id); else m_favorites << id;
    saveFavorites();
    emit dataChanged(this->index(index), this->index(index), {FavoriteRole});
    emit favoritesChanged();
}

bool AppModel::isFavorite(int index) const {
    if (index < 0 || index >= m_apps.size()) return false;
    return m_favorites.contains(m_apps.at(index).id);
}

void AppModel::saveFavorites() {
    m_settings.setValue(QStringLiteral("favorites"), m_favorites);
    m_settings.sync();
}

void AppModel::removeApp(int index) {
    if (index < 0 || index >= m_apps.size()) return;
    const QString id = m_apps.at(index).id;
    const QString userFile = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation)
                             + QStringLiteral("/applications/") + id + QStringLiteral(".desktop");
    if (QFile::exists(userFile)) {
        QFile::remove(userFile);
        rescan();
    } else {
        // System app: hide via NoDisplay override in user dir (does not need root)
        const QString contents = QStringLiteral("[Desktop Entry]\nType=Application\nName=%1\nNoDisplay=true\n").arg(m_apps.at(index).name);
        QDir().mkpath(QFileInfo(userFile).absolutePath());
        QFile f(userFile);
        if (f.open(QIODevice::WriteOnly | QIODevice::Text)) { f.write(contents.toUtf8()); f.close(); }
        rescan();
    }
}
