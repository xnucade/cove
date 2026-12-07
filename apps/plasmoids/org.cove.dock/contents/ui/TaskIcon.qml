// One app in the dock: its icon and, while it runs, a small dot on the screen-edge side. There is
// no tile: the icon stands on the glass and darkens while pressed. The icon hops while the app
// starts or is added (the dock keeps that hop, see main.qml) and a few times when it asks for
// attention, always away from the screen edge. Drag it along the dock to move it, or off the
// dock to remove it.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import "CoveTokens.js" as T

Item {
    id: task

    required property int index
    required property var model
    property Item dock
    property ListView list
    property int cell
    property TaskManager.TasksModel tasksModel

    readonly property var tk: T.dock
    readonly property bool isLauncher: model.IsLauncher === true
    readonly property bool isStartup: model.IsStartup === true
    readonly property bool running: !isLauncher && !isStartup
    readonly property bool focused: running && model.IsActive === true
    readonly property bool attention: running && model.IsDemandingAttention === true
    readonly property bool pinned: model.IsLauncher === true || model.HasLauncher === true
    readonly property string appName: model.AppName || model.display || ""
    // Which app this is, for the dock's hops (the same app keeps the same key as its row goes
    // from pin to starting to running).
    readonly property string hopKey: model.LauncherUrlWithoutIcon ? model.LauncherUrlWithoutIcon.toString() : (model.AppId || "")
    readonly property bool vertical: dock.vertical
    readonly property int cellLength: cell + tk.cellExtra
    readonly property bool dragSource: dock.dragTask === task
    property alias dragging: mouse.dragging

    width: vertical ? cell : cellLength
    height: vertical ? cellLength : cell

    Accessible.name: appName
    Accessible.role: Accessible.Button

    // Room for an app being dragged in: from the drop point on, icons slide one cell along.
    transform: Translate {
        readonly property real shift: task.dock.insertAt >= 0 && task.index >= task.dock.insertAt ? task.cellLength : 0
        x: task.vertical ? 0 : shift
        y: task.vertical ? shift : 0
        Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        Behavior on y { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
    }

    onRunningChanged: {
        if (running)
            dock.settleHop(hopKey);
        publishTimer.restart();
    }
    onIsStartupChanged: {
        if (isStartup)
            dock.startHop(hopKey);
    }
    onAttentionChanged: {
        if (attention && !focused)
            attentionHops.restart();
    }

    // What the name label and preview card are placed against: this cell, stretched out to the
    // dock's outer edge plus a small gap, so the popup clears the glass.
    readonly property alias labelAnchor: labelAnchor
    Item {
        id: labelAnchor
    }
    function placeLabelAnchor(gap) {
        const w = task.Window.window;
        if (!w)
            return;
        const p = task.mapToItem(null, 0, 0);
        let r = Qt.rect(0, 0, width, height);
        if (dock.edge === "bottom")
            r = Qt.rect(0, -p.y - gap, width, height + p.y + gap);
        else if (dock.edge === "top")
            r = Qt.rect(0, 0, width, w.height - p.y + gap);
        else if (dock.edge === "left")
            r = Qt.rect(0, 0, w.width - p.x + gap, height);
        else
            r = Qt.rect(-p.x - gap, 0, width + p.x + gap, height);
        labelAnchor.x = r.x;
        labelAnchor.y = r.y;
        labelAnchor.width = r.width;
        labelAnchor.height = r.height;
    }

    // Tell KWin where the icon is, so minimising animates into it.
    function publishGeometry() {
        if (!running || !tasksModel)
            return;
        const p = mapToGlobal(0, 0);
        tasksModel.requestPublishDelegateGeometry(tasksModel.makeModelIndex(index), Qt.rect(p.x, p.y, width, height), task);
    }
    Timer {
        id: publishTimer
        interval: 300
        onTriggered: task.publishGeometry()
    }
    onXChanged: publishTimer.restart()
    onYChanged: publishTimer.restart()
    Component.onCompleted: {
        publishTimer.restart();
        if (isStartup)
            dock.startHop(hopKey);
        else if (running)
            dock.settleHop(hopKey);
    }

    // ---- The icon leaves room on the screen-edge side of its cell for the dot, so the dot sits
    // inside the glass between the icon and the dock's edge.
    readonly property int iconSize: Math.max(0, Math.min(cellLength, cell - tk.dotRoom - tk.iconInset))

    Item {
        id: iconBox

        readonly property real hop: -task.dock.hopOffset(task.hopKey) + attentionJump.value
        // Darkened while pressed, while its menu is open, or while files are held over it.
        readonly property bool darkened: (mouse.pressed && !mouse.dragging)
                                         || (task.dock.menuOpen && task.dock.menuTask === task)
                                         || task.dock.dropTarget === task
        property real darkness: darkened ? task.tk.pressDarken : 0
        Behavior on darkness { NumberAnimation { duration: Kirigami.Units.shortDuration } }

        width: task.iconSize
        height: task.iconSize
        x: !task.vertical ? Math.round((task.width - width) / 2)
           : task.dock.edge === "left" ? task.width - task.tk.iconInset - width : task.tk.iconInset
        y: task.vertical ? Math.round((task.height - height) / 2)
           : task.dock.edge === "top" ? task.height - task.tk.iconInset - height : task.tk.iconInset
        // A dragged icon leaves an empty gap behind; the pointer carries its picture.
        opacity: task.dragSource ? 0 : (task.isStartup ? 0.85 : 1)
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
        transform: Translate {
            x: task.dock.away.x * iconBox.hop
            y: task.dock.away.y * iconBox.hop
        }

        layer.enabled: darkness > 0
        layer.effect: MultiEffect {
            brightness: -iconBox.darkness
        }

        Kirigami.Icon {
            id: icon
            anchors.fill: parent
            source: task.model.decoration
            // Fill the box rather than snap down to the nearest standard icon size.
            roundToIconSize: false
        }
    }

    // ---- Running dot, just past the icon on the screen-edge side; red while the app asks for
    // attention.
    Rectangle {
        readonly property int gap: task.tk.dotGap
        width: task.tk.dot
        height: task.tk.dot
        radius: width / 2
        x: !task.vertical ? Math.round((task.width - width) / 2)
           : task.dock.edge === "left" ? iconBox.x - gap - width : iconBox.x + iconBox.width + gap
        y: task.vertical ? Math.round((task.height - height) / 2)
           : task.dock.edge === "top" ? iconBox.y - gap - height : iconBox.y + iconBox.height + gap
        opacity: task.running && !task.dragSource ? 1 : 0
        color: task.attention ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.9)
                              : Qt.alpha(Kirigami.Theme.textColor, task.tk.dotAlpha)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
    }

    // Asking for attention hops a few times, the same hop as a launch (see the dock's hopOffset).
    QtObject {
        id: attentionJump
        property real value: 0
    }
    SequentialAnimation {
        id: attentionHops
        loops: task.tk.attentionHops
        NumberAnimation { target: attentionJump; property: "value"; to: task.tk.bounce; duration: task.tk.bounceMs; easing.type: Easing.OutQuad }
        NumberAnimation { target: attentionJump; property: "value"; to: 0; duration: task.tk.bounceMs; easing.type: Easing.InQuad }
        PauseAnimation { duration: Math.round(task.tk.bounceMs / 3) }
    }

    // ---- Dragging: a real drag, so the icon's picture follows the pointer anywhere on screen.
    // The dock's drop area moves it along the dock; let go off the dock to remove a pinned app.
    Item {
        id: dragProxy
        anchors.fill: iconBox
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
        Drag.mimeData: ({ "application/x-cove-dock-task": task.hopKey })
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Drag.onDragFinished: dropAction => task.dock.endDrag(task, dropAction)
    }
    function startDrag() {
        dock.beginDrag(task);
        icon.grabToImage(result => {
            if (!mouse.pressed) {
                dock.endDrag(task, Qt.IgnoreAction, true);
                return;
            }
            dragProxy.Drag.imageSource = result.url;
            dragProxy.Drag.active = true;
        }, Qt.size(icon.width, icon.height));
    }
    function stopDrag() {
        dragProxy.Drag.active = false;
        mouse.dragging = false;
    }

    MouseArea {
        id: mouse

        property point pressPos
        property bool dragging: false

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

        onContainsMouseChanged: task.dock.setHovered(task, containsMouse)
        onPressed: mouse => {
            pressPos = Qt.point(mouse.x, mouse.y);
            task.dock.hideLabel();
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton) || dragging)
                return;
            if (Math.hypot(mouse.x - pressPos.x, mouse.y - pressPos.y) >= Qt.styleHints.startDragDistance) {
                dragging = true;
                task.startDrag();
            }
        }
        onClicked: mouse => {
            if (dragging)
                return;
            if (mouse.button === Qt.LeftButton)
                task.dock.activate(task);
            else if (mouse.button === Qt.MiddleButton)
                task.dock.newInstance(task);
            else if (mouse.button === Qt.RightButton)
                task.dock.openMenu(task);
        }
    }
}
