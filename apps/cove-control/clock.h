// Date & Time: time zone, network time and the clock through systemd-timedated (asking for
// confirmation through polkit where it needs it), and the top bar clock's own settings
// (24-hour time, date beside it), which Plasma keeps in the clock widget's config.
#pragma once

#include <QObject>
#include <QTimer>
#include <QVariantList>

class Clock : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString timeZone READ timeZone NOTIFY changed)
    // "Berlin, Germany", "UTC+01:00"
    Q_PROPERTY(QString timeZoneName READ timeZoneName NOTIFY changed)
    Q_PROPERTY(QString timeZoneOffset READ timeZoneOffset NOTIFY changed)
    Q_PROPERTY(bool automatic READ automatic NOTIFY changed)
    Q_PROPERTY(bool canAutomatic READ canAutomatic NOTIFY changed)
    Q_PROPERTY(bool synchronized READ synchronized NOTIFY changed)
    // Now, in the system's time zone: "18:47" / "6:47 PM" and "Tuesday 8 December 2026".
    Q_PROPERTY(QString time READ time NOTIFY tick)
    Q_PROPERTY(QString date READ date NOTIFY tick)
    // For the manual fields: "2026-12-08" and "18:47".
    Q_PROPERTY(QString isoDate READ isoDate NOTIFY tick)
    Q_PROPERTY(QString isoTime READ isoTime NOTIFY tick)
    Q_PROPERTY(bool use24h READ use24h NOTIFY changed)
    Q_PROPERTY(bool showDate READ showDate NOTIFY changed)

public:
    explicit Clock(QObject *parent = nullptr);

    QString timeZone() const { return m_timeZone; }
    QString timeZoneName() const;
    QString timeZoneOffset() const;
    bool automatic() const { return m_ntp; }
    bool canAutomatic() const { return m_canNtp; }
    bool synchronized() const { return m_synced; }
    QString time() const;
    QString date() const;
    QString isoDate() const;
    QString isoTime() const;
    bool use24h() const { return m_use24h; }
    bool showDate() const { return m_showDate; }

    Q_INVOKABLE void load();
    // Time zones for the picker: [{ key: "Europe/Berlin", title: "Berlin", subtitle, search }]
    Q_INVOKABLE QVariantList timeZones() const;
    Q_INVOKABLE void setTimeZone(const QString &id);
    Q_INVOKABLE void setAutomatic(bool on);
    // "2026-12-08", "18:47"; false when they can't be read.
    Q_INVOKABLE bool setDateTime(const QString &date, const QString &time);
    Q_INVOKABLE void setUse24h(bool on);
    Q_INVOKABLE void setShowDate(bool on);

Q_SIGNALS:
    void changed();
    void tick();
    void failed(const QString &message);

private Q_SLOTS:
    void reload();

private:
    void call(const QString &method, const QVariantList &args, const QString &failure);
    void readClockWidget();
    void writeClockWidget(const QString &key, const QString &jsValue);

    QString m_timeZone;
    bool m_ntp = false;
    bool m_canNtp = false;
    bool m_synced = false;
    bool m_use24h = true;
    bool m_showDate = true;
    bool m_connected = false;
    QTimer m_timer;
};
