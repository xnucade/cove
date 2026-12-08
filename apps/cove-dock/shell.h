// What the dock's QML can't do by itself: shape its window (where it takes clicks, where KWin
// blurs behind it), read and write the dock's settings (covedockrc), and the trash.
#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QPointer>
#include <QScreen>
#include <QStringList>
#include <QUrl>
#include <QVariantList>

#include <KConfigWatcher>
#include <KSharedConfig>

class QWindow;

class Shell : public QObject
{
    Q_OBJECT
    // Settings, from ~/.config/covedockrc [General] (Cove Appearance writes them). 0 / "" mean
    // "Cove's default", which the QML takes from the design tokens.
    Q_PROPERTY(QStringList launchers READ launchers WRITE setLaunchers NOTIFY launchersChanged)
    Q_PROPERTY(int size READ size NOTIFY configChanged)
    Q_PROPERTY(QString position READ position NOTIFY configChanged)
    Q_PROPERTY(QString hiding READ hiding NOTIFY configChanged)
    Q_PROPERTY(bool magnify READ magnify NOTIFY configChanged)
    Q_PROPERTY(double magnifyScale READ magnifyScale NOTIFY configChanged)
    // The screen the dock lives on: the primary one.
    Q_PROPERTY(QScreen *screen READ screen NOTIFY screenChanged)
    Q_PROPERTY(bool trashFull READ trashFull NOTIFY trashChanged)
    // The launcher card's QML, from the installed launcher widget (the same card as the top bar's).
    Q_PROPERTY(QUrl launcherSource READ launcherSource CONSTANT)

public:
    explicit Shell(QObject *parent = nullptr);

    QStringList launchers() const { return m_launchers; }
    void setLaunchers(const QStringList &launchers);
    int size() const;
    QString position() const;
    QString hiding() const;
    bool magnify() const;
    double magnifyScale() const;
    QScreen *screen() const { return m_screen; }
    bool trashFull() const { return m_trashFull; }
    QUrl launcherSource() const;

    // Clicks reach the window only inside these rects (window coordinates); outside them they go
    // to whatever is underneath.
    Q_INVOKABLE void setInputRegion(QWindow *window, const QVariantList &rects);
    // KWin blurs behind these rounded rects (radii: one per rect).
    Q_INVOKABLE void setBlurRegion(QWindow *window, const QVariantList &rects, const QVariantList &radii);

    Q_INVOKABLE void trash(const QList<QUrl> &urls);
    Q_INVOKABLE void emptyTrash();
    Q_INVOKABLE void openTrash();

Q_SIGNALS:
    void launchersChanged();
    void configChanged();
    void screenChanged();
    void trashChanged();

private:
    void readLaunchers();
    void watchTrash();
    void updateTrash();

    KSharedConfig::Ptr m_config;
    KConfigWatcher::Ptr m_watcher;
    QStringList m_launchers;
    QPointer<QScreen> m_screen;
    QFileSystemWatcher m_trashWatcher;
    QString m_trashDir;
    bool m_trashFull = false;
};
