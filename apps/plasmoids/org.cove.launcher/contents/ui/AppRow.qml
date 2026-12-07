// One line in a list: icon, name and (when there is one) a quieter second line, on a soft rounded
// tile under the pointer or the keyboard selection. Used for recent items, all apps and results.
import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

Item {
    id: row

    property string text
    property string subtitle
    property var icon
    property int iconSize: T.launcher.listIconSize
    property bool current: false
    readonly property bool hovered: mouse.containsMouse
    readonly property bool pressed: mouse.pressed

    signal activated()
    signal menuRequested(real x, real y)

    Accessible.role: Accessible.Button
    Accessible.name: subtitle.length > 0 ? text + ", " + subtitle : text
    Accessible.onPressAction: activated()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 2
        radius: T.radius.tile
        // The pointer gets a soft neutral tile; the keyboard selection a faint accent tile with a
        // ring, so the two read apart when both are showing.
        color: row.current && !row.hovered
               ? Qt.alpha(Kirigami.Theme.highlightColor, 0.16)
               : Qt.alpha(Kirigami.Theme.textColor,
                          row.pressed ? T.launcher.pressAlpha : row.hovered ? T.launcher.hoverAlpha : 0)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        Rectangle {
            anchors.fill: parent
            radius: parent.radius
            color: "transparent"
            border.width: 1
            border.color: Qt.alpha(Kirigami.Theme.highlightColor, 0.7)
            visible: row.current && !row.hovered
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 12

        Kirigami.Icon {
            implicitWidth: row.iconSize
            implicitHeight: row.iconSize
            source: row.icon
            scale: row.pressed ? 0.9 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0

            PC3.Label {
                Layout.fillWidth: true
                text: row.text
                textFormat: Text.PlainText
                elide: Text.ElideRight
                maximumLineCount: 1
            }
            PC3.Label {
                Layout.fillWidth: true
                visible: row.subtitle.length > 0
                text: row.subtitle
                textFormat: Text.PlainText
                elide: Text.ElideRight
                maximumLineCount: 1
                opacity: 0.6
                font: Kirigami.Theme.smallFont
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: m => m.button === Qt.RightButton ? row.menuRequested(m.x, m.y) : row.activated()
        onPressAndHold: m => row.menuRequested(m.x, m.y)
    }
}
