// One app on the dock (see DockItem for the look). The icon hops while the app starts or is added
// (the dock keeps that hop, see Main.qml) and a few times when it asks for attention, always away
// from the screen edge. Drag it along the dock to move it, or off the dock to remove it.
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager

DockItem {
    id: task

    required property int index
    required property var model
    property TaskManager.TasksModel tasksModel

    readonly property bool isLauncher: model.IsLauncher === true
    readonly property bool isStartup: model.IsStartup === true
    readonly property bool focused: running && model.IsActive === true
    readonly property bool pinned: model.IsLauncher === true || model.HasLauncher === true
    // Which app this is, for the dock's hops (the same app keeps the same key as its row goes
    // from pin to starting to running).
    readonly property string hopKey: model.LauncherUrlWithoutIcon ? model.LauncherUrlWithoutIcon.toString() : (model.AppId || "")
    readonly property bool dragSource: dock.dragTask === task
    property alias dragging: dragState.dragging

    // Apps sit after the app grid and its divider; while an app is dragged in, the ones from the
    // drop point on move one place along to leave it a gap.
    slot: dock.firstAppSlot + index + (dock.insertAt >= 0 && index >= dock.insertAt ? 1 : 0)
    iconSource: model.decoration
    appName: model.AppName || model.display || ""
    running: !isLauncher && !isStartup
    attention: running && model.IsDemandingAttention === true
    showDot: running && !dragSource
    hop: -dock.hopOffset(hopKey) + attentionJump.value
    highlighted: (dock.menuOpen && dock.menuTask === task) || dock.dropTarget === task
    // A dragged icon leaves an empty gap behind; the pointer carries its picture.
    iconOpacity: dragSource ? 0 : (isStartup ? 0.85 : 1)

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

    // Tell KWin where the icon is, so minimising animates into it. (On Wayland the model takes the
    // place from the item itself.)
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
    QtObject {
        id: dragState
        property point pressPos
        property bool dragging: false
    }
    Item {
        id: dragProxy
        // Over the icon (which sits in the hop's box, filling this item).
        x: task.iconBox.x
        y: task.iconBox.y
        width: task.iconBox.width
        height: task.iconBox.height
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
        const s = Math.round(size);
        icon.grabToImage(result => {
            if (!mouse.pressed) {
                dock.endDrag(task, Qt.IgnoreAction, true);
                return;
            }
            dragProxy.Drag.imageSource = result.url;
            dragProxy.Drag.hotSpot.x = s / 2;
            dragProxy.Drag.hotSpot.y = s / 2;
            dragProxy.Drag.active = true;
        }, Qt.size(s, s));
    }
    function stopDrag() {
        dragProxy.Drag.active = false;
        dragState.dragging = false;
    }

    Connections {
        target: task.mouse
        function onPressed(mouse) {
            dragState.pressPos = Qt.point(mouse.x, mouse.y);
        }
        function onPositionChanged(mouse) {
            if (!(task.mouse.pressedButtons & Qt.LeftButton) || dragState.dragging)
                return;
            if (Math.hypot(mouse.x - dragState.pressPos.x, mouse.y - dragState.pressPos.y) >= Qt.styleHints.startDragDistance) {
                dragState.dragging = true;
                task.startDrag();
            }
        }
        function onClicked(mouse) {
            if (dragState.dragging)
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
