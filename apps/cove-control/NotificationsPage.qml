// Notifications: Do Not Disturb, and KDE's page for per-app choices.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.notificationmanager as NotificationManager

SettingsPage {
    id: page
    title: qsTr("Notifications")
    subtitle: dnd ? qsTr("Do Not Disturb is on") : qsTr("Alerts from apps and the system.")
    iconName: "notifications-symbolic"
    tint: "Red"

    NotificationManager.Settings { id: settings; live: true }
    readonly property bool dnd: {
        const until = settings.notificationsInhibitedUntil;
        return (until instanceof Date && !isNaN(until.getTime()) && until > new Date())
            || settings.notificationsInhibitedByApplication;
    }
    function setDnd(on) {
        if (on) {
            // "In a year" means "until turned off", as Plasma's own toggle does it.
            const until = new Date();
            until.setFullYear(until.getFullYear() + 1);
            settings.notificationsInhibitedUntil = until;
        } else {
            settings.notificationsInhibitedUntil = undefined;
            settings.revokeApplicationInhibitions();
        }
        settings.save();
    }

    Section {
        SettingRow {
            label: qsTr("Do Not Disturb")
            hint: qsTr("Notifications stay quiet and wait in the list until you look.")
            QQC2.Switch {
                checked: page.dnd
                onToggled: page.setDnd(checked)
                Accessible.name: qsTr("Do Not Disturb")
            }
        }
        SettingRow {
            label: qsTr("Show critical notifications in Do Not Disturb")
            QQC2.Switch {
                checked: settings.criticalPopupsInDoNotDisturbMode
                onToggled: { settings.criticalPopupsInDoNotDisturbMode = checked; settings.save(); }
                Accessible.name: qsTr("Show critical notifications in Do Not Disturb")
            }
        }
        SettingRow {
            label: qsTr("Play sounds")
            QQC2.Switch {
                checked: !settings.notificationSoundsInhibited
                onToggled: { settings.notificationSoundsInhibited = !checked; settings.save(); }
                Accessible.name: qsTr("Play notification sounds")
            }
        }
    }

    DetailLink {
        text: qsTr("Choose what each app can do")
        page: "kcm_notifications"
    }
}
