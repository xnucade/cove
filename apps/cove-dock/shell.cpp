#include "shell.h"

#include <QDir>
#include <QGuiApplication>
#include <QRegion>
#include <QStandardPaths>
#include <QWindow>

#include <KConfigGroup>
#include <KIO/CopyJob>
#include <KIO/EmptyTrashJob>
#include <KIO/FileUndoManager>
#include <KIO/OpenUrlJob>
#include <KIO/WidgetsAskUserActionHandler>
#include <KWindowEffects>

using namespace Qt::StringLiterals;

namespace
{
// The apps a new dock starts with, in order; ones that aren't installed are left out
// (cove-installer only exists in the live session).
const QStringList defaultApps = {
    u"cove-installer.desktop"_s,
    u"org.kde.dolphin.desktop"_s,
    u"firefox.desktop"_s,
    u"org.kde.discover.desktop"_s,
    u"org.kde.konsole.desktop"_s,
    u"org.kde.elisa.desktop"_s,
    u"org.cove.appearance.desktop"_s,
    u"org.cove.settings.desktop"_s,
};

QRegion roundedRect(const QRect &r, int radius)
{
    radius = std::min({radius, r.width() / 2, r.height() / 2});
    if (radius <= 0)
        return QRegion(r);
    QRegion region(r.adjusted(radius, 0, -radius, 0));
    region += QRegion(r.adjusted(0, radius, 0, -radius));
    const QRect corner(0, 0, 2 * radius, 2 * radius);
    region += QRegion(corner.translated(r.topLeft()), QRegion::Ellipse);
    region += QRegion(corner.translated(r.right() + 1 - 2 * radius, r.top()), QRegion::Ellipse);
    region += QRegion(corner.translated(r.left(), r.bottom() + 1 - 2 * radius), QRegion::Ellipse);
    region += QRegion(corner.translated(r.right() + 1 - 2 * radius, r.bottom() + 1 - 2 * radius), QRegion::Ellipse);
    return region;
}

QRect toRect(const QVariant &v)
{
    return v.toRectF().toAlignedRect();
}
}

Shell::Shell(QObject *parent)
    : QObject(parent)
    , m_config(KSharedConfig::openConfig(u"covedockrc"_s))
    , m_watcher(KConfigWatcher::create(m_config))
{
    readLaunchers();
    connect(m_watcher.data(), &KConfigWatcher::configChanged, this, [this](const KConfigGroup &group, const QByteArrayList &names) {
        if (group.name() != "General"_L1)
            return;
        if (names.contains("Launchers"))
            readLaunchers();
        Q_EMIT configChanged();
    });

    m_screen = QGuiApplication::primaryScreen();
    connect(qGuiApp, &QGuiApplication::primaryScreenChanged, this, [this](QScreen *screen) {
        m_screen = screen;
        Q_EMIT screenChanged();
    });

    watchTrash();
}

// ---- Settings

void Shell::readLaunchers()
{
    const KConfigGroup general = m_config->group(u"General"_s);
    QStringList list;
    if (general.hasKey("Launchers")) {
        list = general.readEntry("Launchers", QStringList());
    } else {
        for (const QString &app : defaultApps) {
            if (!QStandardPaths::locate(QStandardPaths::ApplicationsLocation, app).isEmpty())
                list << u"applications:"_s + app;
        }
    }
    if (list != m_launchers) {
        m_launchers = list;
        Q_EMIT launchersChanged();
    }
}

void Shell::setLaunchers(const QStringList &launchers)
{
    if (launchers == m_launchers)
        return;
    m_launchers = launchers;
    KConfigGroup general = m_config->group(u"General"_s);
    general.writeEntry("Launchers", launchers);
    m_config->sync();
    Q_EMIT launchersChanged();
}

int Shell::size() const
{
    return std::max(0, m_config->group(u"General"_s).readEntry("Size", 0));
}

QString Shell::position() const
{
    const QString p = m_config->group(u"General"_s).readEntry("Position", u"bottom"_s);
    return (p == "left"_L1 || p == "right"_L1) ? p : u"bottom"_s;
}

