#include "shortcuts.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QHash>
#include <QList>

using namespace Qt::StringLiterals;

namespace
{
struct Entry {
    // A kglobalshortcutsrc group ("kwin", or "services/org.kde.konsole.desktop") and key, or
    // empty for one that isn't a global shortcut (the Meta key on its own).
    QString group;
    QString key;
    QString fallback;
    const char *label;
};

struct Group {
    const char *title;
    QList<Entry> entries;
};

const QList<Group> &curated()
{
    static const QList<Group> list = {
        {QT_TR_NOOP("Getting around"), {
            {{}, {}, u"Meta"_s, QT_TR_NOOP("Open the launcher")},
            {u"services/org.kde.krunner.desktop"_s, u"_launch"_s, u"Meta+Space"_s, QT_TR_NOOP("Search apps, files and settings")},
            {u"kwin"_s, u"Overview"_s, u"Meta+W"_s, QT_TR_NOOP("See all windows and desktops")},
            {u"kwin"_s, u"Walk Through Windows"_s, u"Alt+Tab"_s, QT_TR_NOOP("Switch between windows")},
            {u"kwin"_s, u"Show Desktop"_s, u"Meta+D"_s, QT_TR_NOOP("Show the desktop")},
            {u"plasmashell"_s, u"show-on-mouse-pos"_s, u"Meta+V"_s, QT_TR_NOOP("Clipboard history")},
            {u"services/org.kde.plasma.emojier.desktop"_s, u"_launch"_s, u"Meta+."_s, QT_TR_NOOP("Emoji")},
        }},
        {QT_TR_NOOP("Windows"), {
            {u"kwin"_s, u"Cove Snap Layouts"_s, u"Meta+Z"_s, QT_TR_NOOP("Snap layouts")},
            {u"kwin"_s, u"Window Quick Tile Left"_s, u"Meta+Left"_s, QT_TR_NOOP("Fill the left half")},
            {u"kwin"_s, u"Window Quick Tile Right"_s, u"Meta+Right"_s, QT_TR_NOOP("Fill the right half")},
            {u"kwin"_s, u"Window Maximize"_s, u"Meta+PgUp"_s, QT_TR_NOOP("Maximise")},
            {u"kwin"_s, u"Window Minimize"_s, u"Meta+PgDown"_s, QT_TR_NOOP("Minimise")},
            {u"kwin"_s, u"Window Close"_s, u"Alt+F4"_s, QT_TR_NOOP("Close")},
            {u"kwin"_s, u"Window to Next Screen"_s, u"Meta+Shift+Right"_s, QT_TR_NOOP("Move to the next screen")},
        }},
        {QT_TR_NOOP("Desktops"), {
            {u"kwin"_s, u"Switch One Desktop to the Left"_s, u"Meta+Ctrl+Left"_s, QT_TR_NOOP("Previous desktop")},
            {u"kwin"_s, u"Switch One Desktop to the Right"_s, u"Meta+Ctrl+Right"_s, QT_TR_NOOP("Next desktop")},
            {u"kwin"_s, u"Grid View"_s, u"Meta+G"_s, QT_TR_NOOP("All desktops in a grid")},
        }},
        {QT_TR_NOOP("Apps"), {
            {u"services/org.kde.dolphin.desktop"_s, u"_launch"_s, u"Meta+E"_s, QT_TR_NOOP("Files")},
            {u"services/org.kde.konsole.desktop"_s, u"_launch"_s, u"Ctrl+Alt+T"_s, QT_TR_NOOP("Terminal")},
            {u"services/org.kde.spectacle.desktop"_s, u"RectangularRegionScreenShot"_s, u"Meta+Shift+Print"_s, QT_TR_NOOP("Screenshot of an area")},
            {u"services/org.kde.spectacle.desktop"_s, u"_launch"_s, u"Print"_s, QT_TR_NOOP("Screenshot")},
            {u"services/org.kde.spectacle.desktop"_s, u"RecordRegion"_s, u"Meta+Shift+R"_s, QT_TR_NOOP("Record an area of the screen")},
        }},
        {QT_TR_NOOP("Session"), {
            {u"ksmserver"_s, u"Lock Session"_s, u"Meta+L"_s, QT_TR_NOOP("Lock the screen")},
            {u"ksmserver"_s, u"Log Out"_s, u"Ctrl+Alt+Del"_s, QT_TR_NOOP("Log out, restart or shut down")},
            {u"services/org.cove.shortcuts.desktop"_s, u"_launch"_s, u"Meta+/"_s, QT_TR_NOOP("These shortcuts")},
        }},
    };
    return list;
}

// "Meta+Space\tAlt+Space" (services) or "Meta+D,Meta+D,Show Desktop" (components): the first key.
QString activeKey(const Entry &e)
{
    if (e.group.isEmpty())
        return e.fallback;
    static const KSharedConfigPtr config = KSharedConfig::openConfig(u"kglobalshortcutsrc"_s);
    KConfigGroup group(config, e.group.section(u'/', 0, 0));
    if (e.group.contains(u'/'))
        group = group.group(e.group.section(u'/', 1));
    if (!group.hasKey(e.key))
        return e.fallback;
    QString value = group.readEntry(e.key, QString());
    if (!e.group.startsWith("services/"_L1)) {
        // A key may itself be a comma ("Meta+,"): cut at the first comma that isn't one.
        for (qsizetype i = 1; i < value.size(); ++i) {
            if (value[i] == u',' && value[i - 1] != u'+') {
                value.truncate(i);
                break;
            }
        }
    }
    value = value.section(u'\t', 0, 0).trimmed();
    return value == "none"_L1 ? QString() : value;
}

QStringList caps(const QString &key)
{
    static const QHash<QString, QString> names = {
        {u"Left"_s, u"←"_s}, {u"Right"_s, u"→"_s}, {u"Up"_s, u"↑"_s}, {u"Down"_s, u"↓"_s},
        {u"PgUp"_s, QObject::tr("Page Up")}, {u"PgDown"_s, QObject::tr("Page Down")},
        {u"Print"_s, QObject::tr("Print Screen")}, {u"Del"_s, QObject::tr("Delete")},
        {u"Space"_s, QObject::tr("Space")}, {u"Esc"_s, u"Esc"_s},
    };
    QStringList out;
    // "Meta++" is Meta and the plus key.
    QStringList parts = key.split(u'+');
    for (qsizetype i = 0; i < parts.size(); ++i) {
        QString part = parts[i];
        if (part.isEmpty() && i + 1 < parts.size() && parts[i + 1].isEmpty()) {
            part = u"+"_s;
            ++i;
        }
        if (!part.isEmpty())
            out.append(names.value(part, part));
    }
    return out;
}
}

QVariantList Shortcuts::groups() const
{
    QVariantList result;
    for (const Group &g : curated()) {
        QVariantList items;
        for (const Entry &e : g.entries) {
            const QString key = activeKey(e);
            if (!key.isEmpty())
                items.append(QVariantMap{{u"label"_s, tr(e.label)}, {u"keys"_s, caps(key)}});
        }
        if (!items.isEmpty())
            result.append(QVariantMap{{u"title"_s, tr(g.title)}, {u"items"_s, items}});
    }
    return result;
}
