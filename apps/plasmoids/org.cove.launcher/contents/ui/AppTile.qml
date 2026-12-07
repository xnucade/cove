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
    // The app's .desktop file, if it is an app: drag the item out to drop it on the dock or the
    // desktop.
    property url dragUrl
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

    // A real drag, so the item's icon follows the pointer out of the launcher.
    Item {
        id: dragProxy
        width: T.launcher.iconSize
        height: T.launcher.iconSize
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": [tile.dragUrl.toString()] })
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Drag.onDragFinished: mouse.dragging = false
    }
    Kirigami.Icon {
        id: dragIcon
        visible: false
        width: T.launcher.iconSize
        height: T.launcher.iconSize
        source: tile.icon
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
            if (dragging || !(pressedButtons & Qt.LeftButton) || tile.dragUrl.toString() === "")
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
            m.button === Qt.RightButton ? tile.menuRequested(m.x, m.y) : tile.activated();
        }
        onPressAndHold: m => {
            if (!dragging)
                tile.menuRequested(m.x, m.y);
        }
    }
}
