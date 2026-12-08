#include "keyboard.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusReply>
#include <QDBusVariant>
#include <QFile>
#include <QXmlStreamReader>

#include <algorithm>
#include <cmath>

using namespace Qt::StringLiterals;

namespace
{
QString key(const QString &layout, const QString &variant)
{
    return variant.isEmpty() ? layout : layout + u'|' + variant;
}

KSharedConfigPtr inputConfig()
{
    KSharedConfigPtr c = KSharedConfig::openConfig(u"kcminputrc"_s);
    c->reparseConfiguration();
    return c;
}
} // namespace

Keyboard::Keyboard(QObject *parent)
    : QObject(parent)
{
}

void Keyboard::load()
{
    readNames();

    // Layouts: ours if set, else the system's (localectl), else US.
    m_list.clear();
    KSharedConfigPtr xkb = KSharedConfig::openConfig(u"kxkbrc"_s);
    xkb->reparseConfiguration();
    const KConfigGroup g(xkb, u"Layout"_s);
    QStringList layouts, variants;
    if (g.readEntry("Use", false)) {
        layouts = g.readEntry("LayoutList", QString()).split(u',', Qt::SkipEmptyParts);
        variants = g.readEntry("VariantList", QString()).split(u',');
    }
    if (layouts.isEmpty()) {
        auto msg = QDBusMessage::createMethodCall(u"org.freedesktop.locale1"_s, u"/org/freedesktop/locale1"_s,
                                                  u"org.freedesktop.DBus.Properties"_s, u"GetAll"_s);
        msg << u"org.freedesktop.locale1"_s;
        const QDBusReply<QVariantMap> reply = QDBusConnection::systemBus().call(msg, QDBus::Block, 2000);
        if (reply.isValid()) {
            layouts = reply.value().value(u"X11Layout"_s).toString().split(u',', Qt::SkipEmptyParts);
            variants = reply.value().value(u"X11Variant"_s).toString().split(u',');
        }
    }
    if (layouts.isEmpty())
        layouts = {u"us"_s};
    for (int i = 0; i < layouts.size(); ++i)
        m_list.append({layouts[i].trimmed(), variants.value(i).trimmed()});

    m_layouts.clear();
    for (const Layout &l : std::as_const(m_list))
        m_layouts.append(describe(l));

    // KWin's shortcut for the next layout: "Meta+Alt+K,Meta+Alt+K,Switch to Next…".
    KSharedConfigPtr shortcuts = KSharedConfig::openConfig(u"kglobalshortcutsrc"_s);
    const QString entry = KConfigGroup(shortcuts, u"KDE Keyboard Layout Switcher"_s)
                              .readEntry("Switch to Next Keyboard Layout", u"Meta+Alt+K"_s);
    m_switchShortcut = entry.section(u',', 0, 0).section(u'\t', 0, 0);
    if (m_switchShortcut == u"none")
        m_switchShortcut.clear();
    Q_EMIT layoutsChanged();

    const KConfigGroup kb(inputConfig(), u"Keyboard"_s);
    m_repeat = kb.readEntry("KeyRepeat", u"repeat"_s) != u"nothing";
    m_repeatDelay = kb.readEntry("RepeatDelay", 600);
    m_repeatRate = int(std::lround(kb.readEntry("RepeatRate", 25.0)));
    m_numLock = kb.readEntry("NumLock", 2);
    Q_EMIT typingChanged();
}

void Keyboard::readNames()
{
    if (!m_names.isEmpty())
        return;
    QFile f(u"/usr/share/X11/xkb/rules/evdev.xml"_s);
    if (!f.open(QIODevice::ReadOnly))
        return;
    // <layout><configItem><name>us</name><shortDescription>en</shortDescription>
    // <description>English (US)</description></configItem><variantList><variant><configItem>…
    QXmlStreamReader xml(&f);
    QString layout, current, shortName;
    bool inVariant = false, inLayout = false;
    QString name, description;
    while (!xml.atEnd()) {
        xml.readNext();
        if (xml.isStartElement()) {
            const auto tag = xml.name();
            if (tag == u"layout") {
                inLayout = true;
                layout.clear();
            } else if (tag == u"variant") {
                inVariant = true;
            } else if (tag == u"configItem") {
                name.clear();
                description.clear();
                shortName.clear();
            } else if (inLayout && tag == u"name") {
                name = xml.readElementText();
            } else if (inLayout && tag == u"description") {
                description = xml.readElementText();
            } else if (inLayout && tag == u"shortDescription") {
                shortName = xml.readElementText();
            }
        } else if (xml.isEndElement()) {
            const auto tag = xml.name();
            if (tag == u"configItem" && inLayout && !name.isEmpty()) {
                if (inVariant) {
                    m_names.insert(key(layout, name), description);
                } else {
                    layout = name;
                    m_names.insert(layout, description);
                    m_shortNames.insert(layout, (shortName.isEmpty() ? layout : shortName).toUpper());
                }
            } else if (tag == u"variant") {
                inVariant = false;
            } else if (tag == u"layout") {
                inLayout = false;
            }
        }
    }
}

