// Cove dock: the pinned and running apps between the app grid and the trash. Icons stand on the
// dock's glass with no tile of their own; a running app gets a short pill under its icon and the
// focused app a longer, bright one. Hovering shows a soft tile; a running app's hover card shows
// its windows as live previews. Apps hop while they start, and hop a few times when they ask for
// attention. Right-click opens a Cove menu (windows, New Window, Keep in Dock, Close); middle-click
// opens a new window. Drag icons
// to reorder them; drop an app from the launcher to pin it, or files onto an app to open them.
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
    property bool menuOpen: false
    property Item menuTask: null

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

    // ---- Launch hops. Plasma replaces an app's row as it goes from pin to starting to running,
    // so the hop lives here, keyed by the app, and each row draws the same hop from one clock.
    // A hop runs until the app's window shows (finishing the hop in progress), or gives up.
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
    // Up quickly, down with a little weight, a short rest.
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

    // Drag to reorder: move the task under the pointer's cell; the pins are saved on release.
    function dragTo(task, point, list) {
        const cell = (vertical ? list.width : list.height) + tk.cellExtra;
        const along = vertical ? point.y : point.x;
        const target = Math.max(0, Math.min(list.count - 1, Math.floor(along / Math.max(1, cell))));
        if (target !== task.index)
            tasksModel.move(task.index, target);
    }

    function setPinned(task, pinned) {
        const url = task.model.LauncherUrlWithoutIcon;
        if (pinned)
            tasksModel.requestAddLauncher(url);
        else
            tasksModel.requestRemoveLauncher(url);
    }

    // ---- The hover card, shared by every icon (Plasma moves it into the tooltip being shown).
    PreviewCard {
        id: previewCard
        tasksModel: tasksModel
        location: Plasmoid.location
    }

    // ---- Right-click menu: a real menu, so it is drawn by the Cove style like every other menu.
    PlasmaExtras.Menu {
        id: contextMenu
        property var made: []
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
        contextMenu.made.push(item);
        return item;
    }

    function openMenu(task) {
        previewCard.hideFor(task);
        contextMenu.clearMenuItems();
        contextMenu.made.forEach(item => item.destroy());
        contextMenu.made = [];

        const m = task.model;
        const running = !m.IsLauncher && !m.IsStartup;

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

        // Plasma reports CanLaunchNewInstance=false for apps that offer their own "new window"
        // action (Firefox, for one), but starting the app again opens a new window for those too.
        if (!running)
            addMenuItem({ text: i18n("Open"), icon: "media-playback-start-symbolic" }, () => activate(task));
        else
            addMenuItem({ text: i18n("New Window"), icon: "window-new-symbolic" }, () => tasksModel.requestNewInstance(modelIndex(task)));

        const pinned = m.IsLauncher || m.HasLauncher;
        if (m.LauncherUrlWithoutIcon && m.LauncherUrlWithoutIcon.toString() !== "") {
            addMenuItem({ text: i18n("Keep in Dock"), checkable: true, checked: pinned },
                        () => setPinned(task, !pinned));
        }

        if (running) {
            const windows = m.IsGroupParent ? m.ChildCount : 1;
            addMenuItem({ separator: true });
            addMenuItem({
                text: i18np("Close Window", "Close %1 Windows", windows),
                icon: "window-close-symbolic"
            }, () => tasksModel.requestClose(modelIndex(task)));
        }

        menuTask = task;
        contextMenu.visualParent = task;
        contextMenu.openRelative();
    }

    fullRepresentation: Item {
        id: dockArea

        // Each app's cell: as deep as the dock, and cellExtra longer along it.
        readonly property int cell: root.vertical ? width : height
        readonly property int length: list.count * (cell + root.tk.cellExtra)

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
                cell: dockArea.cell
                tasksModel: tasksModel
                previewCard: previewCard
            }

            // Neighbours slide aside when an icon moves, arrives or leaves.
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
                NumberAnimation { property: "opacity"; to: 0; duration: Kirigami.Units.shortDuration }
            }
        }

        // Drop an app (a .desktop file, from the launcher or Files) to pin it, or files onto an
        // app to open them with it.
        DropArea {
            anchors.fill: parent
            onEntered: drag => {
                if (drag.hasUrls)
                    drag.accept(Qt.CopyAction);
                else
                    drag.accepted = false;
            }
            onDropped: drop => {
                if (!drop.hasUrls)
                    return;
                const apps = drop.urls.filter(u => u.toString().endsWith(".desktop"));
                if (apps.length > 0) {
                    apps.forEach(u => tasksModel.requestAddLauncher(u));
                } else {
                    const p = mapToItem(list.contentItem, drop.x, drop.y);
                    const task = list.itemAt(p.x, p.y);
                    if (!task)
                        return;
                    tasksModel.requestOpenUrls(root.modelIndex(task), drop.urls);
                }
                drop.accept(Qt.CopyAction);
            }
        }
    }
}
