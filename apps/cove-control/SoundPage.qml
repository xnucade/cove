// Sound: output and input volume, and which device plays and records.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.private.volume

SettingsPage {
    id: page
    title: qsTr("Sound")
    subtitle: sink ? qsTr("Playing through %1").arg(sink.description || sink.name) : qsTr("No sound output found")
    iconName: "audio-volume-high-symbolic"
    tint: "Pink"

    readonly property var sink: PreferredDevice.sink && PreferredDevice.sink.name !== "auto_null" ? PreferredDevice.sink : null
    readonly property var source: PreferredDevice.source && PreferredDevice.source.name !== "auto_null" ? PreferredDevice.source : null

    function percent(device) {
        return device ? Math.round(device.volume / PulseAudio.NormalVolume * 100) : 0;
    }
    function setPercent(device, value) {
        if (!device)
            return;
        device.volume = Math.max(0, Math.min(100, value)) / 100 * PulseAudio.NormalVolume;
        if (device.muted && value > 0)
            device.muted = false;
    }

    component VolumeRow: SettingRow {
        id: vr
        property var device
        property string kind
        enabled: device !== null
        QQC2.ToolButton {
            icon.name: AudioIcon.forVolume(page.percent(vr.device), !vr.device || vr.device.muted, vr.kind)
            onClicked: if (vr.device) vr.device.muted = !vr.device.muted
            Accessible.name: vr.device && vr.device.muted ? qsTr("Unmute") : qsTr("Mute")
        }
        QQC2.Slider {
            Layout.preferredWidth: Kirigami.Units.gridUnit * 14
            from: 0; to: 100
            value: page.percent(vr.device)
            onMoved: page.setPercent(vr.device, Math.round(value))
            Accessible.name: vr.label
        }
        QQC2.Label {
            Layout.minimumWidth: Kirigami.Units.gridUnit * 2.5
            horizontalAlignment: Text.AlignRight
            text: qsTr("%1%").arg(page.percent(vr.device))
            opacity: 0.7
        }
    }

    component DeviceList: Repeater {
        ListItem {
            id: row
            required property var model
            readonly property var device: model.PulseObject
            text: device ? (device.description || device.name) : ""
            iconName: device && device.iconName ? device.iconName : "audio-card-symbolic"
            current: device ? device.default : false
            onClicked: if (device) device.default = true
            Kirigami.Icon {
                visible: row.current
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: "checkmark-symbolic"
            }
        }
    }

    Section {
        heading: qsTr("Output")
        VolumeRow { label: qsTr("Volume"); device: page.sink; kind: "audio-volume" }
        Kirigami.Separator { Layout.fillWidth: true; opacity: 0.5 }
        DeviceList {
            model: PulseObjectFilterModel {
                filterOutInactiveDevices: true
                filterVirtualDevices: true
                sourceModel: SinkModel {}
            }
        }
    }

    Section {
        heading: qsTr("Input")
        VolumeRow { label: qsTr("Microphone"); device: page.source; kind: "microphone-sensitivity" }
        Kirigami.Separator { Layout.fillWidth: true; opacity: 0.5 }
        DeviceList {
            model: PulseObjectFilterModel {
                filterOutInactiveDevices: true
                filterVirtualDevices: true
                sourceModel: SourceModel {}
            }
        }
    }

    DetailLink {
        text: qsTr("Per-app volume and more sound settings")
        page: "kcm_pulseaudio"
    }
}
