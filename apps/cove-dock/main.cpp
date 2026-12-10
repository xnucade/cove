// Cove dock: the dock at the bottom (or side) of the screen, as an app of its own rather than a
// Plasma panel, so its icons can grow under the pointer. See Main.qml.
#include "shell.h"

#include <QApplication>
#include <QIcon>
#include <QLockFile>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>
#include <QQuickWindow>
#include <QStandardPaths>

#include <KLocalizedContext>
#include <KLocalizedString>

using namespace Qt::StringLiterals;

int main(int argc, char *argv[])
{
    // Menus are real menus (drawn by the Cove style), so this is a QApplication.
    QApplication app(argc, argv);
    QApplication::setApplicationName(u"cove-dock"_s);
    QApplication::setApplicationDisplayName(u"Dock"_s);
    QApplication::setApplicationVersion(QStringLiteral(COVE_DOCK_VERSION));
    // KWin only lets the dock see other apps' windows because org.cove.dock.desktop asks for it.
    QApplication::setDesktopFileName(u"org.cove.dock"_s);
    QApplication::setQuitOnLastWindowClosed(false);
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(u"org.kde.desktop"_s);

    // One dock per session.
    QLockFile lock(QStandardPaths::writableLocation(QStandardPaths::RuntimeLocation) + u"/cove-dock.lock"_s);
    if (!lock.tryLock(100))
        return 0;

    KLocalizedString::setApplicationDomain("cove-dock");

    Shell shell;
    QQmlApplicationEngine engine;
    // i18n() in QML (the dock's own and the launcher card's).
    engine.rootContext()->setContextObject(new KLocalizedContext(&engine));
    engine.rootContext()->setContextProperty(u"shell"_s, &shell);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("org.cove.dock", "Main");
    return app.exec();
}
