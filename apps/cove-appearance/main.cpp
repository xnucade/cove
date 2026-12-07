// Cove Appearance: one page for the look of the whole desktop.
#include "backend.h"

#include <QApplication>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QQuickStyle>

int main(int argc, char *argv[])
{
    // The desktop Qt Quick style draws through QStyle, so this is a QApplication.
    QApplication app(argc, argv);
    QApplication::setApplicationName(QStringLiteral("cove-appearance"));
    QApplication::setApplicationDisplayName(QStringLiteral("Appearance"));
    QApplication::setApplicationVersion(QStringLiteral(COVE_APPEARANCE_VERSION));
    QApplication::setDesktopFileName(QStringLiteral("org.cove.appearance"));
    QApplication::setWindowIcon(QIcon::fromTheme(QStringLiteral("preferences-desktop-theme-global")));
    if (qEnvironmentVariableIsEmpty("QT_QUICK_CONTROLS_STYLE"))
        QQuickStyle::setStyle(QStringLiteral("org.kde.desktop"));

    Backend backend;
    QQmlApplicationEngine engine;
    engine.rootContext()->setContextProperty(QStringLiteral("backend"), &backend);
    QObject::connect(&engine, &QQmlApplicationEngine::objectCreationFailed, &app,
                     [] { QCoreApplication::exit(1); }, Qt::QueuedConnection);
    engine.loadFromModule("org.cove.appearance", "Main");
    return app.exec();
}
