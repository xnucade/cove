#include "windowsapp.h"

#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>
#include <QStringList>

using namespace Qt::StringLiterals;

namespace
{
const QString kBottles = u"com.usebottles.bottles"_s;
}

WindowsApp::WindowsApp(const QString &path, QObject *parent)
    : QObject(parent)
    , m_path(QFileInfo(path).absoluteFilePath())
    , m_appName(guessName(QFileInfo(path).fileName()))
{
    refresh();
}

QString WindowsApp::fileName() const
{
    return QFileInfo(m_path).fileName();
}

bool WindowsApp::installer() const
{
    const QString name = fileName().toLower();
    return name.endsWith(".msi"_L1) || name.contains("setup"_L1) || name.contains("install"_L1);
}

QString WindowsApp::guessName(const QString &fileName)
{
    QString stem = QFileInfo(fileName).completeBaseName();
    // "(1)" from a second download, then CamelCase apart: "SpotifySetup" -> "Spotify Setup".
    stem.remove(QRegularExpression(u"\\s*\\(\\d+\\)$"_s));
    stem.replace(QRegularExpression(u"([a-z])([A-Z])"_s), u"\\1 \\2"_s);
    static const QStringList noise = {
        u"setup"_s, u"installer"_s, u"install"_s, u"win"_s, u"win32"_s, u"win64"_s, u"windows"_s,
        u"x64"_s, u"x86"_s, u"amd64"_s, u"arm64"_s, u"64bit"_s, u"32bit"_s, u"full"_s, u"latest"_s,
        u"web"_s, u"offline"_s, u"online"_s, u"portable"_s, u"release"_s, u"stable"_s, u"x"_s,
    };
    QStringList words;
    for (const QString &w : stem.split(QRegularExpression(u"[\\s_.+-]+"_s), Qt::SkipEmptyParts)) {
        if (noise.contains(w.toLower()) || w.contains(QRegularExpression(u"^v?\\d"_s)))
            continue;
        words << w;
        if (words.size() == 2)
            break;
    }
    return words.isEmpty() ? stem : words.join(u' ');
}

void WindowsApp::refresh()
{
    QProcess p;
    p.start(u"flatpak"_s, {u"info"_s, kBottles});
    const bool bottles = p.waitForFinished(5000) && p.exitStatus() == QProcess::NormalExit && p.exitCode() == 0;
    const bool wine = !QStandardPaths::findExecutable(u"wine"_s).isEmpty();
    if (bottles != m_bottles || wine != m_wine) {
        m_bottles = bottles;
        m_wine = wine;
        Q_EMIT toolsChanged();
    }
}

void WindowsApp::searchLinux() const
{
    QProcess::startDetached(u"plasma-discover"_s, {u"--search"_s, m_appName});
}

void WindowsApp::getBottles() const
{
    QProcess::startDetached(u"plasma-discover"_s, {u"appstream://"_s + kBottles});
}

bool WindowsApp::openWithBottles() const
{
    // As Bottles' own launcher does: hand the file through the document portal.
    return QProcess::startDetached(u"flatpak"_s, {u"run"_s, u"--file-forwarding"_s, kBottles, u"@@"_s, m_path, u"@@"_s});
}

bool WindowsApp::runWithWine() const
{
    return QProcess::startDetached(u"wine"_s, {u"start"_s, u"/unix"_s, m_path});
}
