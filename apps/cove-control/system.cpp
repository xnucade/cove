#include "system.h"

#include <KAuthorized>
#include <KConfigGroup>
#include <KIO/CommandLauncherJob>
#include <KPluginMetaData>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QFile>
#include <QRegularExpression>
#include <QSet>
#include <QStandardPaths>
#include <QStorageInfo>
#include <QSysInfo>
#include <QTimer>

#include <algorithm>

using namespace Qt::StringLiterals;

namespace
{
const QString kKWin = u"org.kde.KWin"_s;
const QString kDevicePath = u"/org/kde/KWin/InputDevice"_s;
const QString kDeviceIface = u"org.kde.KWin.InputDevice"_s;
const QString kProps = u"org.freedesktop.DBus.Properties"_s;

QString readFile(const QString &path)
{
    QFile f(path);
    return f.open(QIODevice::ReadOnly) ? QString::fromUtf8(f.readAll()) : QString();
}

QString osRelease(const QString &text, const QString &key)
{
    const QRegularExpression re(u"^"_s + key + u"=\"?([^\"\\n]*)\"?$"_s, QRegularExpression::MultilineOption);
    const auto m = re.match(text);
    return m.hasMatch() ? m.captured(1) : QString();
}

QString bytes(qint64 n)
{
    const double gb = double(n) / (1024.0 * 1024.0 * 1024.0);
    return gb >= 1000 ? u"%1 TB"_s.arg(gb / 1024.0, 0, 'f', 1) : u"%1 GB"_s.arg(qRound(gb));
}

// "zink Vulkan 1.4(NVIDIA GeForce RTX 5060 (NVK GB206) (MESA …))" or "AMD Radeon RX 6600
// (radeonsi, navi23, LLVM 17…)" → the card's name.
QString tidyRenderer(QString s)
{
    static const QRegularExpression wrapper(u"^zink Vulkan [0-9.]+\\((.*)\\)$"_s);
    if (const auto m = wrapper.match(s); m.hasMatch())
        s = m.captured(1);
    s.remove(QRegularExpression(u"/PCIe.*$"_s));
    // Drop the driver details in brackets at the end, but keep a name that is only brackets.
    static const QRegularExpression trailing(u"\\s*\\([^()]*(\\([^()]*\\)[^()]*)*\\)\\s*$"_s);
    for (;;) {
        const QString t = QString(s).remove(trailing).trimmed();
        if (t.isEmpty() || t == s)
            break;
        s = t;
    }
    return s.remove(u"(R)"_s).remove(u"(TM)"_s).trimmed();
}

QVariant dbusProperty(const QString &path, const QString &iface, const QString &name)
{
    auto msg = QDBusMessage::createMethodCall(kKWin, path, kProps, u"Get"_s);
    msg << iface << name;
    const QDBusReply<QDBusVariant> reply = QDBusConnection::sessionBus().call(msg, QDBus::Block, 2000);
    return reply.isValid() ? reply.value().variant() : QVariant();
}
} // namespace

System::System(QObject *parent)
    : QObject(parent)
{
    readAbout();
    readNightLight();
    scanPages();
    reloadDevices();

    // Mice and trackpads come and go.
    auto bus = QDBusConnection::sessionBus();
    bus.connect(kKWin, kDevicePath, u"org.kde.KWin.InputDeviceManager"_s, u"deviceAdded"_s, this, SLOT(reloadDevices()));
    bus.connect(kKWin, kDevicePath, u"org.kde.KWin.InputDeviceManager"_s, u"deviceRemoved"_s, this, SLOT(reloadDevices()));
}

// ---- About -------------------------------------------------------------------------------------

