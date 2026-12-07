// A pinned app: the icon over its name, on a soft rounded tile that appears under the pointer or
// the keyboard selection. Right-click (or press and hold) asks for the item's menu.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

Item {
    id: tile

    property string text
    property var icon
    property bool current: false
    readonly property bool hovered: mouse.containsMouse
    readonly property bool pressed: mouse.pressed

    signal activated()
    signal menuRequested(real x, real y)

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: activated()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: T.radius.tile
        // The pointer gets a soft neutral tile; the keyboard selection a faint accent tile with a
        // ring, so the two read apart when both are showing.
        color: tile.current && !tile.hovered
               ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
               : Qt.alpha(Kirigami.Theme.textColor,
                          tile.pressed ? T.launcher.pressAlpha : tile.hovered ? T.launcher.hoverAlpha : 0)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.7)
            visible: tile.current && !tile.hovered
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width - 8
        spacing: 7

        Kirigami.Icon {
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: T.launcher.iconSize
            implicitHeight: T.launcher.iconSize
            source: tile.icon
            scale: tile.pressed ? 0.88 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        }

        PC3.Label {
            Layout.preferredWidth: tile.width - 8
            Layout.maximumWidth: tile.width - 8
            text: tile.text
            textFormat: Text.PlainText
            horizontalAlignment: Text.AlignHCenter
            elide: Text.ElideRight
            maximumLineCount: 1
            font.pointSize: Kirigami.Theme.defaultFont.pointSize * 0.92
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? tile.menuRequested(m.x, m.y) : tile.activated()
        onPressAndHold: m => tile.menuRequested(m.x, m.y)
    }
}
