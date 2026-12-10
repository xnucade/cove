// All Settings: every one of KDE's detailed pages, searchable. Each opens in its own window.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: qsTr("All Settings")
    subtitle: qsTr("Every detailed settings page. Each opens in its own window.")
    iconName: "view-grid-symbolic"
    tint: "Graphite"

    // Set by the window from the sidebar's search field.
    property string filter: ""
    readonly property var shown: {
        const q = filter.toLowerCase();
        if (q.length === 0)
            return system.detailedPages;
        return system.detailedPages.filter(p => p.name.toLowerCase().includes(q)
                                             || p.description.toLowerCase().includes(q)
                                             || p.keywords.toLowerCase().includes(q));
    }

    Section {
        Repeater {
            model: page.shown
            ListItem {
                required property var modelData
                text: modelData.name
                subtitle: modelData.description
                iconName: modelData.icon
                onClicked: system.openPage(modelData.id)
                Kirigami.Icon {
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: implicitWidth
                    source: "window-new-symbolic"
                    opacity: 0.5
                }
            }
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: page.shown.length === 0
            horizontalAlignment: Text.AlignHCenter
            opacity: 0.6
            text: qsTr("Nothing matches “%1”").arg(page.filter)
        }
    }
}
