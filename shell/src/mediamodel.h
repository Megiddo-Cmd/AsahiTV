#pragma once
#include <QAbstractListModel>
#include <QStringList>
class MediaModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(int count READ rowCount NOTIFY countChanged)
public:
    enum Roles { TitleRole = Qt::UserRole + 1, UrlRole, KindRole, DurationRole };
    explicit MediaModel(QObject *parent = nullptr);
    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role) const override;
    QHash<int, QByteArray> roleNames() const override;
    Q_INVOKABLE void rescan();
    Q_INVOKABLE void setKindFilter(const QString &kind);
    Q_INVOKABLE QString kindAt(int index) const;
    Q_INVOKABLE QString titleAt(int index) const;
    Q_INVOKABLE QString urlAt(int index) const;
signals:
    void countChanged();
private:
    struct Item { QString title; QString path; QString kind; };
    QList<Item> m_all, m_filtered;
    QString m_filter = QStringLiteral("all");
    void applyFilter();
};
