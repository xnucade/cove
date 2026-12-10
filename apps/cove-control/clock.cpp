#include "clock.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusPendingCallWatcher>
#include <QDBusReply>
#include <QDateTime>
#include <QFile>
#include <QLocale>
#include <QTimeZone>

#include <algorithm>

using namespace Qt::StringLiterals;

namespace
{
const QString kService = u"org.freedesktop.timedate1"_s;
const QString kPath = u"/org/freedesktop/timedate1"_s;
// Cove's own clock, and Plasma's for bars set up before it (both keep the same Appearance keys).
const QStringList kClockPlugins = {u"org.cove.clock"_s, u"org.kde.plasma.digitalclock"_s};

QString cityOf(const QString &id)
{
    QString city = id.section(u'/', -1);
    city.replace(u'_', u' ');
    return city;
}

QString offsetText(const QTimeZone &tz)
{
    const int secs = tz.offsetFromUtc(QDateTime::currentDateTimeUtc());
    if (secs == 0)
        return u"UTC"_s;
    const int mins = std::abs(secs) / 60;
    return u"UTC%1%2:%3"_s.arg(secs < 0 ? u"−"_s : u"+"_s)
        .arg(mins / 60, 2, 10, u'0')
        .arg(mins % 60, 2, 10, u'0');
}
} // namespace

Clock::Clock(QObject *parent)
    : QObject(parent)
{
    m_timer.setInterval(1000);
    connect(&m_timer, &QTimer::timeout, this, &Clock::tick);
}

void Clock::load()
{
    if (!m_connected) {
        m_connected = true;
        QDBusConnection::systemBus().connect(kService, kPath, u"org.freedesktop.DBus.Properties"_s,
                                             u"PropertiesChanged"_s, this, SLOT(reload()));
        m_timer.start();
    }
    reload();
    readClockWidget();
    Q_EMIT changed();
}

void Clock::reload()
{
    auto msg = QDBusMessage::createMethodCall(kService, kPath, u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s);
    msg << kService;
    const QDBusReply<QVariantMap> reply = QDBusConnection::systemBus().call(msg, QDBus::Block, 3000);
    if (reply.isValid()) {
        const QVariantMap p = reply.value();
        m_timeZone = p.value(u"Timezone"_s).toString();
        m_ntp = p.value(u"NTP"_s).toBool();
        m_canNtp = p.value(u"CanNTP"_s).toBool();
        m_synced = p.value(u"NTPSynchronized"_s).toBool();
    }
    Q_EMIT changed();
    Q_EMIT tick();
}

static QDateTime now(const QString &zone)
{
    const QTimeZone tz(zone.toUtf8());
    return tz.isValid() ? QDateTime::currentDateTime().toTimeZone(tz) : QDateTime::currentDateTime();
}

QString Clock::time() const
{
    return now(m_timeZone).toString(m_use24h ? u"HH:mm"_s : u"h:mm AP"_s);
}

QString Clock::date() const
{
    return QLocale().toString(now(m_timeZone).date(), u"dddd d MMMM yyyy"_s);
}

QString Clock::isoDate() const { return now(m_timeZone).toString(u"yyyy-MM-dd"_s); }
QString Clock::isoTime() const { return now(m_timeZone).toString(u"HH:mm"_s); }

QString Clock::timeZoneName() const
{
    const QTimeZone tz(m_timeZone.toUtf8());
    if (!tz.isValid() || m_timeZone == u"UTC" || m_timeZone == u"Etc/UTC")
        return m_timeZone.isEmpty() ? QString() : u"UTC"_s;
    const QString country = QLocale::territoryToString(tz.territory());
    return tz.territory() == QLocale::AnyTerritory ? cityOf(m_timeZone) : cityOf(m_timeZone) + u", "_s + country;
}

QString Clock::timeZoneOffset() const
{
    if (timeZoneName() == u"UTC")
        return tr("Coordinated Universal Time");
    return offsetText(QTimeZone(m_timeZone.toUtf8()));
}

QVariantList Clock::timeZones() const
{
    // zone.tab lists one zone per place people live in, with its country: "DE\t+5230+01322\tEurope/Berlin".
    QList<std::pair<QString, QString>> zones; // id, country code
    QFile f(u"/usr/share/zoneinfo/zone.tab"_s);
    if (f.open(QIODevice::ReadOnly)) {
        while (!f.atEnd()) {
            const QString line = QString::fromUtf8(f.readLine()).trimmed();
            if (line.isEmpty() || line.startsWith(u'#'))
                continue;
            const QStringList parts = line.split(u'\t');
            if (parts.size() >= 3)
                zones.append({parts[2], parts[0]});
        }
    } else {
        for (const QByteArray &id : QTimeZone::availableTimeZoneIds())
            if (id.contains('/') && !id.startsWith("Etc/"))
                zones.append({QString::fromUtf8(id), QString()});
    }

    QVariantList out;
    QList<std::pair<QString, QVariantMap>> sorted;
    for (const auto &[id, cc] : std::as_const(zones)) {
        const QTimeZone tz(id.toUtf8());
        if (!tz.isValid())
            continue;
        const QString country = cc.isEmpty() ? QString() : QLocale::territoryToString(QLocale::codeToTerritory(cc));
        const QString city = cityOf(id);
        const QString offset = offsetText(tz);
        sorted.append({city, QVariantMap{{u"key"_s, id},
                                         {u"title"_s, country.isEmpty() ? city : city + u", "_s + country},
                                         {u"subtitle"_s, offset},
                                         {u"search"_s, (city + u' ' + country + u' ' + id + u' ' + offset).toLower()}}});
    }
    std::sort(sorted.begin(), sorted.end(), [](const auto &a, const auto &b) {
        return QString::localeAwareCompare(a.first, b.first) < 0;
    });
    out.append(QVariantMap{{u"key"_s, u"UTC"_s}, {u"title"_s, u"UTC"_s}, {u"subtitle"_s, tr("Coordinated Universal Time")},
                           {u"search"_s, u"utc gmt coordinated universal time"_s}});
    for (const auto &z : std::as_const(sorted))
        out.append(z.second);
    return out;
}

