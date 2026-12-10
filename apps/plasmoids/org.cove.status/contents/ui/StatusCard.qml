// The status card. Main page: quick toggles in two columns, then brightness and volume, the power
// mode, and the battery with a Settings button at the bottom. The network and sound tiles open a
// page of their own (Wi-Fi networks with an inline password field; sound outputs). The card is
// always exactly as tall as the page it shows.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import org.kde.kcmutils as KCM
import org.kde.plasma.private.volume
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.plasma.private.brightnesscontrolplugin
import org.kde.plasma.private.battery
import org.kde.plasma.workspace.components as WorkspaceComponents
import "CoveTokens.js" as T

Item {
    id: card

    required property var applet
    readonly property var tk: T.status

    // "main", "network" or "sound"
    property string page: "main"
    readonly property Item shownPage: page === "network" ? networkPage : page === "sound" ? soundPage : mainPage

    readonly property int cardHeight: Math.ceil(shownPage.implicitHeight)
    Layout.minimumWidth: tk.width
    Layout.maximumWidth: tk.width
    Layout.preferredWidth: tk.width
    Layout.minimumHeight: cardHeight
    Layout.maximumHeight: cardHeight
    Layout.preferredHeight: cardHeight

    Connections {
        target: card.applet
        function onExpandedChanged() {
            if (!card.applet.expanded)
                card.page = "main";
        }
    }

    // Cove Settings has its own pages for these; anything else opens KDE's page.
    readonly property var settingsPages: ({
        "": "",
        "kcm_bluetooth": "bluetooth",
        "kcm_networkmanagement": "wifi",
        "kcm_pulseaudio": "sound"
    })
    function openSettings(module) {
        if (module in settingsPages) {
            // Opened as a link so Plasma launches it through KIO, which lets the window come
            // forward when Settings is already open.
            Qt.openUrlExternally("cove-settings:" + settingsPages[module]);
        } else {
            KCM.KCMLauncher.openSystemSettings(module);
        }
        applet.expanded = false;
    }


    // The network list is only built while its page is open (it scans and polls).
    property PlasmaNM.NetworkModel networkModel: null
    Component {
        id: networkModelComponent
        PlasmaNM.NetworkModel {}
    }
    onPageChanged: {
        if (page === "network" && !networkModel) {
            networkModel = networkModelComponent.createObject(card);
        }
        if (page === "network" && applet.wifiOn)
            applet.nmHandler.requestScan();
    }
    Timer {
        interval: 10000
        repeat: true
        running: card.page === "network" && card.applet.expanded && card.applet.wifiOn
        onTriggered: card.applet.nmHandler.requestScan()
    }

    // ------------------------------------------------------------------ main page
    ColumnLayout {
        id: mainPage
        anchors { left: parent.left; right: parent.right; top: parent.top }
        visible: card.page === "main"
        spacing: card.tk.gap

        GridLayout {
            id: tiles
            Layout.fillWidth: true
            columns: 2
            columnSpacing: card.tk.gap
            rowSpacing: card.tk.gap

            // An odd tile out spans both columns, so the grid never has a hole.
            readonly property int shown: (netTile.visible ? 1 : 0) + (btTile.visible ? 1 : 0) + 2

            Tile {
                id: netTile
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                readonly property bool wifi: card.applet.availableDevices.wirelessDeviceAvailable
                text: wifi ? i18n("Wi-Fi") : i18n("Network")
                // With Wi-Fi hardware the tile is about Wi-Fi only: a cable in use doesn't show here
                // (it's in the bar icon and on the networks page).
                iconName: !wifi || card.applet.onWifi ? card.applet.networkIcon
                        : card.applet.wifiOn ? "network-wireless-disconnected-symbolic"
                        : "network-wireless-offline-symbolic"
                on: wifi ? card.applet.wifiOn : card.applet.networkName.length > 0
                subtitle: !wifi ? (card.applet.networkName || i18n("Not connected"))
                        : !card.applet.wifiOn ? i18n("Off")
                        : card.applet.onWifi ? card.applet.networkName
                        : i18n("On")
                hasDetails: true
                detailsText: i18n("Networks")
                onClicked: {
                    if (wifi && card.applet.wifiAvailable)
                        card.applet.nmHandler.enableWireless(!card.applet.wifiOn);
                    else
                        card.page = "network";
                }
                onDetails: card.page = "network"
            }

            Tile {
                id: btTile
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                visible: card.applet.btAvailable
                text: i18n("Bluetooth")
                iconName: card.applet.btOn ? "network-bluetooth-symbolic" : "network-bluetooth-inactive-symbolic"
                on: card.applet.btOn
                subtitle: {
                    if (!card.applet.btOn)
                        return i18n("Off");
                    const connected = card.applet.btConnected;
                    return connected.length === 1 ? connected[0].name
                         : connected.length > 1 ? i18np("%1 device", "%1 devices", connected.length)
                         : i18n("On");
                }
                hasDetails: true
                detailsText: i18n("Bluetooth settings")
                onClicked: card.applet.setBluetooth(!card.applet.btOn)
                onDetails: card.openSettings("kcm_bluetooth")
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                text: i18n("Do Not Disturb")
                iconName: card.applet.dndOn ? "notifications-disabled-symbolic" : "notifications-symbolic"
                on: card.applet.dndOn
                subtitle: card.applet.dndOn ? i18n("On") : i18n("Off")
                onClicked: card.applet.setDnd(!card.applet.dndOn)
            }

            Tile {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.columnSpan: tiles.shown % 2 === 1 ? 2 : 1
                text: i18n("Dark Mode")
                iconName: "weather-clear-night-symbolic"
                on: card.applet.darkMode
                subtitle: card.applet.darkMode ? i18n("On") : i18n("Off")
                onClicked: card.applet.setDarkMode(!card.applet.darkMode)
            }
        }

        // Brightness and volume, on one soft group.
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: sliders.implicitHeight + 2 * card.tk.padding
            radius: T.radius.card
            color: Qt.alpha(Kirigami.Theme.textColor, card.tk.groupAlpha)

            ColumnLayout {
                id: sliders
                anchors.fill: parent
                anchors.margins: card.tk.padding
                spacing: card.tk.gap

                Repeater {
                    model: card.applet.brightness.isBrightnessAvailable ? card.applet.brightness.displays : null
                    delegate: ColumnLayout {
                        id: display
                        required property string displayName
                        required property string label
                        required property int brightness
                        required property int maxBrightness
                        Layout.fillWidth: true
                        spacing: 4

                        PC3.Label {
                            text: display.label
                            visible: card.applet.brightness.displays.rowCount() > 1
                            opacity: 0.65
                            font: Kirigami.Theme.smallFont
                        }
                        CoveSlider {
                            Layout.fillWidth: true
                            iconName: "brightness-high-symbolic"
                            from: 0
                            to: display.maxBrightness
                            stepSize: Math.max(1, display.maxBrightness / 100)
                            value: display.brightness
                            onMoved: card.applet.brightness.setBrightness(display.displayName, value)
                            Accessible.name: i18n("Brightness")
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    CoveSlider {
                        Layout.fillWidth: true
                        enabled: card.applet.hasSink
                        iconName: card.applet.volumeIcon
                        dimmed: card.applet.muted
                        value: card.applet.volumePercent
                        onMoved: card.applet.setVolume(value)
                        onIconClicked: card.applet.toggleMute()
                        Accessible.name: i18n("Volume")
                    }
                    RoundButton {
                        size: 26
                        iconName: "go-next-symbolic"
                        text: i18n("Sound output")
                        onClicked: card.page = "sound"
                    }
                }
            }
        }

        // Power mode, when the system offers more than one.
        Rectangle {
            Layout.fillWidth: true
            visible: card.applet.powerProfiles.isPowerProfileDaemonInstalled
                     && card.applet.powerProfiles.profiles.length > 1
            implicitHeight: 36
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, card.tk.groupAlpha)

            RowLayout {
                anchors.fill: parent
                anchors.margins: 3
                spacing: 3

                Repeater {
                    model: card.applet.powerProfiles.profiles
                    delegate: PC3.AbstractButton {
                        id: profile
                        required property string modelData
                        readonly property bool current: card.applet.powerProfiles.activeProfile === modelData
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        hoverEnabled: true
                        text: modelData === "power-saver" ? i18n("Power Saver")
                            : modelData === "performance" ? i18n("Performance") : i18n("Balanced")
                        onClicked: card.applet.powerProfiles.setProfile(modelData)
                        background: Rectangle {
                            radius: height / 2
                            color: profile.current ? Kirigami.Theme.highlightColor
                                 : Qt.alpha(Kirigami.Theme.textColor, profile.hovered ? card.tk.hoverAlpha : 0)
                            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                        }
                        contentItem: PC3.Label {
                            text: profile.text
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            font: Kirigami.Theme.smallFont
                            color: profile.current ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }

        // Battery (laptops) on the left, Settings on the right.
        RowLayout {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            spacing: 8

            WorkspaceComponents.BatteryIcon {
                Layout.preferredWidth: Kirigami.Units.iconSizes.small
                Layout.preferredHeight: Kirigami.Units.iconSizes.small
                visible: card.applet.hasBattery
                hasBattery: true
                percent: card.applet.battery.percent
                pluggedIn: card.applet.battery.pluggedIn
                batteryType: "Battery"
                preferSymbolic: true
            }
            PC3.Label {
                Layout.fillWidth: true
                visible: card.applet.hasBattery
                elide: Text.ElideRight
                textFormat: Text.PlainText
                text: {
                    const b = card.applet.battery;
                    const pct = i18n("%1%", b.percent);
                    if (b.state === BatteryControlModel.FullyCharged)
                        return i18n("%1 · Fully charged", pct);
                    if (b.state === BatteryControlModel.Charging)
                        return i18n("%1 · Charging", pct);
                    if (b.pluggedIn)
                        return i18n("%1 · Plugged in", pct);
                    const min = Math.round(b.smoothedRemainingMsec / 60000);
                    if (min > 0)
                        return min >= 60 ? i18n("%1 · %2 h %3 min left", pct, Math.floor(min / 60), min % 60)
                                         : i18n("%1 · %2 min left", pct, min);
                    return pct;
                }
            }
            Item {
                Layout.fillWidth: true
                visible: !card.applet.hasBattery
            }
            RoundButton {
                iconName: "configure-symbolic"
                text: i18n("Settings")
                onClicked: card.openSettings("")
            }
        }
    }

    // ------------------------------------------------------------------ shared page header
    component PageHeader: RowLayout {
        id: header
        property string title
        default property alias extra: extraSlot.data
        Layout.fillWidth: true
        spacing: 6

        RoundButton {
            iconName: "go-previous-symbolic"
            text: i18n("Back")
            onClicked: card.page = "main"
        }
        PC3.Label {
            Layout.fillWidth: true
            text: header.title
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }
        RowLayout {
            id: extraSlot
            spacing: 6
        }
    }

    component FooterLink: PC3.AbstractButton {
        id: link
        Layout.alignment: Qt.AlignLeft
        hoverEnabled: true
        implicitHeight: 28
        implicitWidth: linkLabel.implicitWidth + 20
        background: Rectangle {
            radius: height / 2
            color: Qt.alpha(Kirigami.Theme.textColor, link.pressed ? card.tk.pressAlpha : link.hovered ? card.tk.hoverAlpha : 0)
        }
        contentItem: PC3.Label {
            id: linkLabel
            text: link.text
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    // ------------------------------------------------------------------ network page
    ColumnLayout {
        id: networkPage
        anchors { left: parent.left; right: parent.right; top: parent.top }
        visible: card.page === "network"
        spacing: card.tk.gap

        PageHeader {
            title: i18n("Network")
            PC3.Switch {
                visible: card.applet.availableDevices.wirelessDeviceAvailable
                enabled: card.applet.wifiAvailable
                checked: card.applet.wifiOn
                onToggled: card.applet.nmHandler.enableWireless(checked)
                Accessible.name: i18n("Wi-Fi")
            }
        }

        ListView {
            id: networkList
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, card.tk.listMaxHeight)
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            model: PlasmaNM.AppletProxyModel {
                sourceModel: card.networkModel
            }
            // Which row is asking for a password (index), or -1.
            property int askingFor: -1

            delegate: ColumnLayout {
                id: net
                required property int index
                required property var model
                width: ListView.view.width
                spacing: 4

                readonly property bool active: model.ConnectionState === PlasmaNM.Enums.Activated
                readonly property bool activating: model.ConnectionState === PlasmaNM.Enums.Activating
                readonly property bool staticPassword: model.SecurityType === PlasmaNM.Enums.StaticWep
                    || model.SecurityType === PlasmaNM.Enums.WpaPsk
                    || model.SecurityType === PlasmaNM.Enums.Wpa2Psk
                    || model.SecurityType === PlasmaNM.Enums.SAE
                readonly property bool needsPassword: !model.Uuid && model.Type === PlasmaNM.Enums.Wireless && staticPassword
                readonly property bool asking: networkList.askingFor === index

                function toggle() {
                    if (model.ConnectionState !== PlasmaNM.Enums.Deactivated) {
                        card.applet.nmHandler.deactivateConnection(model.ConnectionPath, model.DevicePath);
                    } else if (model.Uuid) {
                        card.applet.nmHandler.activateConnection(model.ConnectionPath, model.DevicePath, model.SpecificPath);
                    } else if (needsPassword) {
                        networkList.askingFor = asking ? -1 : index;
                    } else {
                        card.applet.nmHandler.addAndActivateConnection(model.DevicePath, model.SpecificPath);
                    }
                }
                function connectWithPassword() {
                    if (password.text.length === 0)
                        return;
                    card.applet.nmHandler.addAndActivateConnection(model.DevicePath, model.SpecificPath, password.text);
                    password.text = "";
                    networkList.askingFor = -1;
                }

                ListRow {
                    Layout.fillWidth: true
                    text: net.model.ItemUniqueName
                    iconName: net.model.ConnectionIcon
                    current: net.active
                    busy: net.activating
                    subtitle: net.active ? i18n("Connected")
                            : net.activating ? i18n("Connecting…")
                            : net.model.Uuid ? i18n("Saved")
                            : net.model.SecurityType > 0 ? i18n("Secured") : i18n("Open")
                    onClicked: net.toggle()
                    trailing: [
                        PC3.Label {
                            visible: net.active
                            text: i18n("Disconnect")
                            opacity: 0.7
                            font: Kirigami.Theme.smallFont
                        }
                    ]
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 6
                    Layout.rightMargin: 4
                    Layout.bottomMargin: 6
                    visible: net.asking
                    spacing: 6

                    PC3.TextField {
                        id: password
                        Layout.fillWidth: true
                        echoMode: TextInput.Password
                        placeholderText: i18n("Password")
                        onAccepted: net.connectWithPassword()
                        onVisibleChanged: if (visible) forceActiveFocus()
                    }
                    PC3.Button {
                        text: i18n("Join")
                        enabled: password.text.length >= 8 || net.model.SecurityType === PlasmaNM.Enums.StaticWep
                        onClicked: net.connectWithPassword()
                    }
                }
            }
        }

        PC3.Label {
            Layout.fillWidth: true
            Layout.margins: 8
            visible: networkList.count === 0
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.65
            wrapMode: Text.WordWrap
            text: card.applet.availableDevices.wirelessDeviceAvailable && !card.applet.wifiOn
                  ? i18n("Wi-Fi is off") : i18n("Looking for networks…")
        }

        FooterLink {
            text: i18n("Network Settings…")
            onClicked: card.openSettings("kcm_networkmanagement")
        }
    }

    // ------------------------------------------------------------------ sound page
    ColumnLayout {
        id: soundPage
        anchors { left: parent.left; right: parent.right; top: parent.top }
        visible: card.page === "sound"
        spacing: card.tk.gap

        PageHeader {
            title: i18n("Sound Output")
        }

        ListView {
            id: sinkList
            Layout.fillWidth: true
            implicitHeight: Math.min(contentHeight, card.tk.listMaxHeight)
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            model: card.applet.sinks

            delegate: ListRow {
                id: sinkRow
                required property var model
                width: ListView.view.width
                readonly property var device: model.PulseObject
                text: device ? (device.description || device.name) : ""
                iconName: device && device.iconName ? device.iconName : "audio-speakers-symbolic"
                current: device ? device.default : false
                subtitle: current ? i18n("In use") : ""
                onClicked: if (device) device.default = true
                trailing: [
                    Kirigami.Icon {
                        visible: sinkRow.current
                        implicitWidth: Kirigami.Units.iconSizes.small
                        implicitHeight: implicitWidth
                        source: "checkmark-symbolic"
                    }
                ]
            }
        }

        PC3.Label {
            Layout.fillWidth: true
            Layout.margins: 8
            visible: sinkList.count === 0
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.65
            text: i18n("No sound output found")
        }

        FooterLink {
            text: i18n("Sound Settings…")
            onClicked: card.openSettings("kcm_pulseaudio")
        }
    }
}
