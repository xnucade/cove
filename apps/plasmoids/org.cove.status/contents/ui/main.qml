// Cove status menu: the network, sound and battery icons at the right of the top bar, and one card
// for what they control. The card holds quick toggles (Wi-Fi, Bluetooth, Do Not Disturb, dark
// mode), brightness and volume sliders, the battery and power mode, and pages for Wi-Fi networks
// and the sound output. It replaces the tray's own network, sound, Bluetooth, brightness and
// battery items, so the tray only keeps app icons, notifications and devices.
// Everything is read from and written through the same Plasma modules the stock widgets use.
// Sizes and alphas: the status group in design/tokens.json (CoveTokens.js).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.volume
import org.kde.plasma.networkmanagement as PlasmaNM
import org.kde.bluezqt as BluezQt
import org.kde.notificationmanager as NotificationManager
import org.kde.plasma.private.battery
import org.kde.plasma.private.batterymonitor
import org.kde.plasma.private.brightnesscontrolplugin
import org.kde.plasma.workspace.components as WorkspaceComponents
import org.kde.plasma.plasma5support as P5Support
import "CoveTokens.js" as T

PlasmoidItem {
    id: root

    readonly property var tk: T.status

    // ---- Sound
    readonly property var sink: PreferredDevice.sink
    readonly property bool hasSink: sink !== null && sink.name !== "auto_null"
    readonly property int volumePercent: hasSink ? Math.round(sink.volume / PulseAudio.NormalVolume * 100) : 0
    readonly property bool muted: !hasSink || sink.muted
    readonly property string volumeIcon: AudioIcon.forVolume(volumePercent, muted, "audio-volume")
    readonly property PulseObjectFilterModel sinks: PulseObjectFilterModel {
        filterOutInactiveDevices: true
        filterVirtualDevices: true
        sourceModel: SinkModel {}
    }
    function setVolume(percent) {
        if (!hasSink)
            return;
        sink.volume = Math.max(0, Math.min(100, percent)) / 100 * PulseAudio.NormalVolume;
        if (sink.muted && percent > 0)
            sink.muted = false;
    }
    function toggleMute() {
        if (hasSink)
            sink.muted = !sink.muted;
    }

    // ---- Network
    readonly property PlasmaNM.NetworkStatus networkStatus: PlasmaNM.NetworkStatus {}
    readonly property PlasmaNM.ConnectionIcon connectionIcon: PlasmaNM.ConnectionIcon {
        connectivity: root.networkStatus.connectivity
    }
    readonly property PlasmaNM.EnabledConnections enabledConnections: PlasmaNM.EnabledConnections {}
    readonly property PlasmaNM.AvailableDevices availableDevices: PlasmaNM.AvailableDevices {}
    readonly property PlasmaNM.Handler nmHandler: PlasmaNM.Handler {}
    readonly property string networkIcon: connectionIcon.connectionIcon + "-symbolic"
    readonly property bool wifiAvailable: availableDevices.wirelessDeviceAvailable
                                          && enabledConnections.wirelessHwEnabled
                                          && !PlasmaNM.Configuration.airplaneModeEnabled
    readonly property bool wifiOn: wifiAvailable && enabledConnections.wirelessEnabled
    // True while the main connection is a Wi-Fi one (rather than a cable or a VPN over a cable).
    readonly property bool onWifi: connectionIcon.connectionIcon.startsWith("network-wireless")
    // "Home Wi-Fi" or "Wired connection 1"; the first line of what Plasma reports.
    readonly property string networkName: {
        const lines = (networkStatus.activeConnections || "").split("\n");
        const first = lines.length > 0 ? lines[0] : "";
        const at = first.indexOf(":");
        return at > 0 ? first.substring(0, at).trim() : first.trim();
    }

    // ---- Bluetooth
    readonly property bool btAvailable: BluezQt.Manager.bluetoothBlocked || BluezQt.Manager.adapters.length > 0
    readonly property bool btOn: BluezQt.Manager.bluetoothOperational
    readonly property var btConnected: BluezQt.Manager.connectedDevices
    function setBluetooth(on) {
        BluezQt.Manager.bluetoothBlocked = !on;
        BluezQt.Manager.adapters.forEach(adapter => { adapter.powered = on; });
    }

    // ---- Do Not Disturb (the notifications widget picks the change up from the shared settings)
    readonly property NotificationManager.Settings notificationSettings: NotificationManager.Settings {
        live: true
    }
    readonly property bool dndOn: {
        const until = notificationSettings.notificationsInhibitedUntil;
        return (until instanceof Date && !isNaN(until.getTime()) && until > new Date())
            || notificationSettings.notificationsInhibitedByApplication;
    }
    function setDnd(on) {
        if (on) {
            // "In a year" means "until turned off", as Plasma's own toggle does it.
            const until = new Date();
            until.setFullYear(until.getFullYear() + 1);
            notificationSettings.notificationsInhibitedUntil = until;
        } else {
            notificationSettings.notificationsInhibitedUntil = undefined;
            notificationSettings.revokeApplicationInhibitions();
        }
        notificationSettings.save();
    }

    // ---- Dark mode. Switches the global theme the way Cove Appearance does: Plasma's light/dark
    // pair (Cove's own packages), then a custom accent put back, since applying a global theme
    // re-applies its colour scheme and would drop it.
    readonly property bool darkMode: DarkModeControl.darkMode
    function setDarkMode(on) {
        let pkg = on ? DarkModeControl.defaultDarkLookAndFeel : DarkModeControl.defaultLightLookAndFeel;
        if (!/^[A-Za-z0-9._-]+$/.test(pkg || ""))
            pkg = on ? "org.cove.desktop.dark" : "org.cove.desktop";
        runner.connectSource([
            "kwriteconfig6 --file kdeglobals --group KDE --key AutomaticLookAndFeel false",
            "a=$(kreadconfig6 --file kdeglobals --group General --key AccentColor)",
            "w=$(kreadconfig6 --file kdeglobals --group General --key accentColorFromWallpaper)",
            "plasma-apply-lookandfeel --apply " + pkg,
            "case \"$a\" in '#'*) c=$a ;; *) c=$(echo \"$a\" | awk -F, '{ printf \"#%02x%02x%02x\", $1, $2, $3 }') ;; esac",
            "if [ -n \"$a\" ] && [ \"$w\" != true ]; then plasma-apply-colorscheme --accent-color \"$c\"; fi"
        ].join("\n"));
    }
    P5Support.DataSource {
        id: runner
        engine: "executable"
        onNewData: source => disconnectSource(source)
    }

    // ---- Brightness (first display that supports it) and battery
    readonly property ScreenBrightnessControl brightness: ScreenBrightnessControl {}
    readonly property BatteryControlModel battery: BatteryControlModel {}
    readonly property PowerProfilesControl powerProfiles: PowerProfilesControl {}
    readonly property bool hasBattery: battery.hasInternalBatteries

    Plasmoid.icon: networkIcon
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true
    // Always a popup, never drawn inline on the panel.
    switchWidth: Kirigami.Units.gridUnit * 80
    switchHeight: Kirigami.Units.gridUnit * 80

    toolTipMainText: networkName || i18n("Not connected")
    toolTipSubText: {
        const lines = [muted ? i18n("Sound off") : i18n("Volume %1%", volumePercent)];
        if (hasBattery)
            lines.push(i18n("Battery %1%", battery.percent));
        return lines.join("\n");
    }
    toolTipTextFormat: Text.PlainText

    compactRepresentation: MouseArea {
        id: button

        property bool wasExpanded: false
        property real wheelDelta: 0

        Layout.minimumWidth: icons.implicitWidth + 2 * root.tk.barPadding
        Layout.preferredWidth: Layout.minimumWidth
        Layout.fillHeight: true

        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        Accessible.name: i18n("Status")
        Accessible.role: Accessible.Button

        onPressed: mouse => { wasExpanded = root.expanded; }
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton)
                root.toggleMute();
            else
                root.expanded = !wasExpanded;
        }
        // Scroll anywhere on the icons to change the volume (with Plasma's own volume popup).
        onWheel: wheel => {
            wheelDelta += wheel.angleDelta.y || -wheel.angleDelta.x;
            while (wheelDelta >= 120) { wheelDelta -= 120; GlobalService.volumeUp(); }
            while (wheelDelta <= -120) { wheelDelta += 120; GlobalService.volumeDown(); }
        }

        // The same soft tile as the rest of the bar while hovered or open.
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: Math.round((parent.height - height) / 2)
            anchors.bottomMargin: anchors.topMargin
            height: Math.min(parent.height, root.tk.barIconSize + 2 * root.tk.barPadding)
            radius: T.radius.tile
            color: Qt.alpha(Kirigami.Theme.textColor,
                            button.pressed ? root.tk.pressAlpha
                                           : (button.containsMouse || root.expanded) ? root.tk.hoverAlpha : 0)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }

        RowLayout {
            id: icons
            anchors.centerIn: parent
            spacing: root.tk.barSpacing

            Kirigami.Icon {
                Layout.preferredWidth: root.tk.barIconSize
                Layout.preferredHeight: root.tk.barIconSize
                source: root.networkIcon
                visible: root.connectionIcon.connectionIcon.length > 0
            }
            Kirigami.Icon {
                Layout.preferredWidth: root.tk.barIconSize
                Layout.preferredHeight: root.tk.barIconSize
                source: root.volumeIcon
            }
            WorkspaceComponents.BatteryIcon {
                Layout.preferredWidth: root.tk.barIconSize
                Layout.preferredHeight: root.tk.barIconSize
                visible: root.hasBattery
                hasBattery: true
                percent: root.battery.percent
                pluggedIn: root.battery.pluggedIn
                batteryType: "Battery"
                preferSymbolic: true
            }
        }
    }

    // The tray's sound widget normally starts the "microphone in use" indicator; Cove's tray
    // doesn't carry that widget, so the status menu starts it.
    Component.onCompleted: MicrophoneIndicator.init()

    fullRepresentation: StatusCard {
        applet: root
    }
}
