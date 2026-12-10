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
    // The app's .desktop file, if it is an app: drag the item out to drop it on the dock or the
    // desktop.
    property url dragUrl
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

    // A real drag, so the item's icon follows the pointer out of the launcher.
    Item {
        id: dragProxy
        width: row.iconSize
        height: row.iconSize
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": [row.dragUrl.toString()] })
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Drag.onDragFinished: mouse.dragging = false
    }
    Kirigami.Icon {
        id: dragIcon
        visible: false
        width: row.iconSize
        height: row.iconSize
        source: row.icon
    }

    MouseArea {
        id: mouse

        property point pressPos
        property bool dragging: false

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: m => {
            pressPos = Qt.point(m.x, m.y);
            dragging = false;
        }
        onPositionChanged: m => {
            if (dragging || !(pressedButtons & Qt.LeftButton) || row.dragUrl.toString() === "")
                return;
            if (Math.hypot(m.x - pressPos.x, m.y - pressPos.y) < Qt.styleHints.startDragDistance)
                return;
            dragging = true;
            dragIcon.grabToImage(result => {
                if (!mouse.pressed) {
                    mouse.dragging = false;
                    return;
                }
                dragProxy.Drag.imageSource = result.url;
                dragProxy.Drag.active = true;
            }, Qt.size(dragIcon.width, dragIcon.height));
        }
        onClicked: m => {
            if (dragging)
                return;
            m.button === Qt.RightButton ? row.menuRequested(m.x, m.y) : row.activated();
        }
        onPressAndHold: m => {
            if (!dragging)
                row.menuRequested(m.x, m.y);
        }
    }
}