void System::readAbout()
{
    const QString os = readFile(u"/etc/os-release"_s);
    QString cpu;
    int threads = 0;
    const QStringList cpuLines = readFile(u"/proc/cpuinfo"_s).split(u'\n');
    for (const QString &line : cpuLines) {
        if (line.startsWith("model name"_L1)) {
            ++threads;
            if (cpu.isEmpty())
                cpu = line.section(u':', 1).trimmed();
        }
    }
    // "Intel(R) Core(TM) i7-8550U CPU @ 1.80GHz" → "Intel Core i7-8550U";
    // "AMD Ryzen 7 5800 8-Core Processor" → "AMD Ryzen 7 5800".
    cpu.remove(QRegularExpression(u"\\((R|TM|tm)\\)"_s));
    cpu.remove(QRegularExpression(u" CPU @.*$"_s));
    cpu.remove(QRegularExpression(u" \\d+-Core Processor$"_s));
    cpu = cpu.simplified();
    if (threads > 1)
        cpu += u" (%1 threads)"_s.arg(threads);

    qint64 memKb = 0;
    const QRegularExpression memRe(u"^MemTotal:\\s+(\\d+)"_s, QRegularExpression::MultilineOption);
    if (const auto m = memRe.match(readFile(u"/proc/meminfo"_s)); m.hasMatch())
        memKb = m.captured(1).toLongLong();

    const QStorageInfo root = QStorageInfo::root();

    // The maker and model from the firmware, skipping the placeholders boards ship with.
    const auto dmi = [](const char *name) {
        static const QRegularExpression junk(u"^(To Be Filled.*|System Product Name|System manufacturer|Default string|Not Applicable|None|O\\.E\\.M\\.)$"_s);
        const QString v = readFile(u"/sys/class/dmi/id/"_s + QLatin1String(name)).simplified();
        return junk.match(v).hasMatch() ? QString() : v;
    };
    const QString vendor = dmi("sys_vendor");
    QString product = dmi("product_name");
    if (vendor.compare(u"LENOVO"_s, Qt::CaseInsensitive) == 0 && !dmi("product_version").isEmpty())
        product = dmi("product_version");    // Lenovo keeps the marketing name here
    QString model = product.startsWith(vendor) ? product : (vendor + u' ' + product).simplified();
    if (model.isEmpty())
        model = dmi("board_name");

    m_about = {
        {u"name"_s, osRelease(os, u"NAME"_s).isEmpty() ? u"Cove"_s : osRelease(os, u"NAME"_s)},
        {u"version"_s, osRelease(os, u"VERSION"_s).isEmpty() ? osRelease(os, u"BUILD_ID"_s) : osRelease(os, u"VERSION"_s)},
        {u"computer"_s, QSysInfo::machineHostName()},
        {u"model"_s, model},
        {u"processor"_s, cpu},
        {u"memory"_s, memKb > 0 ? u"%1 GB"_s.arg(qRound(double(memKb) / (1024.0 * 1024.0))) : QString()},
        {u"storage"_s, root.isValid() ? u"%1 free of %2"_s.arg(bytes(root.bytesAvailable()), bytes(root.bytesTotal())) : QString()},
        {u"kernel"_s, QSysInfo::kernelVersion()},
    };
}

QString System::graphics()
{
    // Asked once, when the About page first shows: KWin knows which GPU draws the desktop.
    if (!m_graphicsRead) {
        m_graphicsRead = true;
        QTimer::singleShot(0, this, [this] {
            const auto msg = QDBusMessage::createMethodCall(kKWin, u"/KWin"_s, u"org.kde.KWin"_s, u"supportInformation"_s);
            const QDBusReply<QString> reply = QDBusConnection::sessionBus().call(msg, QDBus::Block, 3000);
            if (reply.isValid()) {
                const QRegularExpression re(u"OpenGL renderer string:\\s*(.+)"_s);
                if (const auto m = re.match(reply.value()); m.hasMatch())
                    m_graphics = tidyRenderer(m.captured(1).trimmed());
            }
            Q_EMIT graphicsChanged();
        });
    }
    return m_graphics;
}

// ---- Launching ---------------------------------------------------------------------------------

bool System::hasProgram(const QString &program) const
{
    return !QStandardPaths::findExecutable(program).isEmpty();
}

bool System::launch(const QString &program, const QStringList &args) const
{
    if (!hasProgram(program))
        return false;
    auto *job = new KIO::CommandLauncherJob(program, args);
    job->start();
    return true;
}

void System::openPage(const QString &id) const
{
    auto *job = new KIO::CommandLauncherJob(u"kcmshell6"_s, {id});
    job->setDesktopName(u"kcmshell6"_s);
    job->start();
}

// ---- KDE's detailed pages ----------------------------------------------------------------------

