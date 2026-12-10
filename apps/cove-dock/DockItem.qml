// One icon on the dock (an app, the app grid or the trash): its cell along the dock, the icon
// standing on the glass, a dot on the screen-edge side while it runs, and the click area. The dock
// works out where each cell is and how big each icon is (magnification, see Main.qml); the icon
// grows away from the screen edge and keeps its dot under it. It darkens while pressed. The icon is
// drawn once at its biggest size and scaled, so magnifying never re-renders it.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

Item {
    id: item

    property Item dock
    // Position in the dock's row (see the dock's layout).
    property int slot: 0
    property var iconSource
    property string appName: ""
    // Running apps get the dot, and their label can grow into previews.
    property bool running: false
    property bool attention: false
    // Lifted away from the screen edge by this much (hops).
    property real hop: 0
    // Darkened while pressed, and while the dock says so (menu open, files held over it).
    property bool highlighted: false
    property real iconOpacity: 1
    property bool showDot: running

    readonly property alias mouse: mouseArea
    readonly property alias icon: icon
    readonly property alias iconBox: iconBox

    readonly property var tk: T.dock
    readonly property string edge: dock.edge
    readonly property bool vertical: dock.vertical
    readonly property real factor: dock.layout.factors[slot] ?? 1
    readonly property real baseSize: dock.iconSize
    readonly property real size: baseSize * factor
    // Centre along the dock, in window coordinates (labels and menus open from here).
    readonly property real centre: (dock.layout.starts[slot] ?? 0) + (dock.layout.lens[slot] ?? 0) / 2

    readonly property rect cell: dock.cellRect(dock.layout.starts[slot] ?? 0, dock.layout.lens[slot] ?? 0)
    x: cell.x
    y: cell.y
    width: cell.width
    height: cell.height

    // Slide to a new place when the order changes; follow the pointer exactly otherwise.
    property bool sliding: false
    onSlotChanged: {
        sliding = true;
        slideTimer.restart();
    }
    Timer {
        id: slideTimer
        interval: Kirigami.Units.longDuration
        onTriggered: item.sliding = false
    }
    Behavior on x { enabled: item.sliding; NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
    Behavior on y { enabled: item.sliding; NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }

    Accessible.name: appName
    Accessible.role: Accessible.Button

    Item {
        id: hopBox
        anchors.fill: parent
        transform: Translate {
            x: item.dock.away.x * item.hop
            y: item.dock.away.y * item.hop
        }

        Item {
            id: iconBox

            readonly property real render: item.dock.iconRenderSize
            readonly property bool darkened: (mouseArea.pressed && mouseArea.pressedButtons & Qt.LeftButton) || item.highlighted
            property real darkness: darkened ? item.tk.pressDarken : 0
            Behavior on darkness { NumberAnimation { duration: Kirigami.Units.shortDuration } }

            width: render
            height: render
            // Stands dotRoom off the glass's screen-side edge, centred along the cell, and grows
            // away from the edge.
            x: !item.vertical ? (item.width - render) / 2
               : item.edge === "left" ? item.tk.dotRoom : item.width - item.tk.dotRoom - render
            y: item.vertical ? (item.height - render) / 2 : item.height - item.tk.dotRoom - render
            transformOrigin: !item.vertical ? Item.Bottom : item.edge === "left" ? Item.Left : Item.Right
            scale: item.size / render
            opacity: item.iconOpacity
            Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

            layer.enabled: true
            layer.smooth: true
            layer.mipmap: true
            layer.effect: MultiEffect {
                brightness: -iconBox.darkness
            }

            Kirigami.Icon {
                id: icon
                anchors.fill: parent
                source: item.iconSource
                // Fill the box rather than snap down to the nearest standard icon size.
                roundToIconSize: false
            }
        }
    }

    // Running dot: on the screen-edge side, dotGap past the icon, inside the glass; red while the
    // app asks for attention.
    Rectangle {
        readonly property real fromEdge: item.tk.dotRoom - item.tk.dotGap - width
        width: item.tk.dot
        height: item.tk.dot
        radius: width / 2
        x: !item.vertical ? Math.round((item.width - width) / 2)
           : item.edge === "left" ? fromEdge : item.width - fromEdge - width
        y: item.vertical ? Math.round((item.height - height) / 2) : item.height - fromEdge - height
        opacity: item.showDot ? 1 : 0
        color: item.attention ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.9)
                              : Qt.alpha(Kirigami.Theme.textColor, item.tk.dotAlpha)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
    }

    // The click area runs from the screen edge (so the very edge of the screen still hits the
    // icon) out to the top of the grown icon.
    MouseArea {
        id: mouseArea

        readonly property real grown: Math.max(0, item.size - item.baseSize)
        readonly property real toEdge: item.dock.gap

        anchors.fill: parent
        anchors.topMargin: !item.vertical ? -grown : 0
        anchors.bottomMargin: !item.vertical ? -toEdge : 0
        anchors.leftMargin: item.edge === "left" ? -toEdge : item.edge === "right" ? -grown : 0
        anchors.rightMargin: item.edge === "right" ? -toEdge : item.edge === "left" ? -grown : 0
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

        onContainsMouseChanged: item.dock.setHovered(item, containsMouse)
        onPressed: item.dock.hideLabel()
    }
}
