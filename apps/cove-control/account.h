// Users: your name, picture and password through AccountsService (the same service KDE's page and
// the login screen use), and a list of the other people on this computer. Changing your password
// asks for confirmation through polkit.
#pragma once

#include <QObject>
#include <QVariantList>

class Account : public QObject
{
    Q_OBJECT
    Q_PROPERTY(bool available READ available NOTIFY changed)
    Q_PROPERTY(QString realName READ realName NOTIFY changed)
    Q_PROPERTY(QString userName READ userName NOTIFY changed)
    // A file:// URL, or empty when there's no picture (the page shows initials).
    Q_PROPERTY(QString picture READ picture NOTIFY changed)
    Q_PROPERTY(bool admin READ admin NOTIFY changed)
    // [{ realName, userName, picture, admin }]
    Q_PROPERTY(QVariantList others READ others NOTIFY changed)
    Q_PROPERTY(QStringList stockPictures READ stockPictures CONSTANT)

public:
    explicit Account(QObject *parent = nullptr);

    bool available() const { return !m_path.isEmpty(); }
    QString realName() const;
    QString userName() const;
    QString picture() const;
    bool admin() const;
    QVariantList others() const { return m_others; }
    QStringList stockPictures() const;

    Q_INVOKABLE void load();
    Q_INVOKABLE void setRealName(const QString &name);
    // A picture file (path or file:// URL); cropped to a square and scaled down first.
    Q_INVOKABLE void setPicture(const QString &file);
    // Hashes the password and hands it to AccountsService; finishes with passwordResult.
    Q_INVOKABLE void setPassword(const QString &password);
    // Whether there's a KDE wallet that was unlocked with the old password at sign-in.
    Q_INVOKABLE bool hasWallet() const;
    Q_INVOKABLE void changeWalletPassword() const;

Q_SIGNALS:
    void changed();
    void passwordResult(bool ok, const QString &message);
    void failed(const QString &message);

private Q_SLOTS:
    void reload();

private:
    QVariantMap readUser(const QString &path) const;

    QString m_path;
    QVariantMap m_me;
    QVariantList m_others;
    int m_pictureVersion = 0;
};
