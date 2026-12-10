// Cove Settings: the computer's settings in Cove's own pages (Wi-Fi, Bluetooth, sound, displays,
// mice and trackpads, notifications, power, appearance, about), with KDE's detailed pages one
// click away for everything else.
//
// One window only: opening it again (from the dock, the launcher, the "Appearance" entry or the
// desktop's "Change Wallpaper…") brings the open window forward at the page asked for.
//   cove-control [--page wifi|bluetooth|sound|displays|pointer|notifications|power|appearance|about|all]
//                [--section wallpaper]
//   cove-control --wallpaper           same as --page appearance --section wallpaper
//   cove-control cove-settings:sound   the same as a link (cove-settings:appearance?section=wallpaper);
//                                      Plasma widgets open these with Qt.openUrlExternally, which
//                                      launches through KIO and so may bring the window forward
#include "account.h"
#include "backend.h"
#include "clock.h"
#include "keyboard.h"
#include "maintenance.h"
#include "shortcuts.h"
#include "windowsapp.h"
#include "system.h"

#include <KDBusService>
#include <KWindowSystem>

#include <QApplication>
#include <QCommandLineParser>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QUrl>
#include <QUrlQuery>

using namespace Qt::StringLiterals;

namespace
{
struct Request {
    QString page;
    QString section;
};

void addOptions(QCommandLineParser &parser)
{
    parser.addOption(QCommandLineOption(u"page"_s, u"Open at this page."_s, u"name"_s));
    parser.addOption(QCommandLineOption(u"section"_s, u"Scroll to this section of the page."_s, u"name"_s));
    parser.addOption(QCommandLineOption(u"wallpaper"_s, u"Open at the wallpapers."_s));
    parser.addOption(QCommandLineOption(u"shortcuts"_s, u"Show the keyboard shortcut overlay."_s));
    parser.addOption(QCommandLineOption(u"windows-app"_s, u"Explain a Windows program and offer ways to run it."_s, u"file"_s));
    parser.addPositionalArgument(u"url"_s, u"A cove-settings: link to open."_s, u"[url]"_s);
}

Request request(const QCommandLineParser &parser)
{
    if (parser.isSet(u"wallpaper"_s))
        return {u"appearance"_s, u"wallpaper"_s};
    for (const QString &arg : parser.positionalArguments()) {
        const QUrl url(arg);
        if (url.scheme() == "cove-settings"_L1) {
            const QString page = url.path().section(u'/', 0, 0, QString::SectionSkipEmpty);
            return {page.isEmpty() ? url.host() : page, QUrlQuery(url).queryItemValue(u"section"_s)};
        }
    }
    return {parser.value(u"page"_s), parser.value(u"section"_s)};
}

Request request(const QStringList &arguments)
{
    QCommandLineParser parser;
    addOptions(parser);
    parser.parse(arguments);
    return request(parser);
}

// The keyboard shortcut overlay: its own instance (org.cove.cove-shortcuts on the bus), so
// asking for it again while it's open (Meta+/ twice) closes it.
int runShortcuts(QApplication &app)
{
    QApplication::setApplicationName(u"cove-shortcuts"_s);
    QApplication::setDesktopFileName(u"org.cove.shortcuts"_s);
    KDBusService service(KDBusService::Unique);
    QObject::connect(&service, &KDBusService::activateRequested, &app, &QCoreApplication::quit);
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(u"org.kde.desktop"_s);
    Shortcuts shortcuts;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(u"shortcuts"_s, &shortcuts);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("org.cove.control", "Shortcuts");
    return app.exec();
}

// Opening a Windows program (.exe, .msi): one small window per file.
int runWindowsApp(QApplication &app, const QString &file)
{
    QApplication::setApplicationName(u"cove-windows-app"_s);
    QApplication::setApplicationDisplayName(u"Windows Program"_s);
    QApplication::setDesktopFileName(u"org.cove.windowsapp"_s);
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(u"org.kde.desktop"_s);
    WindowsApp windowsApp(file);
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(u"windowsApp"_s, &windowsApp);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("org.cove.control", "WindowsApp");
    return app.exec();
}
}

int main(int argc, char *argv[])
{
    // The desktop Qt Quick style draws through QStyle, so this is a QApplication.
    QApplication app(argc, argv);
    QApplication::setApplicationName(u"cove-control"_s);
    QApplication::setOrganizationDomain(u"cove.org"_s);
    QApplication::setApplicationDisplayName(u"Settings"_s);
    QApplication::setApplicationVersion(QStringLiteral(COVE_CONTROL_VERSION));
    QApplication::setDesktopFileName(u"org.cove.settings"_s);
    // If the chosen icon theme is missing (or lacks an icon), use Breeze rather than blank
    // icons, as Plasma itself does.
    QIcon::setFallbackThemeName(u"breeze"_s);
    QApplication::setWindowIcon(QIcon::fromTheme(u"org.cove.settings"_s, QIcon::fromTheme(u"preferences-system"_s)));

    QCommandLineParser parser;
    parser.setApplicationDescription(u"Cove Settings."_s);
    parser.addHelpOption();
    parser.addVersionOption();
    addOptions(parser);
    parser.process(app);
    const Request start = request(parser);
    if (parser.isSet(u"shortcuts"_s))
        return runShortcuts(app);
    if (parser.isSet(u"windows-app"_s))
        return runWindowsApp(app, parser.value(u"windows-app"_s));

    // A second start hands its arguments to the running window and exits here.
    KDBusService service(KDBusService::Unique);

    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(u"org.kde.desktop"_s);

    Backend appearance;
    System system;
    Keyboard keyboard;
    Account account;
    Clock clock;
    Maintenance maintenance;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(u"appearance"_s, &appearance);
    engine.rootContext()->setContextProperty(u"system"_s, &system);
    engine.rootContext()->setContextProperty(u"keyboard"_s, &keyboard);
    engine.rootContext()->setContextProperty(u"account"_s, &account);
    engine.rootContext()->setContextProperty(u"clock"_s, &clock);
    engine.rootContext()->setContextProperty(u"maintenance"_s, &maintenance);
    engine.rootContext()->setContextProperty(u"startPage"_s, start.page);
    engine.rootContext()->setContextProperty(u"startSection"_s, start.section);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("org.cove.control", "Main");

    QObject::connect(&service, &KDBusService::activateRequested, &app,
                     [&engine](const QStringList &arguments, const QString &) {
        if (engine.rootObjects().isEmpty())
            return;
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        if (!window)
            return;
        // Opened again with a page: go there (glide to the section if the window was in view).
        // Without one, the window stays where it was.
        if (const Request r = request(arguments); !r.page.isEmpty()) {
            const bool wasVisible = window->isVisible() && window->visibility() != QWindow::Minimized;
            QMetaObject::invokeMethod(window, "showPage", Q_ARG(QVariant, r.page), Q_ARG(QVariant, r.section),
                                      Q_ARG(QVariant, !wasVisible));
        }
        window->show();
        if (window->visibility() == QWindow::Minimized)
            window->showNormal();
        // KDBusService has put the caller's activation token in the environment.
        KWindowSystem::updateStartupId(window);
        KWindowSystem::activateWindow(window);
    });

    return app.exec();
}
