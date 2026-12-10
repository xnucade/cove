#include "account.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QDBusPendingCallWatcher>
#include <QDBusPendingReply>
#include <QDBusReply>
#include <QDir>
#include <QFileInfo>
#include <QImage>
#include <QStandardPaths>
#include <QUrl>

#include <crypt.h>
#include <unistd.h>

#include <algorithm>
#include <memory>

using namespace Qt::StringLiterals;

namespace
{
const QString kService = u"org.freedesktop.Accounts"_s;
const QString kManagerPath = u"/org/freedesktop/Accounts"_s;
const QString kUserIface = u"org.freedesktop.Accounts.User"_s;

QDBusMessage userCall(const QString &path, const QString &method, const QVariantList &args)
{
    auto msg = QDBusMessage::createMethodCall(kService, path, kUserIface, method);
    msg.setArguments(args);
    // Changes that need an administrator show polkit's prompt instead of failing.
    msg.setInteractiveAuthorizationAllowed(true);
    return msg;
}

QString friendlyError(const QDBusError &e)
{
    if (e.name().contains(u"PermissionDenied"_s) || e.name().contains(u"NotAuthorized"_s))
        return QObject::tr("It wasn't confirmed, so nothing changed.");
    return e.message().isEmpty() ? e.name() : e.message();
}
} // namespace

Account::Account(QObject *parent)
    : QObject(parent)
{
}

QString Account::realName() const { return m_me.value(u"realName"_s).toString(); }
QString Account::userName() const { return m_me.value(u"userName"_s).toString(); }
QString Account::picture() const { return m_me.value(u"picture"_s).toString(); }
bool Account::admin() const { return m_me.value(u"admin"_s).toBool(); }

void Account::load()
{
    if (m_path.isEmpty()) {
        auto msg = QDBusMessage::createMethodCall(kService, kManagerPath, kService, u"FindUserById"_s);
        msg << qint64(getuid());
        const QDBusReply<QDBusObjectPath> reply = QDBusConnection::systemBus().call(msg, QDBus::Block, 3000);
        if (!reply.isValid())
            return;
        m_path = reply.value().path();
        auto bus = QDBusConnection::systemBus();
        bus.connect(kService, m_path, kUserIface, u"Changed"_s, this, SLOT(reload()));
        bus.connect(kService, kManagerPath, kService, u"UserAdded"_s, this, SLOT(reload()));
        bus.connect(kService, kManagerPath, kService, u"UserDeleted"_s, this, SLOT(reload()));
    }
    reload();
}

QVariantMap Account::readUser(const QString &path) const
{
    auto msg = QDBusMessage::createMethodCall(kService, path, u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s);
    msg << kUserIface;
    const QDBusReply<QVariantMap> reply = QDBusConnection::systemBus().call(msg, QDBus::Block, 3000);
    if (!reply.isValid())
        return {};
    const QVariantMap p = reply.value();
    const QString icon = p.value(u"IconFile"_s).toString();
    QString picture;
    if (!icon.isEmpty() && QFileInfo(icon).isFile() && QFileInfo(icon).size() > 0)
        picture = QUrl::fromLocalFile(icon).toString() + u"?v="_s + QString::number(m_pictureVersion);
    return {{u"realName"_s, p.value(u"RealName"_s).toString()},
            {u"userName"_s, p.value(u"UserName"_s).toString()},
            {u"picture"_s, picture},
            {u"admin"_s, p.value(u"AccountType"_s).toInt() == 1},
            {u"system"_s, p.value(u"SystemAccount"_s).toBool()}};
}

void Account::reload()
{
    if (m_path.isEmpty())
        return;
    ++m_pictureVersion; // the file keeps its name when the picture changes
    m_me = readUser(m_path);

    m_others.clear();
    auto msg = QDBusMessage::createMethodCall(kService, kManagerPath, kService, u"ListCachedUsers"_s);
    const QDBusReply<QList<QDBusObjectPath>> reply = QDBusConnection::systemBus().call(msg, QDBus::Block, 3000);
    if (reply.isValid()) {
        for (const QDBusObjectPath &p : reply.value()) {
            if (p.path() == m_path)
                continue;
            const QVariantMap u = readUser(p.path());
            if (!u.isEmpty() && !u.value(u"system"_s).toBool())
                m_others.append(u);
        }
    }
    Q_EMIT changed();
}

