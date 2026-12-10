// Mouse & Trackpad: speed, scrolling direction, tap to click and the primary button. Changes go
// to every mouse (or every trackpad) at once, through KWin, which also saves them.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: qsTr("Mouse & Trackpad")
    subtitle: qsTr("Pointer speed, scrolling and clicking.")
    iconName: "input-mouse-symbolic"
    tint: "Graphite"

    readonly property var mice: system.pointers.filter(d => !d.touchpad)
    readonly property var trackpads: system.pointers.filter(d => d.touchpad)
    Component.onCompleted: system.reloadDevices()

    function setAll(devices, property, value) {
        for (const d of devices)
            system.setDeviceProperty(d.sysName, property, value);
    }

    // The same rows for mice and trackpads; `devices` is one kind.
    component PointerSection: Section {
        id: ps
        property var devices: []
        readonly property var first: devices.length > 0 ? devices[0] : ({})
        visible: devices.length > 0

        SettingRow {
            label: qsTr("Pointer speed")
            visible: !!ps.first.supportsPointerAcceleration
            QQC2.Label { text: qsTr("Slow"); opacity: 0.6; font: Kirigami.Theme.smallFont }
            QQC2.Slider {
                Layout.preferredWidth: Kirigami.Units.gridUnit * 12
                from: -1; to: 1
                value: ps.first.pointerAcceleration || 0
                onMoved: page.setAll(ps.devices, "pointerAcceleration", Math.round(value * 20) / 20)
                Accessible.name: qsTr("Pointer speed")
            }
            QQC2.Label { text: qsTr("Fast"); opacity: 0.6; font: Kirigami.Theme.smallFont }
        }
        SettingRow {
            label: qsTr("Natural scrolling")
            hint: qsTr("Content moves the way your fingers do, like on a phone.")
            visible: !!ps.first.supportsNaturalScroll
            QQC2.Switch {
                checked: !!ps.first.naturalScroll
                onToggled: page.setAll(ps.devices, "naturalScroll", checked)
                Accessible.name: qsTr("Natural scrolling")
            }
        }
        SettingRow {
            label: qsTr("Tap to click")
            hint: qsTr("A light tap counts as a click.")
            visible: (ps.first.tapFingerCount || 0) > 0
            QQC2.Switch {
                checked: !!ps.first.tapToClick
                onToggled: page.setAll(ps.devices, "tapToClick", checked)
                Accessible.name: qsTr("Tap to click")
            }
        }
        SettingRow {
            label: qsTr("Ignore while typing")
            hint: qsTr("Stops the palm from moving the pointer.")
            visible: !!ps.first.supportsDisableWhileTyping
            QQC2.Switch {
                checked: !!ps.first.disableWhileTyping
                onToggled: page.setAll(ps.devices, "disableWhileTyping", checked)
                Accessible.name: qsTr("Ignore the trackpad while typing")
            }
        }
        SettingRow {
            label: qsTr("Primary button")
            visible: !!ps.first.supportsLeftHanded
            Segmented {
                options: [qsTr("Left"), qsTr("Right")]
                values: ["left", "right"]
                current: ps.first.leftHanded ? "right" : "left"
                onPicked: (value) => page.setAll(ps.devices, "leftHanded", value === "right")
            }
        }
    }

    PointerSection { heading: qsTr("Mouse"); devices: page.mice }
    PointerSection { heading: qsTr("Trackpad"); devices: page.trackpads }

    QQC2.Label {
        Layout.fillWidth: true
        visible: system.pointers.length === 0
        horizontalAlignment: Text.AlignHCenter
        opacity: 0.6
        text: qsTr("No mouse or trackpad found")
    }

    RowLayout {
        Layout.fillWidth: true
        DetailLink { text: qsTr("More mouse settings"); page: "kcm_mouse" }
        Item { Layout.fillWidth: true }
        DetailLink { text: qsTr("More trackpad settings"); page: "kcm_touchpad"; visible: page.trackpads.length > 0 }
    }
}
