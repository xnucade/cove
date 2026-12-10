// Updates & Recovery, and Remote Login: the settings that change the system itself.
// Reading needs no password: snapper lists snapshots for the wheel group (ALLOW_GROUPS, set by
// the installer), unit states come from systemctl, and the background download job leaves its
// list of pending updates in /var/lib/cove. Changes go through pkexec to two small root helpers
// (/usr/lib/cove/cove-system-helper and cove-rollback-apply), each behind its own polkit action.
#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>

class QProcess;

class Maintenance : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantList snapshots READ snapshots NOTIFY snapshotsChanged)
    Q_PROPERTY(bool snapshotsLoaded READ snapshotsLoaded NOTIFY snapshotsChanged)
    Q_PROPERTY(bool snapshotsAvailable READ snapshotsAvailable NOTIFY snapshotsChanged)
    Q_PROPERTY(bool autoDownload READ autoDownload NOTIFY servicesChanged)
    Q_PROPERTY(bool remoteLogin READ remoteLogin NOTIFY servicesChanged)
    Q_PROPERTY(QString remoteAddress READ remoteAddress NOTIFY servicesChanged)
    Q_PROPERTY(QStringList pendingUpdates READ pendingUpdates NOTIFY pendingChanged)
    Q_PROPERTY(QString pendingChecked READ pendingChecked NOTIFY pendingChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(QString version READ version CONSTANT)

public:
    explicit Maintenance(QObject *parent = nullptr);

    QVariantList snapshots() const { return m_snapshots; }
    bool snapshotsLoaded() const { return m_snapshotsLoaded; }
    bool snapshotsAvailable() const { return m_snapshotsAvailable; }
    bool autoDownload() const { return m_autoDownload; }
    bool remoteLogin() const { return m_remoteLogin; }
    QString remoteAddress() const;
    QStringList pendingUpdates() const { return m_pending; }
    QString pendingChecked() const { return m_pendingChecked; }
    bool busy() const { return m_busy; }
    QString version() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setAutoDownload(bool on);
    Q_INVOKABLE void setRemoteLogin(bool on);
    // Makes snapshot `number` the system from the next start. Emits restoreFinished.
    Q_INVOKABLE void restore(int number);
    Q_INVOKABLE void openUpdates() const;
    Q_INVOKABLE void restartComputer() const;

Q_SIGNALS:
    void snapshotsChanged();
    void servicesChanged();
    void pendingChanged();
    void busyChanged();
    void restoreFinished(bool ok, const QString &message);
    void actionFailed(const QString &message);

private:
    void loadSnapshots();
    void loadServices();
    void loadPending();
    void runHelper(const QStringList &args);
    void setBusy(bool busy);

    QVariantList m_snapshots;
    bool m_snapshotsLoaded = false;
    bool m_snapshotsAvailable = true;
    bool m_autoDownload = false;
    bool m_remoteLogin = false;
    QStringList m_pending;
    QString m_pendingChecked;
    bool m_busy = false;
};