void System::scanPages()
{
    // What System Settings itself lists, minus pages Cove hides (kiosk restrictions).
    QList<KPluginMetaData> plugins = KPluginMetaData::findPlugins(u"plasma/kcms/systemsettings"_s);
    plugins += KPluginMetaData::findPlugins(u"plasma/kcms/systemsettings_qwidgets"_s);
    QSet<QString> seen;
    QList<QVariantMap> pages;
    for (const KPluginMetaData &md : std::as_const(plugins)) {
        const QString id = md.pluginId();
        if (seen.contains(id) || md.name().isEmpty())
            continue;
        if (md.value(u"X-KDE-System-Settings-Parent-Category"_s).isEmpty())
            continue;
        if (!KAuthorized::authorizeControlModule(id))
            continue;
        seen.insert(id);
        pages.append({
            {u"id"_s, id},
            {u"name"_s, md.name()},
            {u"description"_s, md.description()},
            {u"icon"_s, md.iconName()},
            {u"keywords"_s, md.value(u"X-KDE-Keywords"_s)},
        });
    }
    std::sort(pages.begin(), pages.end(), [](const QVariantMap &a, const QVariantMap &b) {
        return a.value(u"name"_s).toString().localeAwareCompare(b.value(u"name"_s).toString()) < 0;
    });
    for (const QVariantMap &p : std::as_const(pages))
        m_pages.append(p);
}

// ---- Mice and trackpads ------------------------------------------------------------------------

void System::reloadDevices()
{
    m_pointers.clear();
    const QStringList names = dbusProperty(kDevicePath, u"org.kde.KWin.InputDeviceManager"_s, u"devicesSysNames"_s).toStringList();
    for (const QString &sys : names) {
        auto msg = QDBusMessage::createMethodCall(kKWin, kDevicePath + u'/' + sys, kProps, u"GetAll"_s);
        msg << kDeviceIface;
        const QDBusReply<QVariantMap> reply = QDBusConnection::sessionBus().call(msg, QDBus::Block, 2000);
        if (!reply.isValid())
            continue;
        QVariantMap d = reply.value();
        if (!d.value(u"pointer"_s).toBool() || d.value(u"tabletTool"_s).toBool() || d.value(u"touch"_s).toBool())
            continue;
        // Keyboards with a built-in pointer stick and virtual devices (like test tools) stay listed;
        // the page groups devices by kind.
        d.insert(u"sysName"_s, sys);
        m_pointers.append(d);
    }
    Q_EMIT devicesChanged();
}

void System::setDeviceProperty(const QString &sysName, const QString &property, const QVariant &value)
{
    // KWin applies the change at once and saves it in kcminputrc for that device.
    auto msg = QDBusMessage::createMethodCall(kKWin, kDevicePath + u'/' + sysName, kProps, u"Set"_s);
    msg << kDeviceIface << property << QVariant::fromValue(QDBusVariant(value));
    QDBusConnection::sessionBus().call(msg, QDBus::Block, 2000);
    for (QVariant &v : m_pointers) {
        QVariantMap d = v.toMap();
        if (d.value(u"sysName"_s).toString() == sysName) {
            d.insert(property, value);
            v = d;
        }
    }
    Q_EMIT devicesChanged();
}

// ---- Night Light -------------------------------------------------------------------------------

void System::readNightLight()
{
    KSharedConfigPtr kwin = KSharedConfig::openConfig(u"kwinrc"_s);
    kwin->reparseConfiguration();
    const KConfigGroup g(kwin, u"NightColor"_s);
    m_nightLight = g.readEntry("Active", false);
    m_nightTemperature = g.readEntry("NightTemperature", 4500);
}

static void writeNightColor(const QString &key, const QVariant &value)
{
    KSharedConfigPtr kwin = KSharedConfig::openConfig(u"kwinrc"_s);
    KConfigGroup g(kwin, u"NightColor"_s);
    g.writeEntry(key, value, KConfigBase::Notify);
    kwin->sync();
    QDBusConnection::sessionBus().send(QDBusMessage::createMethodCall(kKWin, u"/KWin"_s, u"org.kde.KWin"_s, u"reconfigure"_s));
}

void System::setNightLight(bool on)
{
    writeNightColor(u"Active"_s, on);
    m_nightLight = on;
    Q_EMIT nightLightChanged();
}

void System::setNightTemperature(int kelvin)
{
    kelvin = std::clamp(kelvin, 2500, 5500);
    writeNightColor(u"NightTemperature"_s, kelvin);
    m_nightTemperature = kelvin;
    Q_EMIT nightLightChanged();
}
