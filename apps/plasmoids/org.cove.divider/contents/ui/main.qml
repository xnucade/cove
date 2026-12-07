// A hairline between groups in a panel: the app grid and the apps in the dock, for example.
// Follows the panel's direction and the colour scheme; its strength comes from dock.dividerAlpha.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

PlasmoidItem {
    id: root
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    fullRepresentation: Item {
        readonly property int across: Kirigami.Units.smallSpacing * 2 + 1
        Layout.preferredWidth: root.vertical ? -1 : across
        Layout.minimumWidth: root.vertical ? -1 : across
        Layout.maximumWidth: root.vertical ? -1 : across
        Layout.preferredHeight: root.vertical ? across : -1
        Layout.minimumHeight: root.vertical ? across : -1
        Layout.maximumHeight: root.vertical ? across : -1
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical

        Rectangle {
            anchors.centerIn: parent
            width: root.vertical ? Math.round(parent.width * 0.5) : 1
            height: root.vertical ? 1 : Math.round(parent.height * 0.5)
            radius: 0.5
            color: Qt.alpha(Kirigami.Theme.textColor, T.dock.dividerAlpha)
        }
    }
}