QString Shell::hiding() const
{
    const QString h = m_config->group(u"General"_s).readEntry("Hiding", u"dodge"_s);
    return (h == "autohide"_L1 || h == "never"_L1) ? h : u"dodge"_s;
}

bool Shell::magnify() const
{
    return m_config->group(u"General"_s).readEntry("Magnify", true);
}

double Shell::magnifyScale() const
{
    return std::max(0.0, m_config->group(u"General"_s).readEntry("MagnifyScale", 0.0));
}

QUrl Shell::launcherSource() const
{
    const QString file = QStandardPaths::locate(QStandardPaths::GenericDataLocation,
                                                u"plasma/plasmoids/org.cove.launcher/contents/ui/Launcher.qml"_s);
    return file.isEmpty() ? QUrl() : QUrl::fromLocalFile(file);
}

// ---- Window shape

void Shell::setInputRegion(QWindow *window, const QVariantList &rects)
{
    if (!window)
        return;
    QRegion region;
    for (const QVariant &r : rects)
        region += toRect(r);
    // An empty mask means "the whole window" to Qt, so a hidden dock keeps one pixel.
    if (region.isEmpty())
        region = QRect(0, 0, 1, 1);
    window->setMask(region);
}

void Shell::setBlurRegion(QWindow *window, const QVariantList &rects, const QVariantList &radii)
{
    if (!window)
        return;
    QRegion region;
    for (int i = 0; i < rects.size(); ++i)
        region += roundedRect(toRect(rects.at(i)), i < radii.size() ? radii.at(i).toInt() : 0);
    // Cove's blur effect blurs the whole of any dock window that doesn't ask for blur itself
    // (BlurDocks), and an empty region means "the whole window" too. With nothing to blur (the
    // dock hidden), ask for one corner pixel, which is see-through and blurs to itself.
    if (region.isEmpty())
        region = QRect(0, 0, 1, 1);
    KWindowEffects::enableBlurBehind(window, true, region);
}

// ---- Trash

void Shell::watchTrash()
{
    m_trashDir = QStandardPaths::writableLocation(QStandardPaths::GenericDataLocation) + u"/Trash/files"_s;
    connect(&m_trashWatcher, &QFileSystemWatcher::directoryChanged, this, [this] {
        watchTrash();
    });
    // Watch the trash folder, or the nearest parent that exists until it does.
    for (const QString &d : m_trashWatcher.directories())
        m_trashWatcher.removePath(d);
    QString dir = m_trashDir;
    while (!QDir(dir).exists() && dir.contains(u'/'))
        dir = dir.left(dir.lastIndexOf(u'/'));
    if (!dir.isEmpty())
        m_trashWatcher.addPath(dir);
    updateTrash();
}

void Shell::updateTrash()
{
    const bool full = QDir(m_trashDir).exists()
        && !QDir(m_trashDir).entryList(QDir::AllEntries | QDir::NoDotAndDotDot | QDir::Hidden | QDir::System).isEmpty();
    if (full != m_trashFull) {
        m_trashFull = full;
        Q_EMIT trashChanged();
    }
}

void Shell::trash(const QList<QUrl> &urls)
{
    if (urls.isEmpty())
        return;
    KIO::CopyJob *job = KIO::trash(urls);
    KIO::FileUndoManager::self()->recordCopyJob(job);
}

void Shell::emptyTrash()
{
    // Asks first, the same question Files asks.
    auto *ask = new KIO::WidgetsAskUserActionHandler(this);
    connect(ask, &KIO::AskUserActionInterface::askUserDeleteResult, this,
            [ask](bool allowed, const QList<QUrl> &, KIO::AskUserActionInterface::DeletionType, QWidget *) {
                if (allowed)
                    KIO::emptyTrash();
                ask->deleteLater();
            });
    ask->askUserDelete({}, KIO::AskUserActionInterface::EmptyTrash, KIO::AskUserActionInterface::DefaultConfirmation);
}

void Shell::openTrash()
{
    auto *job = new KIO::OpenUrlJob(QUrl(u"trash:/"_s));
    job->start();
}
