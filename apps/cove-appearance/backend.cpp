#include "backend.h"

#include <KConfigGroup>
#include <KSharedConfig>

#include <QColor>
#include <QFile>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDir>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QProcess>
#include <QSet>
#include <QStandardPaths>
#include <QUrl>

#include <algorithm>
#include <utility>

using namespace Qt::StringLiterals;

namespace
{
constexpr auto kLightPackage = "org.cove.desktop";
constexpr auto kDarkPackage = "org.cove.desktop.dark";

QString localPath(const QString &urlOrPath)
{
    QString p = urlOrPath.startsWith("file:"_L1) ? QUrl(urlOrPath).toLocalFile() : urlOrPath;
    while (p.size() > 1 && p.endsWith(u'/'))
        p.chop(1);
    return p;
}

void writeEntry(const QString &file, const QString &group, const QString &key, const QVariant &value)
{
    KSharedConfigPtr cfg = KSharedConfig::openConfig(file);
    KConfigGroup g(cfg, group);
    g.writeEntry(key, value, KConfigBase::Notify);
    cfg->sync();
}
} // namespace

Backend::Backend(QObject *parent)
    : QObject(parent)
{
    scanWallpapers();
    reload();
}

void Backend::reload()
{
    KSharedConfigPtr globals = KSharedConfig::openConfig(u"kdeglobals"_s);
    globals->reparseConfiguration();
    const KConfigGroup kde(globals, u"KDE"_s);
    if (kde.readEntry("AutomaticLookAndFeel", false)) {
        m_colorMode = u"auto"_s;
    } else {
        m_colorMode = kde.readEntry("LookAndFeelPackage", QString()).endsWith(".dark"_L1) ? u"dark"_s : u"light"_s;
    }
    m_animationSpeed = kde.readEntry("AnimationDurationFactor", 1.0);

    const KConfigGroup general(globals, u"General"_s);
    const QStringList rgb = general.readEntry("AccentColor", QString()).split(u',');
    m_accent = rgb.size() >= 3 ? QColor(rgb[0].toInt(), rgb[1].toInt(), rgb[2].toInt()).name() : QString();
    m_accentFromWallpaper = general.readEntry("accentColorFromWallpaper", false);

    KSharedConfigPtr kwin = KSharedConfig::openConfig(u"kwinrc"_s);
    kwin->reparseConfiguration();
    m_cornerRadius = KConfigGroup(kwin, u"Round-Corners"_s).readEntry("Size", 16); // radius.window
    const KConfigGroup blur(kwin, u"Effect-better-blur-dx"_s);
    m_glassStrength = blur.readEntry("BlurStrength", 11);
    m_liquidEdges = blur.readEntry("RefractionStrength", 0) > 0;
    m_buttonsOnLeft = KConfigGroup(kwin, u"org.kde.kdecoration2"_s).readEntry("ButtonsOnLeft", QString()).contains(u'X');

    readDock();
    readWallpaper();
    Q_EMIT stateChanged();
}

// ---- Plasma shell ---------------------------------------------------------------------------

QString Backend::runShellScript(const QString &script) const
{
    QDBusMessage msg = QDBusMessage::createMethodCall(u"org.kde.plasmashell"_s, u"/PlasmaShell"_s,
                                                      u"org.kde.PlasmaShell"_s, u"evaluateScript"_s);
    msg << script;
    const QDBusMessage reply = QDBusConnection::sessionBus().call(msg, QDBus::Block, 5000);
    if (reply.type() != QDBusMessage::ReplyMessage || reply.arguments().isEmpty())
        return {};
    return reply.arguments().constFirst().toString();
}

