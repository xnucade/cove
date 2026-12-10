// Opening a Windows program (.exe, .msi): `cove-control --windows-app <file>`, the default app
// for those types. Says plainly what the file is and offers the ways forward: a Linux version
// from Discover, Bottles (Flathub; Discover installs it if it's missing), or Wine if installed.
#pragma once

#include <QObject>
#include <QString>

class WindowsApp : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString fileName READ fileName CONSTANT)
    Q_PROPERTY(QString appName READ appName CONSTANT)
    Q_PROPERTY(bool installer READ installer CONSTANT)
    Q_PROPERTY(bool bottlesInstalled READ bottlesInstalled NOTIFY toolsChanged)
    Q_PROPERTY(bool wineInstalled READ wineInstalled NOTIFY toolsChanged)

public:
    explicit WindowsApp(const QString &path, QObject *parent = nullptr);

    QString fileName() const;
    // A guess at the program's name for the search: "SpotifySetup.exe" -> "Spotify",
    // "vlc-3.0.21-win64.exe" -> "vlc".
    QString appName() const { return m_appName; }
    bool installer() const;
    bool bottlesInstalled() const { return m_bottles; }
    bool wineInstalled() const { return m_wine; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void searchLinux() const;
    Q_INVOKABLE void getBottles() const;
    Q_INVOKABLE bool openWithBottles() const;
    Q_INVOKABLE bool runWithWine() const;

    static QString guessName(const QString &fileName);

Q_SIGNALS:
    void toolsChanged();

private:
    QString m_path;
    QString m_appName;
    bool m_bottles = false;
    bool m_wine = false;
};
