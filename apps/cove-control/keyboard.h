// Keyboard: input sources (layouts, in kxkbrc, which KWin reloads on a D-Bus signal) and key
// repeat / Num Lock (in kcminputrc, which KWin watches). The same keys KDE's page writes.
#pragma once

#include <QHash>
#include <QObject>
#include <QVariantList>

class Keyboard : public QObject
{
    Q_OBJECT
    // [{ layout: "us", variant: "", name: "English (US)", short: "EN" }]
    Q_PROPERTY(QVariantList layouts READ layouts NOTIFY layoutsChanged)
    Q_PROPERTY(bool repeat READ repeat NOTIFY typingChanged)
    Q_PROPERTY(int repeatDelay READ repeatDelay NOTIFY typingChanged)
    Q_PROPERTY(int repeatRate READ repeatRate NOTIFY typingChanged)
    // 0 = on, 1 = off, 2 = leave as it was (kcminputrc's values).
    Q_PROPERTY(int numLock READ numLock NOTIFY typingChanged)
    Q_PROPERTY(QString switchShortcut READ switchShortcut NOTIFY layoutsChanged)

public:
    explicit Keyboard(QObject *parent = nullptr);

    QVariantList layouts() const { return m_layouts; }
    bool repeat() const { return m_repeat; }
    int repeatDelay() const { return m_repeatDelay; }
    int repeatRate() const { return m_repeatRate; }
    int numLock() const { return m_numLock; }
    QString switchShortcut() const { return m_switchShortcut; }

    Q_INVOKABLE void load();
    // Every layout and variant xkeyboard-config knows, for the picker:
    // [{ key: "de|nodeadkeys", title, subtitle, search }]
    Q_INVOKABLE QVariantList availableLayouts();
    Q_INVOKABLE void addLayout(const QString &key);
    Q_INVOKABLE void removeLayout(int index);
    Q_INVOKABLE void moveLayout(int from, int to);

    Q_INVOKABLE void setRepeat(bool on);
    Q_INVOKABLE void setRepeatDelay(int ms);
    Q_INVOKABLE void setRepeatRate(int perSecond);
    Q_INVOKABLE void setNumLock(int mode);

Q_SIGNALS:
    void layoutsChanged();
    void typingChanged();

private:
    struct Layout {
        QString layout;
        QString variant;
    };
    void readNames();
    QVariantMap describe(const Layout &l);
    void writeLayouts();

    QList<Layout> m_list;
    QVariantList m_layouts;
    bool m_repeat = true;
    int m_repeatDelay = 600;
    int m_repeatRate = 25;
    int m_numLock = 2;
    QString m_switchShortcut;

    // From evdev.xml: "us" → "English (US)", "us|intl" → "English (US, intl., with dead keys)".
    QHash<QString, QString> m_names;
    QHash<QString, QString> m_shortNames;
    QVariantList m_available;
};
