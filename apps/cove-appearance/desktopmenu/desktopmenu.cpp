// Cove's desktop right-click menu (a Plasma containment-actions plugin, org.cove.desktopmenu).
//
// It stands in for Plasma's standard menu on the desktop so there is one place for the look of
// the desktop: "Change Wallpaper…" opens Cove Appearance at its wallpaper section instead of
// Plasma's "Desktop and Wallpaper" dialog. The rest is what Plasma's menu shows by default: the
// desktop's own items (new folder, paste, arrange, icon size…), display settings and edit mode.
// Switched on for new users by /etc/skel/.config/plasma-org.kde.plasma.desktop-appletsrc.

#include <QAction>
#include <QIcon>
#include <QKeySequence>

#include <KIO/ApplicationLauncherJob>
#include <KIO/CommandLauncherJob>
#include <KPluginFactory>
#include <KService>

#include <Plasma/Containment>
#include <Plasma/ContainmentActions>

using namespace Qt::StringLiterals;

class DesktopMenu : public Plasma::ContainmentActions
{
    Q_OBJECT

public:
    DesktopMenu(QObject *parent, const QVariantList &args)
        : Plasma::ContainmentActions(parent, args)
    {
        m_wallpaper = new QAction(QIcon::fromTheme(u"preferences-desktop-wallpaper"_s), u"Change Wallpaper…"_s, this);
        connect(m_wallpaper, &QAction::triggered, this, [] {
            auto *job = new KIO::CommandLauncherJob(u"cove-appearance"_s, {u"--wallpaper"_s});
            job->setDesktopName(u"org.cove.appearance"_s);
            job->start();
        });

        m_displays = new QAction(QIcon::fromTheme(u"preferences-desktop-display"_s), u"Display Settings…"_s, this);
        connect(m_displays, &QAction::triggered, this, [] {
            if (const KService::Ptr service = KService::serviceByDesktopName(u"kcm_kscreen"_s)) {
                (new KIO::ApplicationLauncherJob(service))->start();
            }
        });

        m_sep1 = new QAction(this);
        m_sep1->setSeparator(true);
        m_sep2 = new QAction(this);
        m_sep2->setSeparator(true);
    }

    QList<QAction *> contextualActions() override
    {
        Plasma::Containment *c = containment();
        if (!c) {
            return {};
        }

        // Only meant for the desktop; on anything else behave like a plain menu.
        if (c->containmentType() != Plasma::Containment::Desktop) {
            QList<QAction *> actions = c->contextualActions();
            if (QAction *configure = c->internalAction(u"configure"_s)) {
                actions << configure;
            }
            return actions;
        }

        // Plasma's dialog keeps its Ctrl+Shift+D shortcut even when it is out of the menu, which
        // would leave a second way to change the wallpaper. The desktop sets the action up after
        // this plugin loads, so it is done here rather than in the constructor.
        if (QAction *configure = c->internalAction(u"configure"_s); configure && !configure->shortcut().isEmpty()) {
            configure->setShortcut(QKeySequence());
        }

        QList<QAction *> actions = c->contextualActions();
        actions << m_sep1 << m_wallpaper;
        if (KService::serviceByDesktopName(u"kcm_kscreen"_s)) {
            actions << m_displays;
        }
        if (QAction *editMode = c->internalAction(u"desktop edit mode"_s)) {
            actions << m_sep2 << editMode;
        }
        return tidy(actions);
    }

private:
    // No separator first, last, or twice in a row (the desktop's own list can end in one).
    static QList<QAction *> tidy(const QList<QAction *> &in)
    {
        QList<QAction *> out;
        for (QAction *a : in) {
            if (!a || !a->isVisible()) {
                continue;
            }
            if (a->isSeparator() && (out.isEmpty() || out.last()->isSeparator())) {
                continue;
            }
            out << a;
        }
        while (!out.isEmpty() && out.last()->isSeparator()) {
            out.removeLast();
        }
        return out;
    }

    QAction *m_wallpaper = nullptr;
    QAction *m_displays = nullptr;
    QAction *m_sep1 = nullptr;
    QAction *m_sep2 = nullptr;
};

K_PLUGIN_CLASS_WITH_JSON(DesktopMenu, "org.cove.desktopmenu.json")

#include "desktopmenu.moc"