void Backend::readWallpaper()
{
    const QString script = uR"(var out = { wallpaper: "" };
var ds = desktops();
if (ds.length > 0) {
    ds[0].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    out.wallpaper = String(ds[0].readConfig("Image", ""));
}
print(JSON.stringify(out));)"_s;

    const QStringList lines = runShellScript(script).split(u'\n', Qt::SkipEmptyParts);
    QJsonObject out;
    for (auto it = lines.crbegin(); it != lines.crend(); ++it) {
        if (it->trimmed().startsWith(u'{')) {
            out = QJsonDocument::fromJson(it->trimmed().toUtf8()).object();
            break;
        }
    }

    const QString wp = localPath(out.value("wallpaper"_L1).toString());
    m_wallpaper = wp;
    for (const QVariant &v : std::as_const(m_wallpapers)) {
        const QString pkg = v.toMap().value(u"path"_s).toString();
        if (!wp.isEmpty() && (wp == pkg || wp.startsWith(pkg + u'/'))) {
            m_wallpaper = pkg;
            break;
        }
    }
}

// ---- Dock -------------------------------------------------------------------------------------
// Cove's dock (cove-dock) keeps its settings in covedockrc and follows changes as they're written.

void Backend::readDock()
{
    m_dockFound = !QStandardPaths::findExecutable(u"cove-dock"_s).isEmpty();
    KSharedConfigPtr cfg = KSharedConfig::openConfig(u"covedockrc"_s);
    cfg->reparseConfiguration();
    const KConfigGroup g(cfg, u"General"_s);
    m_dockSize = std::max(0, g.readEntry("Size", 0));
    const QString position = g.readEntry("Position", u"bottom"_s);
    m_dockPosition = position == "left"_L1 || position == "right"_L1 ? position : u"bottom"_s;
    m_dockAutoHide = g.readEntry("Hiding", u"dodge"_s) == "autohide"_L1;
    m_dockMagnify = g.readEntry("Magnify", true);
}

void Backend::writeDock(const QString &key, const QVariant &value)
{
    KSharedConfigPtr cfg = KSharedConfig::openConfig(u"covedockrc"_s);
    KConfigGroup g(cfg, u"General"_s);
    if (value.isValid())
        g.writeEntry(key, value, KConfigBase::Notify);
    else
        g.deleteEntry(key, KConfigBase::Notify);
    cfg->sync();
}

void Backend::setDockSize(int px)
{
    px = px <= 0 ? 0 : std::clamp(px, 36, 128);
    writeDock(u"Size"_s, px > 0 ? QVariant(px) : QVariant());
    m_dockSize = px;
    Q_EMIT stateChanged();
}

void Backend::setDockPosition(const QString &edge)
{
    if (edge != "left"_L1 && edge != "bottom"_L1 && edge != "right"_L1)
        return;
    writeDock(u"Position"_s, edge == "bottom"_L1 ? QVariant() : QVariant(edge));
    m_dockPosition = edge;
    Q_EMIT stateChanged();
}

void Backend::setDockAutoHide(bool on)
{
    writeDock(u"Hiding"_s, on ? QVariant(u"autohide"_s) : QVariant());
    m_dockAutoHide = on;
    Q_EMIT stateChanged();
}

void Backend::setDockMagnify(bool on)
{
    writeDock(u"Magnify"_s, on ? QVariant() : QVariant(false));
    m_dockMagnify = on;
    Q_EMIT stateChanged();
}

// ---- Wallpaper --------------------------------------------------------------------------------

