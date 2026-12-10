#include "maintenance.h"

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCall>
#include <QDateTime>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QNetworkInterface>
#include <QProcess>
#include <QSettings>

using namespace Qt::StringLiterals;

namespace {
const QString kHelper = u"/usr/lib/cove/cove-system-helper"_s;
const QString kRollback = u"/usr/lib/cove/cove-rollback-apply"_s;
const QString kDownloadTimer = u"cove-update-download.timer"_s;
const QString kSsh = u"sshd.service"_s;
// Written by cove-update-download (root): one "name old -> new" line per pending update.
const QString kPendingFile = u"/var/lib/cove/updates/pending"_s;

bool unitEnabled(const QString &unit)
{
    QProcess p;
    p.start(u"systemctl"_s, {u"is-enabled"_s, u"--quiet"_s, unit});
    return p.waitForFinished(3000) && p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
}

// What a snapshot was taken before, in words. snap-pac describes its snapshots with the
// command line that changed packages ("pacman -Syu", "pacman -S foo", "packagekitd" for Discover).
QString describe(const QString &type, const QString &description)
{
    const QString d = description.toLower();
    if (type == u"single"_s) {
        if (description == u"Fresh install"_s)
            return Maintenance::tr("Fresh install");
        return description.isEmpty() ? Maintenance::tr("Snapshot") : description;
    }
    if (d.contains(u"packagekit"_s) || d.contains(u"-syu"_s) || d.contains(u"-su"_s) || d.contains(u"--sysupgrade"_s))
        return Maintenance::tr("Before an update");
    if (d.contains(u"pacman -r"_s) || d.contains(u"--remove"_s))
        return Maintenance::tr("Before removing software");
    if (d.contains(u"pacman -s"_s) || d.contains(u"pacman -u"_s) || d.contains(u"--sync"_s) || d.contains(u"--upgrade"_s))
        return Maintenance::tr("Before installing software");
    return Maintenance::tr("Before a software change");
}
} // namespace

Maintenance::Maintenance(QObject *parent)
    : QObject(parent)
{
    loadServices();
    loadPending();
}

void Maintenance::refresh()
{
    loadServices();
    loadPending();
    loadSnapshots();
}

QString Maintenance::version() const
{
    QSettings osRelease(u"/etc/os-release"_s, QSettings::IniFormat);
    return osRelease.value(u"PRETTY_NAME"_s).toString();
}

QString Maintenance::remoteAddress() const
{
    for (const QHostAddress &a : QNetworkInterface::allAddresses()) {
        if (a.protocol() == QAbstractSocket::IPv4Protocol && !a.isLoopback() && !a.isLinkLocal())
            return u"%1@%2"_s.arg(qEnvironmentVariable("USER"), a.toString());
    }
    return {};
}

void Maintenance::loadSnapshots()
{
    auto *p = new QProcess(this);
    // --disable-used-space: working out each snapshot's size walks btrfs quota groups and can
    // take minutes on a busy disk; the page doesn't show sizes.
    p->start(u"snapper"_s, {u"--jsonout"_s, u"-c"_s, u"root"_s, u"list"_s, u"--disable-used-space"_s});
    connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus status) {
        p->deleteLater();
        QVariantList list;
        const bool ok = status == QProcess::NormalExit && code == 0;
        if (ok) {
            const QJsonArray all = QJsonDocument::fromJson(p->readAllStandardOutput()).object().value(u"root"_s).toArray();
            for (const QJsonValue &v : all) {
                const QJsonObject s = v.toObject();
                const int number = s.value(u"number"_s).toInt();
                const QString type = s.value(u"type"_s).toString();
                if (number == 0 || type == u"post"_s)
                    continue; // "current", and the after-state of a change (the next pre covers it)
                const QDateTime when = QDateTime::fromString(s.value(u"date"_s).toString(), u"yyyy-MM-dd HH:mm:ss"_s);
                const QString description = s.value(u"description"_s).toString();
                const QJsonValue userdata = s.value(u"userdata"_s);
                list.prepend(QVariantMap{
                    {u"number"_s, number},
                    {u"title"_s, describe(type, description)},
                    {u"detail"_s, description == u"packagekitd"_s ? tr("From Discover") : description},
                    {u"when"_s, QLocale().toString(when, u"dddd d MMMM yyyy, "_s) + QLocale().toString(when.time(), QLocale::ShortFormat)},
                    {u"important"_s, userdata.isObject() && userdata.toObject().value(u"important"_s).toString() == u"yes"_s},
                });
            }
        }
        m_snapshots = list;
        m_snapshotsAvailable = ok;
        m_snapshotsLoaded = true;
        Q_EMIT snapshotsChanged();
    });
    connect(p, &QProcess::errorOccurred, this, [this, p](QProcess::ProcessError e) {
        if (e != QProcess::FailedToStart)
            return;
        p->deleteLater();
        m_snapshots.clear();
        m_snapshotsAvailable = false;
        m_snapshotsLoaded = true;
        Q_EMIT snapshotsChanged();
    });
}

