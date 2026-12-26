#pragma once
#include <QAbstractListModel>
#include <QSettings>
#include <QStringList>

struct AppEntry {
    QString id;        // .desktop file base name
    QString name;
    QString genericName;
    QString exec;
    QString icon;      // icon theme name or absolute path
    QStringList categories;
    bool noDisplay = false;
    bool terminal = false;
};

class AppModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(QStringList favorites READ favorites NOTIFY favoritesChanged)
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
public:
    enum Roles { IdRole = Qt::UserRole + 1, NameRole, GenericRole, ExecRole, IconRole, CategoriesRole, FavoriteRole };
    explicit AppModel(QObject *parent = nullptr);
    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;

    Q_INVOKABLE void rescan();
    Q_INVOKABLE void launch(int index);
    Q_INVOKABLE void launchById(const QString &id);
    Q_INVOKABLE void toggleFavorite(int index);
    Q_INVOKABLE void removeApp(int index);           // removes user .desktop copy if present
    Q_INVOKABLE QString idAt(int index) const;
    Q_INVOKABLE QString nameAt(int index) const;
    Q_INVOKABLE QString genericAt(int index) const;
    Q_INVOKABLE QString iconAt(int index) const;
    Q_INVOKABLE QString categoriesAt(int index) const;
    Q_INVOKABLE bool isFavorite(int index) const;
    QStringList favorites() const { return m_favorites; }

signals:
    void favoritesChanged();
    void launchFailed(const QString &message);
    void countChanged();

private:
    QList<AppEntry> m_apps;
    QStringList m_favorites;
    QSettings m_settings;
    void saveFavorites();
    static AppEntry parseDesktopFile(const QString &path);
};
