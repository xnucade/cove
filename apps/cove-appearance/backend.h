// Cove Appearance: reads the user's current look and applies changes live.
// Every setter writes the user's own config (so /etc/xdg defaults stay untouched) and then tells
// the running component to pick it up: KConfig change notifications for apps and Plasma, D-Bus for
// KWin effects and the wallpaper, and Plasma's own plasma-apply-* tools where they exist.
#pragma once

#include <QObject>
#include <QString>
#include <QVariantList>

class Backend : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QString colorMode READ colorMode NOTIFY stateChanged)
    Q_PROPERTY(QString accent READ accent NOTIFY stateChanged)
    Q_PROPERTY(bool accentFromWallpaper READ accentFromWallpaper NOTIFY stateChanged)
    Q_PROPERTY(QString wallpaper READ wallpaper NOTIFY stateChanged)
    Q_PROPERTY(QVariantList wallpapers READ wallpapers NOTIFY stateChanged)
    Q_PROPERTY(bool dockFound READ dockFound NOTIFY stateChanged)
    Q_PROPERTY(int dockSize READ dockSize NOTIFY stateChanged)
    Q_PROPERTY(QString dockPosition READ dockPosition NOTIFY stateChanged)
    Q_PROPERTY(bool dockAutoHide READ dockAutoHide NOTIFY stateChanged)
    Q_PROPERTY(bool dockMagnify READ dockMagnify NOTIFY stateChanged)
    Q_PROPERTY(int cornerRadius READ cornerRadius NOTIFY stateChanged)
    Q_PROPERTY(int glassStrength READ glassStrength NOTIFY stateChanged)
    Q_PROPERTY(bool liquidEdges READ liquidEdges NOTIFY stateChanged)
    Q_PROPERTY(double animationSpeed READ animationSpeed NOTIFY stateChanged)
    Q_PROPERTY(bool buttonsOnLeft READ buttonsOnLeft NOTIFY stateChanged)

public:
    explicit Backend(QObject *parent = nullptr);

    QString colorMode() const { return m_colorMode; }
    QString accent() const { return m_accent; }
    bool accentFromWallpaper() const { return m_accentFromWallpaper; }
    QString wallpaper() const { return m_wallpaper; }
    QVariantList wallpapers() const { return m_wallpapers; }
    bool dockFound() const { return m_dockFound; }
    int dockSize() const { return m_dockSize; }
    QString dockPosition() const { return m_dockPosition; }
    bool dockAutoHide() const { return m_dockAutoHide; }
    bool dockMagnify() const { return m_dockMagnify; }
    int cornerRadius() const { return m_cornerRadius; }
    int glassStrength() const { return m_glassStrength; }
    bool liquidEdges() const { return m_liquidEdges; }
    double animationSpeed() const { return m_animationSpeed; }
    bool buttonsOnLeft() const { return m_buttonsOnLeft; }

    Q_INVOKABLE void reload();
    Q_INVOKABLE void setColorMode(const QString &mode);           // "light", "dark", "auto"
    Q_INVOKABLE void setAccent(const QString &hexColor);
    Q_INVOKABLE void setAccentFromWallpaper(bool on);
    Q_INVOKABLE void setWallpaper(const QString &packagePath);
    Q_INVOKABLE void setDockSize(int px);                         // 0 = Cove's default
    Q_INVOKABLE void setDockPosition(const QString &edge);        // "left", "bottom", "right"
    Q_INVOKABLE void setDockAutoHide(bool on);
    Q_INVOKABLE void setDockMagnify(bool on);
    Q_INVOKABLE void setCornerRadius(int px);
    Q_INVOKABLE void setGlassStrength(int strength);              // 1..15
    Q_INVOKABLE void setLiquidEdges(bool on, int strength);
    Q_INVOKABLE void setAnimationSpeed(double factor);            // 0 = no animations
    Q_INVOKABLE void setButtonsOnLeft(bool left);

Q_SIGNALS:
    void stateChanged();
    void message(const QString &text);

private:
    QString runShellScript(const QString &script) const;
    void reconfigureEffect(const QString &effectId) const;
    void reconfigureKWin() const;
    void runTool(const QString &program, const QStringList &args);
    void scanWallpapers();
    void readDock();
    void readWallpaper();
    void writeDock(const QString &key, const QVariant &value);

    QString m_colorMode = QStringLiteral("auto");
    QString m_accent;
    bool m_accentFromWallpaper = false;
    QString m_wallpaper;
    QVariantList m_wallpapers;
    bool m_dockFound = false;
    int m_dockSize = 0;
    QString m_dockPosition = QStringLiteral("bottom");
    bool m_dockAutoHide = false;
    bool m_dockMagnify = true;
    int m_cornerRadius = 12;
    int m_glassStrength = 11;
    bool m_liquidEdges = true;
    double m_animationSpeed = 1.0;
    bool m_buttonsOnLeft = true;
};
