// About: what this computer is and what it runs.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: system.about.name || qsTr("About")
    subtitle: system.about.version ? qsTr("Version %1").arg(system.about.version) : ""
    iconName: "help-about-symbolic"
    tint: "Graphite"

    component InfoRow: SettingRow {
        id: info
        property string value
        visible: value.length > 0
        QQC2.Label {
            text: info.value
            Layout.maximumWidth: Kirigami.Units.gridUnit * 22
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            opacity: 0.75
        }
    }

    Section {
        heading: qsTr("This computer")
        InfoRow { label: qsTr("Model"); value: system.about.model || "" }
        InfoRow { label: qsTr("Name"); value: system.about.computer || "" }
        InfoRow { label: qsTr("Processor"); value: system.about.processor || "" }
        InfoRow { label: qsTr("Memory"); value: system.about.memory || "" }
        InfoRow { label: qsTr("Graphics"); value: system.graphics }
        InfoRow { label: qsTr("Storage"); value: system.about.storage || "" }
    }

    Section {
        heading: qsTr("Software")
        InfoRow { label: qsTr("System"); value: [system.about.name, system.about.version].filter(s => !!s).join(" ") }
        InfoRow { label: qsTr("Kernel"); value: system.about.kernel || "" }
    }

    DetailLink {
        text: qsTr("Full system details")
        page: "kcm_about-distro"
    }
}
