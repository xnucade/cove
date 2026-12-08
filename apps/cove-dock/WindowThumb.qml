// One window in the hover card: a live preview (or the app's icon while there is none, such as
// for a minimised window) on a soft rounded box, and the window's title with a close button.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import org.kde.plasma.components as PC3
import org.kde.kirigami as Kirigami
import org.kde.pipewire as PipeWire
import org.kde.taskmanager as TaskManager
import "CoveTokens.js" as T

Item {
    id: thumb

    property string title
    property var winId
    property rect geometry
    property bool active: false
    property bool minimized: false
    property var icon
    property bool streaming: false
    signal activated()
    signal closeRequested()

    readonly property var tk: T.dock

    implicitWidth: tk.previewWidth
    implicitHeight: box.height + Kirigami.Units.smallSpacing + titleRow.implicitHeight

    HoverHandler { id: hover }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.MiddleButton)
                thumb.closeRequested();
            else
                thumb.activated();
        }
    }

    Rectangle {
        id: box
        width: thumb.tk.previewWidth
        height: thumb.tk.previewHeight
        radius: thumb.tk.previewRadius
        color: Qt.alpha(Kirigami.Theme.textColor, hover.hovered ? 0.1 : 0.05)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }

        TaskManager.ScreencastingRequest {
            id: request
            uuid: thumb.streaming && !thumb.minimized ? String(thumb.winId || "") : ""
        }

        // The window, fitted to the box with its own shape, corners rounded like the box.
        Item {
            id: frame
            readonly property real aspect: thumb.geometry.height > 0 ? thumb.geometry.width / thumb.geometry.height : 16 / 9
            readonly property real maxW: box.width - 8
            readonly property real maxH: box.height - 8
            anchors.centerIn: parent
            width: Math.round(aspect > maxW / maxH ? maxW : maxH * aspect)
            height: Math.round(width / aspect)
            visible: stream.nodeId > 0 && thumb.streaming && !thumb.minimized
            layer.enabled: visible
            layer.effect: MultiEffect {
                maskEnabled: true
                maskSource: mask
                maskThresholdMin: 0.5
                maskSpreadAtMin: 1
            }

            PipeWire.PipeWireSourceItem {
                id: stream
                anchors.fill: parent
                nodeId: request.nodeId
                enabled: frame.visible
            }
        }
        Rectangle {
            id: mask
            width: frame.width
            height: frame.height
            radius: Math.max(0, thumb.tk.previewRadius - 3)
            visible: false
            layer.enabled: true
        }

        Kirigami.Icon {
            anchors.centerIn: parent
            width: Kirigami.Units.iconSizes.large
            height: width
            source: thumb.icon
            visible: !frame.visible
            opacity: thumb.minimized ? 0.6 : 1
        }
    }

    RowLayout {
        id: titleRow
        y: box.height + Kirigami.Units.smallSpacing
        width: box.width
        spacing: Kirigami.Units.smallSpacing

        PC3.Label {
            Layout.fillWidth: true
            text: thumb.title
            textFormat: Text.PlainText
            elide: Text.ElideRight
            font.weight: thumb.active ? Font.DemiBold : Font.Normal
            opacity: thumb.minimized ? 0.6 : 1
        }
        PC3.ToolButton {
            Layout.preferredWidth: Kirigami.Units.iconSizes.small + Kirigami.Units.smallSpacing * 2
            Layout.preferredHeight: Layout.preferredWidth
            icon.name: "window-close-symbolic"
            icon.width: Kirigami.Units.iconSizes.small
            icon.height: Kirigami.Units.iconSizes.small
            opacity: hover.hovered ? 1 : 0
            enabled: hover.hovered
            onClicked: thumb.closeRequested()
            PC3.ToolTip.text: qsTr("Close")
            PC3.ToolTip.visible: hovered
            PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
        }
    }
}
