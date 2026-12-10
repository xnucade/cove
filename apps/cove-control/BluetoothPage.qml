// Bluetooth: on or off, and the devices this computer knows.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.bluezqt as BluezQt

SettingsPage {
    id: page
    title: qsTr("Bluetooth")
    subtitle: !available ? qsTr("No Bluetooth hardware found")
            : !on ? qsTr("Off")
            : BluezQt.Manager.connectedDevices.length > 0 ? qsTr("%n device(s) connected", "", BluezQt.Manager.connectedDevices.length)
            : qsTr("On")
    iconName: "network-bluetooth-symbolic"
    tint: "Blue"

    readonly property bool available: BluezQt.Manager.bluetoothBlocked || BluezQt.Manager.adapters.length > 0
    readonly property bool on: BluezQt.Manager.bluetoothOperational
    readonly property bool hasPaired: {
        for (let i = 0; i < list.count; ++i) {
            const item = list.itemAt(i);
            if (item && item.model.Paired)
                return true;
        }
        return false;
    }
    function setOn(value) {
        BluezQt.Manager.bluetoothBlocked = !value;
        BluezQt.Manager.adapters.forEach(adapter => { adapter.powered = value; });
    }

    Section {
        SettingRow {
            label: qsTr("Bluetooth")
            QQC2.Switch {
                enabled: page.available
                checked: page.on
                onToggled: page.setOn(checked)
                Accessible.name: qsTr("Bluetooth")
            }
        }
    }

    Section {
        heading: qsTr("My devices")
        visible: page.on
        Repeater {
            id: list
            model: BluezQt.DevicesModel {}
            ListItem {
                id: dev
                required property var model
                readonly property var device: model.Device
                property bool connecting: false
                visible: model.Paired
                text: model.Name
                iconName: model.Icon || "preferences-system-bluetooth"
                current: model.Connected
                busy: connecting
                subtitle: model.Connected ? qsTr("Connected") : qsTr("Not connected")
                onClicked: {
                    if (model.Connected) {
                        device.disconnectFromDevice();
                    } else {
                        dev.connecting = true;
                        const call = device.connectToDevice();
                        if (call)
                            call.finished.connect(() => { dev.connecting = false; });
                        else
                            dev.connecting = false;
                    }
                }
                QQC2.Label {
                    text: dev.model.Connected ? qsTr("Disconnect") : qsTr("Connect")
                    opacity: 0.7
                    font: Kirigami.Theme.smallFont
                }
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: !page.hasPaired
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.6
            text: qsTr("No devices yet")
        }
        QQC2.Button {
            Layout.alignment: Qt.AlignRight
            text: qsTr("Add Device…")
            icon.name: "list-add"
            onClicked: system.hasProgram("bluedevil-wizard") ? system.launch("bluedevil-wizard", []) : system.openPage("kcm_bluetooth")
        }
    }

    DetailLink {
        text: qsTr("More Bluetooth settings")
        page: "kcm_bluetooth"
    }
}