void Clock::call(const QString &method, const QVariantList &args, const QString &failure)
{
    auto msg = QDBusMessage::createMethodCall(kService, kPath, kService, method);
    msg.setArguments(args);
    msg.setInteractiveAuthorizationAllowed(true);
    // Long enough for someone to read polkit's prompt and type a password.
    auto *w = new QDBusPendingCallWatcher(QDBusConnection::systemBus().asyncCall(msg, 5 * 60 * 1000), this);
    connect(w, &QDBusPendingCallWatcher::finished, this, [this, failure](QDBusPendingCallWatcher *w) {
        w->deleteLater();
        if (w->isError()) {
            const QString name = w->error().name();
            const bool refused = name.contains(u"PermissionDenied"_s) || name.contains(u"NotAuthorized"_s)
                || name.contains(u"InteractiveAuthorizationRequired"_s);
            Q_EMIT failed(refused ? tr("%1: it wasn't confirmed.").arg(failure) : failure + u": "_s + w->error().message());
        }
        reload();
    });
}

void Clock::setTimeZone(const QString &id)
{
    if (id.isEmpty() || id == m_timeZone)
        return;
    call(u"SetTimezone"_s, {id, true}, tr("Couldn't change the time zone"));
}

void Clock::setAutomatic(bool on)
{
    call(u"SetNTP"_s, {on, true}, on ? tr("Couldn't turn on network time") : tr("Couldn't turn off network time"));
}

bool Clock::setDateTime(const QString &date, const QString &time)
{
    const QDate d = QDate::fromString(date.trimmed(), u"yyyy-MM-dd"_s);
    QTime t = QTime::fromString(time.trimmed(), u"HH:mm"_s);
    if (!t.isValid())
        t = QTime::fromString(time.trimmed(), u"H:mm"_s);
    if (!d.isValid() || !t.isValid())
        return false;
    const QTimeZone tz(m_timeZone.toUtf8());
    const QDateTime when(d, t, tz.isValid() ? tz : QTimeZone::systemTimeZone());
    call(u"SetTime"_s, {qint64(when.toMSecsSinceEpoch()) * 1000, false, true}, tr("Couldn't set the time"));
    return true;
}

// ---- The top bar clock -------------------------------------------------------------------------

void Clock::readClockWidget()
{
    // Plasma keeps each widget's settings under its containment in this file.
    KSharedConfigPtr cfg = KSharedConfig::openConfig(u"plasma-org.kde.plasma.desktop-appletsrc"_s);
    cfg->reparseConfiguration();
    const KConfigGroup containments(cfg, u"Containments"_s);
    for (const QString &c : containments.groupList()) {
        const KConfigGroup applets = containments.group(c).group(u"Applets"_s);
        for (const QString &a : applets.groupList()) {
            const KConfigGroup applet = applets.group(a);
            if (!kClockPlugins.contains(applet.readEntry("plugin")))
                continue;
            const KConfigGroup look = applet.group(u"Configuration"_s).group(u"Appearance"_s);
            // 0 = 12-hour, 1 = as the region says, 2 = 24-hour.
            const int format = look.readEntry("use24hFormat", 1);
            m_use24h = format == 2 || (format == 1 && QLocale().timeFormat(QLocale::ShortFormat).contains(u'H'));
            m_showDate = look.readEntry("showDate", true);
            return;
        }
    }
}

void Clock::writeClockWidget(const QString &key, const QString &jsValue)
{
    // Through the shell, which holds the widget's config in memory and applies it at once.
    const QString script = uR"(panels().forEach(function (p) {
    ["%1", "%2"].forEach(function (id) {
        p.widgets(id).forEach(function (w) {
            w.currentConfigGroup = ["Appearance"];
            w.writeConfig("%3", %4);
            w.reloadConfig();
        });
    });
});)"_s.arg(kClockPlugins.at(0), kClockPlugins.at(1), key, jsValue);
    auto msg = QDBusMessage::createMethodCall(u"org.kde.plasmashell"_s, u"/PlasmaShell"_s, u"org.kde.PlasmaShell"_s,
                                              u"evaluateScript"_s);
    msg << script;
    QDBusConnection::sessionBus().asyncCall(msg);
}

void Clock::setUse24h(bool on)
{
    writeClockWidget(u"use24hFormat"_s, on ? u"2"_s : u"0"_s);
    m_use24h = on;
    Q_EMIT changed();
    Q_EMIT tick();
}

void Clock::setShowDate(bool on)
{
    writeClockWidget(u"showDate"_s, on ? u"true"_s : u"false"_s);
    m_showDate = on;
    Q_EMIT changed();
}
