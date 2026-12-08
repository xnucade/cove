// Cove Appearance: one page for the look of the whole desktop.
//
// One window only: opening it again (from the launcher, the dock, or the desktop's
// "Change Wallpaper…") brings the open window forward. `--wallpaper` opens it scrolled to the
// wallpaper section.
#include "backend.h"

#include <KDBusService>
#include <KWindowSystem>

#include <QApplication>
#include <QCommandLineParser>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>

using namespace Qt::StringLiterals;

namespace
{
// The section a command line asks for ("" = the top of the page).
QString requestedSection(const QStringList &arguments)
{
    QCommandLineParser parser;
    parser.addOption(QCommandLineOption(u"wallpaper"_s));
    parser.parse(arguments);
    return parser.isSet(u"wallpaper"_s) ? u"wallpaper"_s : QString();
}
}

int main(int argc, char *argv[])
{
    // The desktop Qt Quick style draws through QStyle, so this is a QApplication.
    QApplication app(argc, argv);
    QApplication::setApplicationName(u"cove-appearance"_s);
    QApplication::setOrganizationDomain(u"cove.org"_s);
    QApplication::setApplicationDisplayName(u"Appearance"_s);
    QApplication::setApplicationVersion(QStringLiteral(COVE_APPEARANCE_VERSION));
    QApplication::setDesktopFileName(u"org.cove.appearance"_s);
    QApplication::setWindowIcon(QIcon::fromTheme(u"preferences-desktop-theme-global"_s));

    QCommandLineParser parser;
    parser.setApplicationDescription(u"Light or dark, accent colour, wallpaper, dock, glass and motion."_s);
    parser.addHelpOption();
    parser.addVersionOption();
    parser.addOption(QCommandLineOption(u"wallpaper"_s, u"Open at the wallpaper section."_s));
    parser.process(app);

    // A second start hands its arguments to the running window and exits here.
    KDBusService service(KDBusService::Unique);

    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(u"org.kde.desktop"_s);

    Backend backend;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(u"backend"_s, &backend);
    engine.rootContext()->setContextProperty(u"startSection"_s, requestedSection(QCoreApplication::arguments()));
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("org.cove.appearance", "Main");

    QObject::connect(&service, &KDBusService::activateRequested, &app,
                     [&engine](const QStringList &arguments, const QString &) {
        if (engine.rootObjects().isEmpty())
            return;
        auto *window = qobject_cast<QQuickWindow *>(engine.rootObjects().constFirst());
        if (!window)
            return;
        // Opened again with a section: scroll there (glide if the window was in view). Without
        // one, the page stays where it was.
        if (const QString section = requestedSection(arguments); !section.isEmpty()) {
            const bool wasVisible = window->isVisible() && window->visibility() != QWindow::Minimized;
            QMetaObject::invokeMethod(window, "showSection", Q_ARG(QVariant, section), Q_ARG(QVariant, !wasVisible));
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
