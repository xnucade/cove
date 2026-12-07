// Cove dock: the pinned and running apps between the app grid and the trash. Icons stand on the
// dock's glass with no tile of their own; a running app gets a small dot on the screen-edge side,
// and an icon darkens while pressed. Hovering shows the app's name in a small label right away;
// resting on a running app grows the label into live previews of its windows. Apps hop while
// they start or when they are added, and a few times when they ask for attention. Right-click
// opens a Cove menu (windows, New Window, Keep in Dock, Hide, Quit); middle-click opens a new
// window. Drag icons along the dock to reorder them, or off it to remove them; drop an app from
// the launcher or Files where it should go to pin it, or files onto an app to open them with it.
// The apps and windows come from Plasma's own task model (org.kde.taskmanager), so pins, grouping
// and window state behave as in Plasma's task manager. Sizes: the dock group in design/tokens.json.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import "CoveTokens.js" as T

PlasmoidItem {
    id: root

    readonly property var tk: T.dock
    readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical
    // Which screen edge the dock is on, and the way "away from it" points (hops go that way).
    readonly property string edge: Plasmoid.location === PlasmaCore.Types.TopEdge ? "top"
                                 : Plasmoid.location === PlasmaCore.Types.LeftEdge ? "left"
                                 : Plasmoid.location === PlasmaCore.Types.RightEdge ? "right" : "bottom"
    readonly property point away: edge === "top" ? Qt.point(0, 1) : edge === "left" ? Qt.point(1, 0)
                                : edge === "right" ? Qt.point(-1, 0) : Qt.point(0, -1)
    readonly property int cellLength: (vertical ? width : height) + tk.cellExtra

    property bool menuOpen: false
    property Item menuTask: null

    // Drag state: the icon being dragged and whether it is over the dock; where a dragged-in app
    // would land (-1: nowhere); the app that dropped files would open with.
    property Item dragTask: null
    property bool dragInside: false
    property int insertAt: -1
    property Item dropTarget: null

    preferredRepresentation: fullRepresentation
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground

    TaskManager.VirtualDesktopInfo { id: desktopInfo }
    TaskManager.ActivityInfo { id: activityInfo }

    TaskManager.TasksModel {
        id: tasksModel

        virtualDesktop: desktopInfo.currentDesktop
        screenGeometry: Plasmoid.containment.screenGeometry
        activity: activityInfo.currentActivity
        filterByVirtualDesktop: Plasmoid.configuration.showOnlyCurrentDesktop
        filterByScreen: Plasmoid.configuration.showOnlyCurrentScreen
        filterByActivity: true

        // As Plasma's icons-only task manager: one icon per app, a running app takes its pin's
        // place, and the order is the user's.
        sortMode: TaskManager.TasksModel.SortManual
        launchInPlace: true
        separateLaunchers: false
        hideActivatedLaunchers: true
        groupMode: TaskManager.TasksModel.GroupApplications
        groupInline: false
        groupingWindowTasksThreshold: -1
        taskReorderingEnabled: true

        onLauncherListChanged: Plasmoid.configuration.launchers = launcherList
        Component.onCompleted: launcherList = Plasmoid.configuration.launchers
    }

    // ---- Hops. Plasma replaces an app's row as it goes from pin to starting to running, so the
    // hop lives here, keyed by the app, and each row draws the same hop from one clock. A launch
    // hop runs until the app's window shows (finishing the hop in progress), or gives up.
    readonly property int hopPeriod: tk.bounceMs * 2 + Math.round(tk.bounceMs / 3)
    property var hops: ({})      // app key -> { start, end } in ms
    property int hopCount: 0
    property real now: 0

    FrameAnimation {
        running: root.hopCount > 0
        onTriggered: {
            root.now = Date.now();
            const keep = {};
            let n = 0;
            for (const key in root.hops) {
                if (root.hops[key].end > root.now) {
                    keep[key] = root.hops[key];
                    n++;
                }
            }
            if (n !== root.hopCount) {
                root.hops = keep;
                root.hopCount = n;
            }
        }
    }

    function startHop(key) {
        if (!key || hops[key])
            return;
        const h = Object.assign({}, hops);
        now = Date.now();
        h[key] = { start: now, end: now + 8000 };
        hops = h;
        hopCount = Object.keys(h).length;
    }
    function settleHop(key) {
        const e = hops[key];
        if (!e)
            return;
        const done = Math.max(1, Math.ceil((Date.now() - e.start) / hopPeriod));
        const end = e.start + done * hopPeriod;
        if (end < e.end) {
            const h = Object.assign({}, hops);
            h[key] = { start: e.start, end: end };
            hops = h;
        }
    }
    // One hop, for an app just added to the dock.
    function hopOnce(key) {
        startHop(key);
        settleHop(key);
    }
    // How far the icon is lifted (negative: away from the edge). Up quickly, down with a little
    // weight, a short rest.
    function hopOffset(key) {
        const e = hops[key];
        if (!e || now >= e.end)
            return 0;
        const t = (now - e.start) % hopPeriod;
        const up = tk.bounceMs;
        if (t < up) {
            const k = 1 - t / up;
            return -tk.bounce * (1 - k * k);
        }
        if (t < 2 * up) {
            const k = (t - up) / up;
            return -tk.bounce * (1 - k * k);
        }
        return 0;
    }

    function modelIndex(task, child) {
        return child === undefined ? tasksModel.makeModelIndex(task.index)
                                   : tasksModel.makeModelIndex(task.index, child);
    }

    // Left click: open a pinned app; minimise the focused window; bring an app forward, or cycle
    // through its windows when it already is.
    function activate(task) {
        const m = task.model;
        hideLabel();
        if (m.IsStartup)
            return;
        if (m.IsLauncher) {
            startHop(task.hopKey);
            tasksModel.requestActivate(modelIndex(task));
            return;
        }
        if (m.IsGroupParent) {
            const n = m.ChildCount;
            let activeRow = -1, recentRow = 0, recent = -1;
            for (let i = 0; i < n; i++) {
                const c = modelIndex(task, i);
                if (tasksModel.data(c, TaskManager.AbstractTasksModel.IsActive))
                    activeRow = i;
                const when = tasksModel.data(c, TaskManager.AbstractTasksModel.LastActivated);
                const t = when instanceof Date ? when.getTime() : 0;
                if (t > recent) {
                    recent = t;
                    recentRow = i;
                }
            }
            tasksModel.requestActivate(modelIndex(task, activeRow >= 0 ? (activeRow + 1) % n : recentRow));
        } else if (m.IsActive && !m.IsMinimized) {
            tasksModel.requestToggleMinimized(modelIndex(task));
        } else {
            tasksModel.requestActivate(modelIndex(task));
        }
    }

    function newInstance(task) {
        if (task.model.IsLauncher)
            activate(task);
        else
            tasksModel.requestNewInstance(modelIndex(task));
    }

    // Minimise every window of the app.
    function hide(task) {
        const m = task.model;
        if (m.IsGroupParent) {
            for (let i = 0; i < m.ChildCount; i++) {
                const c = modelIndex(task, i);
                if (!tasksModel.data(c, TaskManager.AbstractTasksModel.IsMinimized))
                    tasksModel.requestToggleMinimized(c);
            }
        } else if (!m.IsMinimized) {
            tasksModel.requestToggleMinimized(modelIndex(task));
        }
    }

    function setPinned(task, pinned) {
        const url = task.model.LauncherUrlWithoutIcon;
        if (pinned)
            tasksModel.requestAddLauncher(url);
        else
            tasksModel.requestRemoveLauncher(url);
    }

    // ---- Dragging an icon: a real drag (see TaskIcon). Over the dock it moves the icon to the
    // cell under the pointer; let go anywhere off the dock and a pinned app leaves it.
    function beginDrag(task) {
        hideLabel();
        dragTask = task;
        dragInside = true;
    }
    function endDrag(task, dropAction, aborted) {
        // Let go anywhere off the dock: the desktop accepts any drop, so the drop action can't
        // tell "dropped off the dock" apart.
        const remove = !aborted && !dragInside && task.pinned;
        task.stopDrag();
        dragTask = null;
        dragInside = false;
        hideLabel();
        if (remove)
            setPinned(task, false);
        tasksModel.syncLaunchers();
    }
    onDragInsideChanged: {
        // Off the dock, a pinned app's label says it will be removed.
        if (dragTask && !dragInside && dragTask.pinned)
            showLabel(dragTask, i18n("Remove"));
        else if (dragTask)
            hideLabel();
    }
    function dragTo(task, point, list) {
        const along = vertical ? point.y : point.x;
        const target = Math.max(0, Math.min(list.count - 1, Math.floor(along / Math.max(1, cellLength))));
        if (target !== task.index)
            tasksModel.move(task.index, target);
    }

    // The file name of a .desktop URL ("applications:org.kde.kate.desktop" and
    // "file:///usr/share/applications/org.kde.kate.desktop" both give "org.kde.kate.desktop").
    function desktopName(url) {
        const s = url.toString();
        return s.substring(Math.max(s.lastIndexOf("/"), s.lastIndexOf(":")) + 1);
    }
    // Pin an app where it was dropped, and give it one hop.
    function addPin(url, at) {
        tasksModel.requestAddLauncher(url);
        const name = desktopName(url);
        for (let row = 0; row < tasksModel.count; row++) {
            const launcher = tasksModel.data(tasksModel.makeModelIndex(row), TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon);
            if (launcher && desktopName(launcher) === name) {
                const to = Math.max(0, Math.min(at, tasksModel.count - 1));
                if (at >= 0 && to !== row)
                    tasksModel.move(row, to);
                tasksModel.syncLaunchers();
                hopOnce(launcher.toString());
                return;
            }
        }
    }

    // ---- The name label / preview card: our own popup rather than a Plasma tooltip, so it shows
    // the moment an icon is hovered. It follows the pointer from icon to icon, and stays while the
    // pointer is over it.
    property Item hoveredTask: null
    property Item labelTask: null

    function setHovered(task, inside) {
        if (inside) {
            hoveredTask = task;
            if (!dragTask && !menuOpen)
                showLabel(task, "");
        } else if (hoveredTask === task) {
            hoveredTask = null;
            hideTimer.restart();
        }
    }
    function showLabel(task, text) {
        // Not while the app hops (just clicked, still starting): it would hop into its own label.
        if (text === "" && hops[task.hopKey])
            return;
        hideTimer.stop();
        const keepExpanded = label.visible && previewCard.expanded && text === "" && task.running;
        task.placeLabelAnchor(tk.labelGap);
        labelTask = task;
        previewCard.task = task;
        previewCard.overrideText = text;
        previewCard.expanded = keepExpanded;
        label.visible = true;
        if (!keepExpanded && text === "" && task.running)
            expandTimer.restart();
        else
            expandTimer.stop();
    }
    function hideLabel() {
        hideTimer.stop();
        expandTimer.stop();
        label.visible = false;
        previewCard.expanded = false;
        previewCard.overrideText = "";
        labelTask = null;
    }
    onLabelTaskChanged: {
        if (!labelTask && label.visible)
            hideLabel();
    }
    Timer {
        id: expandTimer
        interval: root.tk.previewDelay
        onTriggered: {
            if (root.labelTask && root.labelTask.running && root.hoveredTask === root.labelTask)
                previewCard.expanded = true;
        }
    }
    Timer {
        id: hideTimer
        interval: 150
        onTriggered: {
            if (!root.hoveredTask && !previewCard.hovered && !root.dragTask)
                root.hideLabel();
        }
    }
    Connections {
        target: previewCard
        function onHoveredChanged() {
            if (!previewCard.hovered)
                hideTimer.restart();
        }
    }

    PlasmaCore.Dialog {
        id: label
        type: PlasmaCore.Dialog.Tooltip
        flags: Qt.WindowDoesNotAcceptFocus | Qt.WindowStaysOnTopHint
        location: Plasmoid.location
        hideOnWindowDeactivate: false
        visualParent: root.labelTask ? root.labelTask.labelAnchor : null
        visible: false
        onVisibleChanged: previewCard.shown = visible

        mainItem: PreviewCard {
            id: previewCard
            tasksModel: tasksModel
            onDone: root.hideLabel()
        }
    }

    // ---- Right-click menu: a real menu, so it is drawn by the Cove style like every other menu.
    PlasmaExtras.Menu {
        id: contextMenu
        placement: Plasmoid.location === PlasmaCore.Types.TopEdge ? PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
                 : Plasmoid.location === PlasmaCore.Types.LeftEdge ? PlasmaExtras.Menu.RightPosedTopAlignedPopup
                 : Plasmoid.location === PlasmaCore.Types.RightEdge ? PlasmaExtras.Menu.LeftPosedTopAlignedPopup
                 : PlasmaExtras.Menu.TopPosedLeftAlignedPopup
        onStatusChanged: root.menuOpen = status === PlasmaExtras.Menu.Open || status === PlasmaExtras.Menu.Opening
    }
    Component {
        id: menuItemComponent
        PlasmaExtras.MenuItem {}
    }

    function addMenuItem(props, action) {
        const item = menuItemComponent.createObject(contextMenu, props);
        if (action)
            item.clicked.connect(action);
        contextMenu.addMenuItem(item);
        return item;
    }

    function openMenu(task) {
        hideLabel();
        // clearMenuItems() deletes the items it was given, so the old ones need no cleanup here.
        contextMenu.clearMenuItems();

        const m = task.model;
        const running = !m.IsLauncher && !m.IsStartup;
        const pinned = m.IsLauncher || m.HasLauncher;
        const canPin = m.LauncherUrlWithoutIcon && m.LauncherUrlWithoutIcon.toString() !== "";

        if (m.IsGroupParent) {
            for (let i = 0; i < m.ChildCount; i++) {
                const c = modelIndex(task, i);
                addMenuItem({
                    text: tasksModel.data(c, Qt.DisplayRole) || "",
                    icon: tasksModel.data(c, TaskManager.AbstractTasksModel.IsActive) ? "checkmark" : "window-symbolic"
                }, () => tasksModel.requestActivate(c));
            }
            addMenuItem({ separator: true });
        }

        if (!running) {
            addMenuItem({ text: i18n("Open"), icon: "media-playback-start-symbolic" }, () => activate(task));
            if (pinned && canPin) {
                addMenuItem({ separator: true });
                addMenuItem({ text: i18n("Remove from Dock"), icon: "list-remove-symbolic" }, () => setPinned(task, false));
            }
        } else {
            // Plasma reports CanLaunchNewInstance=false for apps that offer their own "new window"
            // action (Firefox, for one), but starting the app again opens a new window for those too.
            addMenuItem({ text: i18n("New Window"), icon: "window-new-symbolic" }, () => tasksModel.requestNewInstance(modelIndex(task)));
            if (canPin)
                addMenuItem({ text: i18n("Keep in Dock"), checkable: true, checked: pinned }, () => setPinned(task, !pinned));
            addMenuItem({ separator: true });
            addMenuItem({ text: i18n("Hide"), icon: "window-minimize-symbolic" }, () => hide(task));
            addMenuItem({ text: i18n("Quit"), icon: "application-exit-symbolic" }, () => tasksModel.requestClose(modelIndex(task)));
        }

        menuTask = task;
        task.placeLabelAnchor(tk.labelGap);
        contextMenu.visualParent = task.labelAnchor;
        contextMenu.openRelative();
    }

    fullRepresentation: Item {
        id: dockArea

        // Each app's cell: as deep as the dock, and cellExtra longer along it; one more while an
        // app is dragged in, for the gap it would land in.
        readonly property int length: (list.count + (root.insertAt >= 0 ? 1 : 0)) * root.cellLength

        Layout.preferredWidth: root.vertical ? -1 : length
        Layout.minimumWidth: root.vertical ? -1 : length
        Layout.maximumWidth: root.vertical ? -1 : length
        Layout.preferredHeight: root.vertical ? length : -1
        Layout.minimumHeight: root.vertical ? length : -1
        Layout.maximumHeight: root.vertical ? length : -1
        Layout.fillHeight: !root.vertical
        Layout.fillWidth: root.vertical

        ListView {
            id: list
            anchors.fill: parent
            orientation: root.vertical ? ListView.Vertical : ListView.Horizontal
            interactive: false
            boundsBehavior: Flickable.StopAtBounds
            model: tasksModel

            delegate: TaskIcon {
                dock: root
                list: list
                cell: root.vertical ? dockArea.width : dockArea.height
                tasksModel: tasksModel
            }

            // Neighbours slide aside when an icon moves, arrives or leaves; a removed app shrinks
            // away.
            displaced: Transition {
                NumberAnimation { properties: "x,y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
            }
            move: Transition {
                NumberAnimation { properties: "x,y"; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
            }
            add: Transition {
                NumberAnimation { property: "scale"; from: 0.4; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutBack }
                NumberAnimation { property: "opacity"; from: 0; to: 1; duration: Kirigami.Units.longDuration }
            }
            remove: Transition {
                NumberAnimation { property: "scale"; to: 0.3; duration: Kirigami.Units.longDuration; easing.type: Easing.InCubic }
                NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.longDuration }
            }
        }

        // Drops: a dock icon being moved; an app (a .desktop file, from the launcher or Files) to
        // pin where it lands; other files onto an app to open them with it.
        DropArea {
            id: drops

            property bool apps: false

            anchors.fill: parent

            // Where a dragged-in app would land. Before the gap opens: the cell boundary nearest
            // the pointer. Once it is open the dock has grown by a cell (and, centred, moved half a
            // cell), so the gap is the cell under the pointer; that keeps it still while the
            // pointer stays in it.
            function slot(drag) {
                const along = (root.vertical ? drag.y : drag.x) / Math.max(1, root.cellLength);
                const s = root.insertAt < 0 ? Math.round(along) : Math.floor(along);
                return Math.max(0, Math.min(list.count, s));
            }
            function taskAt(drag) {
                const p = mapToItem(list.contentItem, drag.x, drag.y);
                return list.itemAt(p.x, p.y);
            }
            function track(drag) {
                if (root.dragTask) {
                    root.dragTo(root.dragTask, mapToItem(list.contentItem, drag.x, drag.y), list);
                } else if (apps) {
                    root.insertAt = slot(drag);
                } else {
                    const t = taskAt(drag);
                    root.dropTarget = t && !t.isStartup ? t : null;
                }
            }

            onEntered: drag => {
                if (root.dragTask) {
                    root.dragInside = true;
                    drag.accept(Qt.MoveAction);
                } else if (drag.hasUrls) {
                    apps = drag.urls.some(u => u.toString().endsWith(".desktop"));
                    drag.accept(Qt.CopyAction);
                } else {
                    drag.accepted = false;
                    return;
                }
                track(drag);
            }
            onPositionChanged: drag => track(drag)
            onExited: {
                if (root.dragTask)
                    root.dragInside = false;
                root.insertAt = -1;
                root.dropTarget = null;
            }
            onDropped: drop => {
                if (root.dragTask) {
                    drop.accept(Qt.MoveAction);
                    return;
                }
                const at = root.insertAt;
                const target = root.dropTarget;
                root.insertAt = -1;
                root.dropTarget = null;
                if (!drop.hasUrls)
                    return;
                const pins = drop.urls.filter(u => u.toString().endsWith(".desktop"));
                if (pins.length > 0)
                    pins.forEach((u, i) => root.addPin(u, at < 0 ? -1 : at + i));
                else if (target)
                    tasksModel.requestOpenUrls(root.modelIndex(target), drop.urls);
                drop.accept(Qt.CopyAction);
            }
        }
    }
}
