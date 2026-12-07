// One app in the dock: its icon, the soft hover tile, and the pill that marks it running (short
// and faint) or focused (longer and bright; red while it asks for attention). The icon hops while
// the app starts (the dock keeps that hop, see main.qml) and a few times when it asks for
// attention. The geometry matches the Plasma
// Style's task tiles (widgets/tasks in design/generate.py), so the dock looks the same with
// Plasma's own task manager.
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import "CoveTokens.js" as T

PlasmaCore.ToolTipArea {
    id: task

    required property int index
    required property var model
    property Item dock
    property ListView list
    property int cell
    property TaskManager.TasksModel tasksModel
    property PreviewCard previewCard

    readonly property var tk: T.dock
    readonly property bool isLauncher: model.IsLauncher === true
    readonly property bool isStartup: model.IsStartup === true
    readonly property bool running: !isLauncher && !isStartup
    readonly property bool focused: running && model.IsActive === true
    readonly property bool attention: running && model.IsDemandingAttention === true
    readonly property bool minimized: running && model.IsMinimized === true
    // Which app this is, for the dock's launch hops (the same app keeps the same key as its row
    // goes from pin to starting to running).
    readonly property string hopKey: model.LauncherUrlWithoutIcon ? model.LauncherUrlWithoutIcon.toString() : (model.AppId || "")

    width: list && list.orientation === ListView.Vertical ? cell : cell + tk.cellExtra
    height: list && list.orientation === ListView.Vertical ? cell + tk.cellExtra : cell

    Accessible.name: model.AppName || model.display || ""
    Accessible.role: Accessible.Button

    // Pinned apps: the name and what it is. Running apps: the window previews card.
    location: Plasmoid.location
    mainText: running ? "" : (model.AppName || model.display || "")
    subText: running ? "" : (model.GenericName || "")
    mainItem: running ? previewCard : null
    interactive: running
    active: !mouse.pressed && !mouse.dragging && !dock.menuOpen
    onContainsMouseChanged: {
        if (containsMouse && running)
            previewCard.showFor(task);
    }
    onToolTipVisibleChanged: toolTipVisible => previewCard.setShown(task, toolTipVisible)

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

    // The hover tile, inset from the cell; tinted red while the app asks for attention.
    Rectangle {
        anchors.fill: parent
        anchors.margins: task.tk.tileInset
        radius: task.tk.tileRadius
        color: task.attention
               ? Qt.alpha(Kirigami.Theme.negativeTextColor, mouse.containsMouse ? 0.22 : 0.16)
               : Qt.alpha(Kirigami.Theme.textColor,
                          mouse.pressed ? task.tk.pressAlpha
                                        : (mouse.containsMouse || (task.dock.menuOpen && task.dock.menuTask === task))
                                          ? task.tk.hoverAlpha : 0)
        Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
    }

    Kirigami.Icon {
        id: icon
        // The same margins as the Plasma Style's task tiles: a little air on three sides, room for
        // the pill below.
        readonly property int side: task.tk.tileInset + 2
        readonly property int below: task.tk.tileInset + 2 + task.tk.pill + 1
        readonly property int size: Math.max(0, Math.min(task.width - 2 * side, task.height - side - below))
        x: Math.round((task.width - size) / 2)
        y: side + Math.round((task.height - side - below - size) / 2)
        width: size
        height: size
        source: task.model.decoration
        active: mouse.containsMouse
        opacity: task.isStartup ? 0.85 : 1
        scale: mouse.pressed && !mouse.dragging ? task.tk.pressScale : 1
        Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        transform: [
            Translate { y: task.dock.hopOffset(task.hopKey) },
            Translate { id: hop }
        ]
    }

    // Running / focused pill. Short and faint for a running app, longer and bright when focused.
    Rectangle {
        readonly property int side: Math.max(task.focused || task.attention ? task.tk.pillSideFocus : task.tk.pillSide,
                                             task.tk.tileInset + task.tk.tileRadius)
        anchors.horizontalCenter: parent.horizontalCenter
        y: task.height - task.tk.tileInset - 2 - height
        width: Math.max(height, task.width - 2 * side)
        height: task.tk.pill
        radius: height / 2
        opacity: task.running ? 1 : 0
        color: task.attention ? Qt.alpha(Kirigami.Theme.negativeTextColor, 0.9)
             : task.focused ? Qt.alpha(Kirigami.Theme.textColor, 0.95)
             : Qt.alpha(Kirigami.Theme.textColor, task.minimized ? task.tk.pillAlpha * 0.5 : task.tk.pillAlpha)
        Behavior on width { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Kirigami.Units.longDuration } }
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration } }
    }

    // Asking for attention hops a few times, the same hop as a launch (see the dock's hopOffset).
    SequentialAnimation {
        id: attentionHops
        loops: task.tk.attentionHops
        NumberAnimation { target: hop; property: "y"; to: -task.tk.bounce; duration: task.tk.bounceMs; easing.type: Easing.OutQuad }
        NumberAnimation { target: hop; property: "y"; to: 0; duration: task.tk.bounceMs; easing.type: Easing.InQuad }
        PauseAnimation { duration: Math.round(task.tk.bounceMs / 3) }
    }

    MouseArea {
        id: mouse

        property point pressPos
        property bool dragging: false
        property bool dragged: false

        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

        onPressed: mouse => {
            pressPos = Qt.point(mouse.x, mouse.y);
            dragged = false;
        }
        onPositionChanged: mouse => {
            if (!(pressedButtons & Qt.LeftButton))
                return;
            if (!dragging && Math.hypot(mouse.x - pressPos.x, mouse.y - pressPos.y) >= Qt.styleHints.startDragDistance) {
                dragging = true;
                dragged = true;
                task.hideImmediately();
            }
            if (dragging)
                task.dock.dragTo(task, mapToItem(task.list.contentItem, mouse.x, mouse.y), task.list);
        }
        onReleased: mouse => {
            if (dragging) {
                dragging = false;
                task.tasksModel.syncLaunchers();
            }
        }
        onCanceled: dragging = false
        onClicked: mouse => {
            if (dragged)
                return;
            if (mouse.button === Qt.LeftButton) {
                task.hideImmediately();
                task.dock.activate(task);
            } else if (mouse.button === Qt.MiddleButton) {
                task.dock.newInstance(task);
            } else if (mouse.button === Qt.RightButton) {
                task.dock.openMenu(task);
            }
        }
    }
}