void Backend::scanWallpapers()
{
    m_wallpapers.clear();
    QSet<QString> seen;
    const QStringList roots = QStandardPaths::locateAll(QStandardPaths::GenericDataLocation, u"wallpapers"_s,
                                                        QStandardPaths::LocateDirectory);
    for (const QString &root : roots) {
        const QFileInfoList dirs = QDir(root).entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot, QDir::Name);
        for (const QFileInfo &dir : dirs) {
            if (seen.contains(dir.fileName()))
                continue;  // the user's own copy (listed first) wins
            QFile meta(dir.filePath() + u"/metadata.json"_s);
            if (!meta.open(QIODevice::ReadOnly))
                continue;
            const QJsonObject plugin = QJsonDocument::fromJson(meta.readAll()).object().value("KPlugin"_L1).toObject();

            QString preview;
            for (const QString &shot : {u"/contents/screenshot.jpg"_s, u"/contents/screenshot.png"_s}) {
                if (QFileInfo::exists(dir.filePath() + shot)) {
                    preview = dir.filePath() + shot;
                    break;
                }
            }
            if (preview.isEmpty()) {  // smallest picture in the package
                const QFileInfoList images = QDir(dir.filePath() + u"/contents/images"_s)
                                                 .entryInfoList({u"*.jpg"_s, u"*.jpeg"_s, u"*.png"_s, u"*.webp"_s},
                                                                QDir::Files, QDir::Size | QDir::Reversed);
                if (images.isEmpty())
                    continue;
                preview = images.constFirst().filePath();
            }

            seen.insert(dir.fileName());
            m_wallpapers.append(QVariantMap{
                {u"path"_s, dir.filePath()},
                {u"name"_s, plugin.value("Name"_L1).toString(dir.fileName())},
                {u"author"_s, plugin.value("Authors"_L1).toArray().isEmpty()
                                  ? QString()
                                  : plugin.value("Authors"_L1).toArray().first().toObject().value("Name"_L1).toString()},
                {u"preview"_s, QUrl::fromLocalFile(preview).toString()},
            });
        }
    }
}

void Backend::setWallpaper(const QString &packagePath)
{
    const QFileInfo info(packagePath);
    if (!info.isDir() || !QFileInfo::exists(packagePath + u"/metadata.json"_s))
        return;
    const QString url = QUrl::fromLocalFile(info.absoluteFilePath()).toString() + u'/';
    QString quoted = url;
    quoted.replace(u'\\', u"\\\\"_s).replace(u'"', u"\\\""_s);
    runShellScript(uR"(var ds = desktops();
for (var i = 0; i < ds.length; ++i) {
    ds[i].wallpaperPlugin = "org.kde.image";
    ds[i].currentConfigGroup = ["Wallpaper", "org.kde.image", "General"];
    ds[i].writeConfig("Image", "%1");
})"_s.arg(quoted));

    // Lock screen follows the desktop.
    writeEntry(u"kscreenlockerrc"_s, u"Greeter"_s, u"WallpaperPlugin"_s, u"org.kde.image"_s);
    KSharedConfigPtr lock = KSharedConfig::openConfig(u"kscreenlockerrc"_s);
    KConfigGroup img = KConfigGroup(lock, u"Greeter"_s).group(u"Wallpaper"_s).group(u"org.kde.image"_s).group(u"General"_s);
    img.writeEntry("Image", url);
    img.writeEntry("PreviewImage", url);
    lock->sync();

    m_wallpaper = info.absoluteFilePath();
    Q_EMIT stateChanged();
}

// ---- Colours ----------------------------------------------------------------------------------

void Backend::runTool(const QString &program, const QStringList &args)
{
    const QString exe = QStandardPaths::findExecutable(program);
    if (exe.isEmpty()) {
        Q_EMIT message(tr("%1 is not installed").arg(program));
        return;
    }
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, p, &QObject::deleteLater);
    p->start(exe, args);
}

void Backend::setColorMode(const QString &mode)
{
    if (mode == "auto"_L1) {
        writeEntry(u"kdeglobals"_s, u"KDE"_s, u"AutomaticLookAndFeel"_s, true);
        m_colorMode = mode;
        Q_EMIT stateChanged();
        return;
    }
    if (mode != "light"_L1 && mode != "dark"_L1)
        return;
    writeEntry(u"kdeglobals"_s, u"KDE"_s, u"AutomaticLookAndFeel"_s, false);

    // Applying a global theme re-applies its colour scheme, which would drop a custom accent;
    // put the accent back once it has finished.
    const QString accent = m_accentFromWallpaper ? QString() : m_accent;
    const QString exe = QStandardPaths::findExecutable(u"plasma-apply-lookandfeel"_s);
    if (exe.isEmpty()) {
        Q_EMIT message(tr("plasma-apply-lookandfeel is not installed"));
        return;
    }
    auto *p = new QProcess(this);
    connect(p, &QProcess::finished, this, [this, p, accent] {
        p->deleteLater();
        if (!accent.isEmpty())
            runTool(u"plasma-apply-colorscheme"_s, {u"--accent-color"_s, accent});
        reload();
    });
    p->start(exe, {u"--apply"_s, QString::fromLatin1(mode == "dark"_L1 ? kDarkPackage : kLightPackage)});
    m_colorMode = mode;
    Q_EMIT stateChanged();
}