void Maintenance::loadServices()
{
    m_autoDownload = unitEnabled(kDownloadTimer);
    m_remoteLogin = unitEnabled(kSsh);
    Q_EMIT servicesChanged();
}

void Maintenance::loadPending()
{
    QFile f(kPendingFile);
    m_pending.clear();
    m_pendingChecked.clear();
    if (f.open(QIODevice::ReadOnly | QIODevice::Text)) {
        const QString all = QString::fromUtf8(f.readAll());
        for (const QString &line : all.split(u'\n', Qt::SkipEmptyParts))
            m_pending << line.section(u' ', 0, 0);
        m_pendingChecked = QLocale().toString(QFileInfo(f).lastModified(), QLocale::ShortFormat);
    }
    Q_EMIT pendingChanged();
}

void Maintenance::setBusy(bool busy)
{
    if (m_busy == busy)
        return;
    m_busy = busy;
    Q_EMIT busyChanged();
}

void Maintenance::runHelper(const QStringList &args)
{
    auto *p = new QProcess(this);
    setBusy(true);
    connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus) {
        p->deleteLater();
        setBusy(false);
        // 126/127: the password prompt was dismissed or refused; nothing changed, say nothing.
        if (code != 0 && code != 126 && code != 127)
            Q_EMIT actionFailed(QString::fromUtf8(p->readAllStandardError()).trimmed());
        loadServices();
    });
    p->start(u"pkexec"_s, QStringList{kHelper} + args);
}

void Maintenance::setAutoDownload(bool on)
{
    if (on != m_autoDownload)
        runHelper({u"auto-download"_s, on ? u"on"_s : u"off"_s});
}

void Maintenance::setRemoteLogin(bool on)
{
    if (on != m_remoteLogin)
        runHelper({u"remote-login"_s, on ? u"on"_s : u"off"_s});
}

void Maintenance::restore(int number)
{
    auto *p = new QProcess(this);
    setBusy(true);
    connect(p, &QProcess::finished, this, [this, p](int code, QProcess::ExitStatus) {
        p->deleteLater();
        setBusy(false);
        if (code == 126 || code == 127)
            Q_EMIT restoreFinished(false, {});
        else
            Q_EMIT restoreFinished(code == 0, QString::fromUtf8(p->readAllStandardError()).trimmed());
    });
    p->start(u"pkexec"_s, {kRollback, QString::number(number)});
}

void Maintenance::openUpdates() const
{
    QProcess::startDetached(u"plasma-discover"_s, {u"--mode"_s, u"update"_s});
}

void Maintenance::restartComputer() const
{
    QDBusConnection::sessionBus().asyncCall(QDBusMessage::createMethodCall(
        u"org.kde.Shutdown"_s, u"/Shutdown"_s, u"org.kde.Shutdown"_s, u"logoutAndReboot"_s));
}
