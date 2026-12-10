// Displays: brightness, Night Light, and KDE's page for resolution, scale and arrangement.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.brightnesscontrolplugin

SettingsPage {
    id: page
    title: qsTr("Displays")
    subtitle: qsTr("Brightness, Night Light, resolution and scale.")
    iconName: "monitor-symbolic"
    tint: "Indigo"

    ScreenBrightnessControl { id: brightness }

    Section {
        heading: qsTr("Brightness")
        visible: brightness.isBrightnessAvailable
        Repeater {
            model: brightness.isBrightnessAvailable ? brightness.displays : null
            SettingRow {
                id: display
                required property var model
                label: brightness.displays.rowCount() > 1 ? model.label : qsTr("Brightness")
                Kirigami.Icon {
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: implicitWidth
                    source: "brightness-low-symbolic"
                    opacity: 0.6
                }
                QQC2.Slider {
                    Layout.preferredWidth: Kirigami.Units.gridUnit * 14
                    from: 1; to: display.model.maxBrightness
                    value: display.model.brightness
                    onMoved: brightness.setBrightness(display.model.displayName, value)
                    Accessible.name: qsTr("Brightness")
                }
                Kirigami.Icon {
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: implicitWidth
                    source: "brightness-high-symbolic"
                    opacity: 0.6
                }
            }
        }
    }

    Section {
        heading: qsTr("Night Light")
        description: qsTr("Warmer colours in the evening are easier on the eyes. Night Light follows sunset and sunrise.")
        SettingRow {
            label: qsTr("Night Light")
            QQC2.Switch {
                checked: system.nightLight
                onToggled: system.setNightLight(checked)
                Accessible.name: qsTr("Night Light")
            }
        }
        SettingRow {
            label: qsTr("Warmth")
            enabled: system.nightLight
            QQC2.Label { text: qsTr("Less"); opacity: 0.6; font: Kirigami.Theme.smallFont }
            QQC2.Slider {
                id: warmth
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                // Lower colour temperature is warmer, so the slider runs backwards.
                from: 5500; to: 2500
                value: system.nightTemperature
                onMoved: warmthTimer.restart()
                Accessible.name: qsTr("Night Light warmth")
                Timer { id: warmthTimer; interval: 250; onTriggered: system.setNightTemperature(Math.round(warmth.value / 100) * 100) }
            }
            QQC2.Label { text: qsTr("More"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
    }

    Section {
        heading: qsTr("Resolution and arrangement")
        ListItem {
            text: qsTr("Resolution, scale, refresh rate and layout")
            subtitle: qsTr("Opens the display arrangement window")
            iconName: "preferences-desktop-display-randr-symbolic"
            onClicked: system.openPage("kcm_kscreen")
            Kirigami.Icon {
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: "go-next-symbolic"
                opacity: 0.6
            }
        }
    }

    DetailLink {
        text: qsTr("More Night Light options")
        page: "kcm_nightlight"
    }
}
