// Wi-Fi & Network: the Wi-Fi switch, airplane mode and the networks in range, through the same
// Plasma module as the status menu.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.networkmanagement as PlasmaNM

SettingsPage {
    id: page
    title: qsTr("Wi-Fi & Network")
    subtitle: status.activeConnections.length > 0 ? connectedName : qsTr("Not connected")
    iconName: "network-wireless-symbolic"
    tint: "Blue"

    PlasmaNM.NetworkStatus { id: status }
    PlasmaNM.EnabledConnections { id: radios }
    PlasmaNM.AvailableDevices { id: devices }
    PlasmaNM.Handler { id: handler }
    PlasmaNM.NetworkModel { id: networks }

    readonly property bool airplane: PlasmaNM.Configuration.airplaneModeEnabled
    readonly property bool wifiOn: radios.wirelessEnabled && radios.wirelessHwEnabled && !airplane
    // "Connected to Home Wi-Fi": the first line of what Plasma reports.
    readonly property string connectedName: {
        const first = (status.activeConnections || "").split("\n")[0] || "";
        const at = first.indexOf(":");
        return qsTr("Connected to %1").arg(at > 0 ? first.substring(0, at).trim() : first.trim());
    }
    property int askingFor: -1

    Timer {
        interval: 10000
        repeat: true
        triggeredOnStart: true
        running: page.wifiOn && page.visible
        onTriggered: handler.requestScan()
    }

    Section {
        SettingRow {
            label: qsTr("Wi-Fi")
            hint: !devices.wirelessDeviceAvailable ? qsTr("No Wi-Fi hardware found.")
                : !radios.wirelessHwEnabled ? qsTr("Wi-Fi is turned off by a switch on this computer.") : ""
            QQC2.Switch {
                enabled: devices.wirelessDeviceAvailable && radios.wirelessHwEnabled && !page.airplane
                checked: page.wifiOn
                onToggled: handler.enableWireless(checked)
                Accessible.name: qsTr("Wi-Fi")
            }
        }
        SettingRow {
            label: qsTr("Airplane mode")
            hint: qsTr("Turns off Wi-Fi, Bluetooth and mobile data.")
            QQC2.Switch {
                checked: page.airplane
                onToggled: {
                    handler.enableAirplaneMode(checked);
                    PlasmaNM.Configuration.airplaneModeEnabled = checked;
                }
                Accessible.name: qsTr("Airplane mode")
            }
        }
    }

    Section {
        heading: qsTr("Networks")
        Repeater {
            id: list
            model: PlasmaNM.AppletProxyModel { sourceModel: networks }
            ColumnLayout {
                id: net
                required property int index
                required property var model
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing

                readonly property bool active: model.ConnectionState === PlasmaNM.Enums.Activated
                readonly property bool activating: model.ConnectionState === PlasmaNM.Enums.Activating
                readonly property bool staticPassword: model.SecurityType === PlasmaNM.Enums.StaticWep
                    || model.SecurityType === PlasmaNM.Enums.WpaPsk
                    || model.SecurityType === PlasmaNM.Enums.Wpa2Psk
                    || model.SecurityType === PlasmaNM.Enums.SAE
                readonly property bool needsPassword: !model.Uuid && model.Type === PlasmaNM.Enums.Wireless && staticPassword
                readonly property bool asking: page.askingFor === index

                function toggle() {
                    if (model.ConnectionState !== PlasmaNM.Enums.Deactivated)
                        handler.deactivateConnection(model.ConnectionPath, model.DevicePath);
                    else if (model.Uuid)
                        handler.activateConnection(model.ConnectionPath, model.DevicePath, model.SpecificPath);
                    else if (needsPassword)
                        page.askingFor = asking ? -1 : index;
                    else
                        handler.addAndActivateConnection(model.DevicePath, model.SpecificPath);
                }
                function join() {
                    if (password.text.length === 0)
                        return;
                    handler.addAndActivateConnection(model.DevicePath, model.SpecificPath, password.text);
                    password.text = "";
                    page.askingFor = -1;
                }

                ListItem {
                    text: net.model.ItemUniqueName
                    iconName: net.model.ConnectionIcon
                    current: net.active
                    busy: net.activating
                    subtitle: net.active ? qsTr("Connected")
                            : net.activating ? qsTr("Connecting…")
                            : net.model.Uuid ? qsTr("Saved")
                            : net.model.SecurityType > 0 ? qsTr("Secured") : qsTr("Open")
                    onClicked: net.toggle()
                    QQC2.Label {
                        visible: net.active
                        text: qsTr("Disconnect")
                        opacity: 0.7
                        font: Kirigami.Theme.smallFont
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: Kirigami.Units.iconSizes.smallMedium + Kirigami.Units.largeSpacing
                    visible: net.asking
                    QQC2.TextField {
                        id: password
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        placeholderText: qsTr("Password")
                        onAccepted: net.join()
                        onVisibleChanged: if (visible) forceActiveFocus()
                    }
                    QQC2.Button {
                        text: qsTr("Join")
                        enabled: password.text.length >= 8 || net.model.SecurityType === PlasmaNM.Enums.StaticWep
                        onClicked: net.join()
                    }
                }
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: list.count === 0
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.6
            text: devices.wirelessDeviceAvailable && !page.wifiOn ? qsTr("Wi-Fi is off") : qsTr("Looking for networks…")
        }
    }

    Section {
        heading: qsTr("Remote Login")
        description: qsTr("Lets you sign in to this computer from another one on your network, over SSH, with your Cove password.")
        SettingRow {
            label: qsTr("Remote Login")
            hint: maintenance.remoteLogin
                  ? (maintenance.remoteAddress.length > 0 ? qsTr("On · ssh %1").arg(maintenance.remoteAddress) : qsTr("On"))
                  : qsTr("Off")
            QQC2.Switch {
                checked: maintenance.remoteLogin
                enabled: !maintenance.busy
                onToggled: {
                    maintenance.setRemoteLogin(checked);
                    checked = Qt.binding(() => maintenance.remoteLogin);
                }
            }
        }
    }

    DetailLink {
        text: qsTr("VPN, hotspot and advanced network settings")
        page: "kcm_networkmanagement"
    }
}
