// Power & Battery: charge, the power mode, and KDE's page for sleep and screen timings.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.battery
import org.kde.plasma.private.batterymonitor

SettingsPage {
    id: page
    title: qsTr("Power & Battery")
    subtitle: battery.hasInternalBatteries
              ? (battery.pluggedIn ? qsTr("%1% · Plugged in").arg(battery.percent) : qsTr("%1% · On battery").arg(battery.percent))
              : qsTr("Power mode, sleep and screen timings.")
    iconName: "battery-full-symbolic"
    tint: "Green"

    BatteryControlModel { id: battery }
    PowerProfilesControl { id: profiles }

    readonly property var profileNames: ({
        "power-saver": qsTr("Power Saver"),
        "balanced": qsTr("Balanced"),
        "performance": qsTr("Performance")
    })

    Section {
        heading: qsTr("Battery")
        visible: battery.hasInternalBatteries
        SettingRow {
            label: battery.pluggedIn ? qsTr("Plugged in") : qsTr("On battery")
            QQC2.ProgressBar {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: 0; to: 100
                value: battery.percent
            }
            QQC2.Label {
                Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
                horizontalAlignment: Text.AlignRight
                text: qsTr("%1%").arg(battery.percent)
            }
        }
    }

    Section {
        heading: qsTr("Power mode")
        visible: profiles.isPowerProfileDaemonInstalled && profiles.profiles.length > 1
        description: qsTr("Power Saver makes the battery last longer; Performance makes the computer faster but warmer.")
        SettingRow {
            label: qsTr("Mode")
            Segmented {
                options: profiles.profiles.map(p => page.profileNames[p] || p)
                values: profiles.profiles
                current: profiles.activeProfile
                onPicked: (value) => profiles.setProfile(value)
            }
        }
    }

    DetailLink {
        text: qsTr("Sleep, screen dimming and lid settings")
        page: "kcm_powerdevilprofilesconfig"
    }
}
