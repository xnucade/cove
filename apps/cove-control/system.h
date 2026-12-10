// The parts of Settings that aren't appearance: facts about the computer, mice and trackpads
// (through KWin's input-device D-Bus API, which also saves them), Night Light, and the list of
// KDE's detailed settings pages.
#pragma once

#include <QObject>
#include <QVariantList>

class System : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap about READ about CONSTANT)
    Q_PROPERTY(QString graphics READ graphics NOTIFY graphicsChanged)
    Q_PROPERTY(QVariantList pointers READ pointers NOTIFY devicesChanged)
    Q_PROPERTY(bool nightLight READ nightLight NOTIFY nightLightChanged)
    Q_PROPERTY(int nightTemperature READ nightTemperature NOTIFY nightLightChanged)
    Q_PROPERTY(QVariantList detailedPages READ detailedPages CONSTANT)

public:
    explicit System(QObject *parent = nullptr);

    QVariantMap about() const { return m_about; }
    QString graphics();
    QVariantList pointers() const { return m_pointers; }
    bool nightLight() const { return m_nightLight; }
    int nightTemperature() const { return m_nightTemperature; }
    QVariantList detailedPages() const { return m_pages; }

    // Opens one of KDE's settings pages on its own ("kcm_kscreen").
    Q_INVOKABLE void openPage(const QString &id) const;
    // Starts a program if it is installed; false if it isn't.
    Q_INVOKABLE bool launch(const QString &program, const QStringList &args = {}) const;
    Q_INVOKABLE bool hasProgram(const QString &program) const;

    Q_INVOKABLE void reloadDevices();
    // `property` is a KWin InputDevice property: naturalScroll, tapToClick, pointerAcceleration…
    Q_INVOKABLE void setDeviceProperty(const QString &sysName, const QString &property, const QVariant &value);

    Q_INVOKABLE void setNightLight(bool on);
    Q_INVOKABLE void setNightTemperature(int kelvin);

Q_SIGNALS:
    void devicesChanged();
    void nightLightChanged();
    void graphicsChanged();

private:
    void readAbout();
    void readNightLight();
    void scanPages();

    QVariantMap m_about;
    QString m_graphics;
    bool m_graphicsRead = false;
    QVariantList m_pointers;
    bool m_nightLight = false;
    int m_nightTemperature = 4500;
    QVariantList m_pages;
};