void Backend::setAccent(const QString &hexColor)
{
    const QColor c(hexColor);
    if (!c.isValid())
        return;
    writeEntry(u"kdeglobals"_s, u"General"_s, u"accentColorFromWallpaper"_s, false);
    runTool(u"plasma-apply-colorscheme"_s, {u"--accent-color"_s, c.name()});
    m_accent = c.name();
    m_accentFromWallpaper = false;
    Q_EMIT stateChanged();
}

void Backend::setAccentFromWallpaper(bool on)
{
    writeEntry(u"kdeglobals"_s, u"General"_s, u"accentColorFromWallpaper"_s, on);
    m_accentFromWallpaper = on;
    Q_EMIT stateChanged();
}

// ---- KWin ---------------------------------------------------------------------------------------

void Backend::reconfigureEffect(const QString &effectId) const
{
    QDBusMessage msg = QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/Effects"_s, u"org.kde.kwin.Effects"_s,
                                                      u"reconfigureEffect"_s);
    msg << effectId;
    QDBusConnection::sessionBus().send(msg);
}

void Backend::reconfigureKWin() const
{
    QDBusConnection::sessionBus().send(
        QDBusMessage::createMethodCall(u"org.kde.KWin"_s, u"/KWin"_s, u"org.kde.KWin"_s, u"reconfigure"_s));
}

void Backend::setCornerRadius(int px)
{
    px = std::clamp(px, 0, 32);
    KSharedConfigPtr kwin = KSharedConfig::openConfig(u"kwinrc"_s);
    KConfigGroup g(kwin, u"Round-Corners"_s);
    g.writeEntry("Size", px);
    g.writeEntry("InactiveCornerRadius", px);
    kwin->sync();
    reconfigureEffect(u"kwin4_effect_shapecorners"_s);
    m_cornerRadius = px;
    Q_EMIT stateChanged();
}

void Backend::setGlassStrength(int strength)
{
    strength = std::clamp(strength, 1, 15);
    writeEntry(u"kwinrc"_s, u"Effect-better-blur-dx"_s, u"BlurStrength"_s, strength);
    reconfigureEffect(u"better_blur_dx"_s);
    m_glassStrength = strength;
    Q_EMIT stateChanged();
}

void Backend::setLiquidEdges(bool on, int strength)
{
    writeEntry(u"kwinrc"_s, u"Effect-better-blur-dx"_s, u"RefractionStrength"_s, on ? std::clamp(strength, 1, 30) : 0);
    reconfigureEffect(u"better_blur_dx"_s);
    m_liquidEdges = on;
    Q_EMIT stateChanged();
}

void Backend::setAnimationSpeed(double factor)
{
    factor = std::clamp(factor, 0.0, 4.0);
    writeEntry(u"kdeglobals"_s, u"KDE"_s, u"AnimationDurationFactor"_s, factor);
    reconfigureKWin();
    m_animationSpeed = factor;
    Q_EMIT stateChanged();
}

void Backend::setButtonsOnLeft(bool left)
{
    KSharedConfigPtr kwin = KSharedConfig::openConfig(u"kwinrc"_s);
    KConfigGroup g(kwin, u"org.kde.kdecoration2"_s);
    // Same order on either side: the three buttons are segments of one capsule (minimise at its
    // left end, close at its right end), so they must stay together and in this order.
    g.writeEntry("ButtonsOnLeft", left ? u"IAX"_s : QString());
    g.writeEntry("ButtonsOnRight", left ? QString() : u"IAX"_s);
    kwin->sync();
    reconfigureKWin();
    m_buttonsOnLeft = left;
    Q_EMIT stateChanged();
}