QStringList Account::stockPictures() const
{
    QStringList out;
    const QStringList dirs = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, u"plasma/avatars"_s,
                                                       QStandardPaths::LocateDirectory);
    for (const QString &d : dirs) {
        const QFileInfoList files = QDir(d).entryInfoList({u"*.png"_s, u"*.jpg"_s}, QDir::Files, QDir::Name);
        for (const QFileInfo &f : files)
            out.append(QUrl::fromLocalFile(f.absoluteFilePath()).toString());
    }
    return out;
}

void Account::setRealName(const QString &name)
{
    const QString trimmed = name.trimmed();
    if (m_path.isEmpty() || trimmed.isEmpty() || trimmed == realName())
        return;
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(userCall(m_path, u"SetRealName"_s, {trimmed})), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        if (w->isError())
            Q_EMIT failed(tr("Couldn't change your name: %1").arg(friendlyError(w->error())));
        reload();
    });
}

void Account::setPicture(const QString &file)
{
    if (m_path.isEmpty())
        return;
    const QString path = QUrl::fromUserInput(file).toLocalFile();
    QString use = path;
    // Pictures of our own are cropped to a square and kept small; AccountsService refuses big files.
    if (!path.startsWith(u"/usr/share/"_s)) {
        QImage img(path);
        if (img.isNull()) {
            Q_EMIT failed(tr("That file isn't a picture Settings can read."));
            return;
        }
        const int side = std::min(img.width(), img.height());
        img = img.copy((img.width() - side) / 2, (img.height() - side) / 2, side, side)
                  .scaled(256, 256, Qt::IgnoreAspectRatio, Qt::SmoothTransformation);
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
        QDir().mkpath(dir);
        use = dir + u"/picture.png"_s;
        if (!img.save(use, "PNG")) {
            Q_EMIT failed(tr("Couldn't prepare the picture."));
            return;
        }
    }
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(userCall(m_path, u"SetIconFile"_s, {use})), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        if (w->isError())
            Q_EMIT failed(tr("Couldn't change your picture: %1").arg(friendlyError(w->error())));
        reload();
    });
}

void Account::setPassword(const QString &password)
{
    if (m_path.isEmpty() || password.isEmpty())
        return;
    // AccountsService takes a crypt(3) hash; libxcrypt picks the system's default method.
    char *salt = crypt_gensalt_ra(nullptr, 0, nullptr, 0);
    if (!salt) {
        Q_EMIT passwordResult(false, tr("Couldn't prepare the new password."));
        return;
    }
    auto data = std::make_unique<crypt_data>();
    const QByteArray utf8 = password.toUtf8();
    const char *hashed = crypt_r(utf8.constData(), salt, data.get());
    free(salt);
    if (!hashed || hashed[0] == '*') {
        Q_EMIT passwordResult(false, tr("Couldn't prepare the new password."));
        return;
    }
    const QString hash = QString::fromLatin1(hashed);
    auto msg = userCall(m_path, u"SetPassword"_s, {hash, QString()});
    // Long enough for someone to read polkit's prompt and type a password.
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(msg, 5 * 60 * 1000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        if (w->isError())
            Q_EMIT passwordResult(false, friendlyError(w->error()));
        else
            Q_EMIT passwordResult(true, QString());
    });
}

static QDBusMessage walletCall(const QString &method)
{
    return QDBusMessage::createMethodCall(u"org.kde.kwalletd6"_s, u"/modules/kwalletd6"_s, u"org.kde.KWallet"_s, method);
}

bool Account::hasWallet() const
{
    const QDBusReply<QStringList> reply = QDBusConnection::sessionBus().call(walletCall(u"wallets"_s), QDBus::Block, 3000);
    return reply.isValid() && reply.value().contains(u"kdewallet"_s);
}

void Account::changeWalletPassword() const
{
    // The wallet asks for its old and new password in its own window.
    auto msg = walletCall(u"changePassword"_s);
    msg << u"kdewallet"_s << qlonglong(0) << u"Settings"_s;
    QDBusConnection::sessionBus().asyncCall(msg);
}