QVariantMap Keyboard::describe(const Layout &l)
{
    const QString name = m_names.value(key(l.layout, l.variant), m_names.value(l.layout, l.layout));
    return {{u"layout"_s, l.layout},
            {u"variant"_s, l.variant},
            {u"name"_s, name},
            {u"short"_s, m_shortNames.value(l.layout, l.layout.toUpper())}};
}

QVariantList Keyboard::availableLayouts()
{
    readNames();
    if (!m_available.isEmpty())
        return m_available;
    QList<std::pair<QString, QString>> all; // name, key
    for (auto it = m_names.cbegin(); it != m_names.cend(); ++it)
        all.append({it.value(), it.key()});
    std::sort(all.begin(), all.end(), [](const auto &a, const auto &b) {
        return QString::localeAwareCompare(a.first, b.first) < 0;
    });
    for (const auto &[name, k] : std::as_const(all)) {
        // Skip the placeholder "custom" layout, and keep other companies' product names out of
        // the list (their layouts stay on KDE's page).
        if (k == u"custom" || name.contains(u"Macintosh"_s) || name.contains(u"Apple"_s))
            continue;
        m_available.append(QVariantMap{{u"key"_s, k},
                                       {u"title"_s, name},
                                       {u"search"_s, (name + u' ' + k).toLower()}});
    }
    return m_available;
}

void Keyboard::addLayout(const QString &k)
{
    const Layout l{k.section(u'|', 0, 0), k.section(u'|', 1)};
    for (const Layout &have : std::as_const(m_list))
        if (have.layout == l.layout && have.variant == l.variant)
            return;
    m_list.append(l);
    m_layouts.append(describe(l));
    writeLayouts();
}

void Keyboard::removeLayout(int index)
{
    if (index < 0 || index >= m_list.size() || m_list.size() == 1)
        return;
    m_list.removeAt(index);
    m_layouts.removeAt(index);
    writeLayouts();
}

void Keyboard::moveLayout(int from, int to)
{
    if (from < 0 || from >= m_list.size() || to < 0 || to >= m_list.size() || from == to)
        return;
    m_list.move(from, to);
    m_layouts.move(from, to);
    writeLayouts();
}

void Keyboard::writeLayouts()
{
    QStringList layouts, variants;
    for (const Layout &l : std::as_const(m_list)) {
        layouts.append(l.layout);
        variants.append(l.variant);
    }
    KSharedConfigPtr xkb = KSharedConfig::openConfig(u"kxkbrc"_s);
    KConfigGroup g(xkb, u"Layout"_s);
    // KWin watches kxkbrc for these change notices and applies the layouts at once.
    g.writeEntry("Use", true, KConfigBase::Notify);
    g.writeEntry("LayoutList", layouts.join(u','), KConfigBase::Notify);
    g.writeEntry("VariantList", variants.join(u','), KConfigBase::Notify);
    g.deleteEntry("DisplayNames", KConfigBase::Notify);
    xkb->sync();
    // Older Plasma versions reloaded on this signal instead.
    QDBusConnection::sessionBus().send(
        QDBusMessage::createSignal(u"/Layouts"_s, u"org.kde.keyboard"_s, u"reloadConfig"_s));
    Q_EMIT layoutsChanged();
}

// ---- Typing ------------------------------------------------------------------------------------

static void writeKeyboard(const char *key, const QVariant &value)
{
    // KWin watches kcminputrc and applies [Keyboard] changes at once.
    KSharedConfigPtr c = KSharedConfig::openConfig(u"kcminputrc"_s);
    KConfigGroup g(c, u"Keyboard"_s);
    g.writeEntry(key, value, KConfigBase::Notify);
    c->sync();
}

void Keyboard::setRepeat(bool on)
{
    writeKeyboard("KeyRepeat", on ? u"repeat"_s : u"nothing"_s);
    m_repeat = on;
    Q_EMIT typingChanged();
}

void Keyboard::setRepeatDelay(int ms)
{
    m_repeatDelay = std::clamp(ms, 100, 5000);
    writeKeyboard("RepeatDelay", m_repeatDelay);
    Q_EMIT typingChanged();
}

void Keyboard::setRepeatRate(int perSecond)
{
    m_repeatRate = std::clamp(perSecond, 1, 100);
    writeKeyboard("RepeatRate", double(m_repeatRate));
    Q_EMIT typingChanged();
}

void Keyboard::setNumLock(int mode)
{
    m_numLock = std::clamp(mode, 0, 2);
    writeKeyboard("NumLock", m_numLock);
    Q_EMIT typingChanged();
}
