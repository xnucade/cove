// Cove dock: the app grid, the pinned and running apps, and the trash on a glass slab at the bottom
// (or a side) of the screen. It is a window of its own above the desktop (a layer-shell surface)
// rather than a Plasma panel, so icons can grow out of the glass under the pointer: the icon under
// it grows most and its neighbours less, the glass lengthens to fit and the spot under the pointer
// stays put. A running app gets a dot on the screen-edge side; icons darken while pressed. Hovering
// shows the app's name in a small label right away; resting on a running app grows the label into
// live previews of its windows. Apps hop while they start or are added, and a few times when they
// ask for attention. Right-click opens a Cove menu; middle-click opens a new window. Drag icons
// along the dock to reorder them, or off it (or onto the trash) to remove them; drop an app from the
// launcher or Files to pin it, files onto an app to open them with it, or onto the trash.
//
// The window spans the dock's screen edge and is deep enough for magnified icons and the preview
// card; it takes clicks only where the dock is (Shell.setInputRegion) and KWin blurs only behind the
// glass (Shell.setBlurRegion). It hides by sliding into the screen edge (dodge: while a window
// overlaps it; autohide: whenever the pointer is away) and comes back from a thin strip at the edge.
// Settings: ~/.config/covedockrc (Cove Appearance). Sizes: the dock group in design/tokens.json.
pragma ComponentBehavior: Bound

import QtQuick
import org.kde.layershell as LayerShell
import org.kde.plasma.extras as PlasmaExtras
import org.kde.kirigami as Kirigami
import org.kde.taskmanager as TaskManager
import "CoveTokens.js" as T

Window {
    id: win

    title: i18n("Dock")
    // The dock's screen (Qt hands QML its own wrapper for each screen).
    screen: Qt.application.screens.find(s => shell.screen && s.name === shell.screen.name) ?? null
    color: "transparent"
    flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
    // Across the dock: fixed. Along it the compositor stretches the window between its anchors.
    width: dock.vertical ? dock.depth : dock.screenGeometry.width
    height: dock.vertical ? dock.screenGeometry.height : dock.depth
    visible: true

    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerTop
    LayerShell.Window.anchors: dock.edge === "left" ? (LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom)
                             : dock.edge === "right" ? (LayerShell.Window.AnchorRight | LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom)
                             : (LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight)
    // Windows keep clear of a dock that never hides; one that hides floats over them.
    LayerShell.Window.exclusionZone: shell.hiding === "never" ? dock.gap + dock.thickness : 0
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityNone
    LayerShell.Window.activateOnShow: false

    Item {
        id: dock

        anchors.fill: parent

        readonly property var tk: T.dock
        readonly property rect screenGeometry: shell.screen ? shell.screen.geometry : Qt.rect(0, 0, 1920, 1080)

        // Which screen edge the dock is on, and the way "away from it" points (icons grow and hop
        // that way).
        readonly property string edge: shell.position === "left" || shell.position === "right" ? shell.position : "bottom"
        readonly property bool vertical: edge !== "bottom"
        readonly property point away: edge === "left" ? Qt.point(1, 0) : edge === "right" ? Qt.point(-1, 0) : Qt.point(0, -1)
        readonly property real alongSize: vertical ? height : width

        // ---- Sizes. thickness: the glass across the dock (Cove Appearance's "size"); gap: from the
        // glass to the screen edge. The icon fills the glass less the dot's room and a margin.
        readonly property int thickness: shell.size > 0 ? shell.size : Math.round(Kirigami.Units.gridUnit * T.space.dockHeight / 18)
        readonly property int gap: T.space.dockGap
        readonly property int iconSize: Math.max(16, thickness - tk.dotRoom - tk.iconMargin)
        readonly property real magnifyScale: shell.magnify ? Math.max(1, shell.magnifyScale > 0 ? shell.magnifyScale : tk.magnifyScale) : 1
        // Icons are drawn once at their biggest and scaled down (see DockItem).
        readonly property int iconRenderSize: Math.ceil(iconSize * magnifyScale)
        readonly property int grow: Math.ceil(iconSize * (magnifyScale - 1))
        // Room past the glass for the biggest icon mid-hop and the preview card beyond it.
        readonly property int cardDepth: vertical ? tk.previewMaxSide * (tk.previewWidth + tk.previewGap) + 4 * Kirigami.Units.gridUnit
                                                  : tk.previewHeight + 6 * Kirigami.Units.gridUnit
        readonly property int depth: gap + thickness + grow + tk.bounce + tk.labelGap + cardDepth

        // A rect `len` long from `along`, `from` px off the screen edge and `deep` px deep.
        function edgeRect(along, len, from, deep) {
            if (edge === "left")
                return Qt.rect(from, along, deep, len);
            if (edge === "right")
                return Qt.rect(width - from - deep, along, deep, len);
            return Qt.rect(along, height - from - deep, len, deep);
        }
        // One slot's cell on the glass.
        function cellRect(start, len) {
            return edgeRect(start, len, gap, thickness);
        }

        // ---- Layout. Slots along the dock: the app grid, a divider, the apps (plus a gap where a
        // dragged-in app would land), a divider, the trash. Each icon's cell is iconSize + iconGap
        // long; a divider's is dividerSpace.
        readonly property int firstAppSlot: 2
        readonly property int appSlots: tasksModel.count + (insertAt >= 0 ? 1 : 0)
        readonly property int endDividerSlot: firstAppSlot + appSlots
        readonly property int trashSlot: endDividerSlot + 1
        readonly property int slotCount: trashSlot + 1
        readonly property real cell: iconSize + tk.iconGap
        readonly property real endPad: tk.endPadding - tk.iconGap / 2
        readonly property real baseLength: 2 * endPad + (slotCount - 2) * cell + 2 * tk.dividerSpace
        readonly property real baseStart: Math.round((alongSize - baseLength) / 2)

        function isDivider(slot) {
            return slot === 1 || slot === endDividerSlot;
        }

        // Whether the pointer is over the dock (see the zone below), and where.
        property bool overZone: false
        function trackPointer() {
            const p = contentHover.point.scenePosition;
            const r = zone.r;
            overZone = contentHover.hovered && p.x >= r.x && p.x < r.x + r.width && p.y >= r.y && p.y < r.y + r.height;
            if (overZone)
                pointer = vertical ? p.y : p.x;
        }

        // Magnification: the pointer's place along the dock, and how far magnification has come in
        // (0..1, eased as the pointer arrives and leaves).
        property real pointer: 0
        readonly property bool magnifying: magnifyScale > 1 && overZone && revealed
                                           && !dragTask && !externalDrag && !menuOpen
        property real magnifyLevel: magnifying ? 1 : 0
        Behavior on magnifyLevel {
            NumberAnimation { duration: dock.tk.magnifyMs; easing.type: Easing.OutCubic }
        }

        // Each slot's start and length along the dock, and how much its icon has grown. An icon
        // grows by a cosine of its distance to the pointer (in cells, out to magnifyRange); every
        // cell grows with its icon, and the row is shifted so the spot under the pointer stays
        // where it is, which spreads the growth to both sides as the dock does it.
        readonly property var layout: computeLayout()
        function computeLayout() {
            const n = slotCount, level = magnifyLevel, range = tk.magnifyRange, p = pointer;
            const starts = new Array(n), lens = new Array(n), factors = new Array(n);
            const first = baseStart + endPad;
            let base = first, at = first, mapped = NaN, most = 1;
            for (let i = 0; i < n; i++) {
                const divider = isDivider(i);
                const b = divider ? tk.dividerSpace : cell;
                let f = 1;
                if (!divider && level > 0) {
                    const d = Math.abs(p - (base + b / 2)) / cell;
                    if (d < range)
                        f = 1 + (magnifyScale - 1) * level * (1 + Math.cos(Math.PI * d / range)) / 2;
                }
                factors[i] = f;
                lens[i] = b * f;
                starts[i] = at;
                if (isNaN(mapped) && p >= base && p < base + b)
                    mapped = at + (p - base) * f;
                most = Math.max(most, f);
                at += lens[i];
                base += b;
            }
            if (isNaN(mapped))
                mapped = p < first ? p : at + (p - base);
            const shift = level > 0 ? p - mapped : 0;
            for (let i = 0; i < n; i++)
                starts[i] += shift;
            return {
                starts: starts,
                lens: lens,
                factors: factors,
                most: most,
                glassStart: Math.round(first + shift - endPad),
                glassEnd: Math.round(at + shift + endPad)
            };
        }

        // The slot under a point along the dock.
        function slotAt(along) {
            for (let i = 0; i < slotCount; i++) {
                if (along < layout.starts[i] + layout.lens[i])
                    return i;
            }
            return slotCount - 1;
        }

        // ---- Hiding. "never": always shown (and windows keep clear of it); "dodge": hidden while
        // a window overlaps it; "autohide": hidden unless the pointer is on it. It stays while
        // anything is happening on it, and comes back when the pointer (or a drag) reaches the
        // strip at the screen edge.
        readonly property string hiding: shell.hiding === "autohide" || shell.hiding === "never" ? shell.hiding : "dodge"
        property bool windowOverlap: false
        readonly property bool keepShown: hiding === "never" || overZone || previewCard.hovered || stripHover.hovered
                                          || dragTask !== null || externalDrag || menuOpen || launcher.visible || peek.running
                                          || (hiding === "dodge" && !windowOverlap)
        property bool revealed: true
        onKeepShownChanged: {
            if (keepShown) {
                hideDelay.stop();
                revealed = true;
            } else {
                hideDelay.restart();
            }
        }
        Timer {
            id: hideDelay
            interval: dock.tk.hideDelay
            onTriggered: {
                if (!dock.keepShown) {
                    dock.hideLabel();
                    dock.revealed = false;
                }
            }
        }
        // A drag reaching the edge strip shows the dock for a moment, long enough to move onto it.
        Timer {
            id: peek
            interval: 1500
        }
        property real hideAmount: revealed ? 0 : 1
        Behavior on hideAmount {
            NumberAnimation { duration: dock.tk.hideMs; easing.type: Easing.InOutCubic }
        }
        // How far the dock has slid into the screen edge (its shadow goes with it).
        readonly property real slide: hideAmount * (gap + thickness + tk.shadowSize)

        // Every window on this screen and desktop, for dodging: does one overlap the dock (at rest)?
        TaskManager.TasksModel {
            id: windowsModel
            groupMode: TaskManager.TasksModel.GroupDisabled
            filterMinimized: true
            filterByScreen: true
            screenGeometry: dock.screenGeometry
            filterByVirtualDesktop: true
            virtualDesktop: desktopInfo.currentDesktop
            filterByActivity: true
            activity: activityInfo.currentActivity

            onDataChanged: Qt.callLater(dock.checkOverlap)
            onCountChanged: Qt.callLater(dock.checkOverlap)
            onModelReset: Qt.callLater(dock.checkOverlap)
        }
        onBaseLengthChanged: Qt.callLater(checkOverlap)
        onHidingChanged: Qt.callLater(checkOverlap)
        function checkOverlap() {
            if (hiding !== "dodge") {
                windowOverlap = false;
                return;
            }
            // The glass on screen. The window sits against the screen's far edge along the dock
            // (anything taking room, like the top bar, is at the near end).
            const g = screenGeometry;
            const r = edgeRect(baseStart, baseLength, gap, thickness);
            const ox = g.x + (edge === "right" ? g.width - win.width : 0);
            const oy = g.y + g.height - win.height;
            const x = ox + r.x, y = oy + r.y;
            let hit = false;
            for (let i = 0; i < windowsModel.count && !hit; i++) {
                const idx = windowsModel.makeModelIndex(i);
                if (!windowsModel.data(idx, TaskManager.AbstractTasksModel.IsWindow))
                    continue;
                const w = windowsModel.data(idx, TaskManager.AbstractTasksModel.Geometry);
                hit = w && w.width > 0 && w.x < x + r.width && w.x + w.width > x && w.y < y + r.height && w.y + w.height > y;
            }
            windowOverlap = hit;
        }

        // ---- The window's shape: clicks only on the dock (and the preview card while it shows
        // previews, with a bridge to it), or on the edge strip while hidden; blur behind the glass
        // and the label.
        readonly property var inputRects: {
            if (!revealed)
                return [edgeRect(baseStart, baseLength, 0, tk.edgeStrip)];
            const rects = [edgeRect(layout.glassStart, layout.glassEnd - layout.glassStart, 0, gap + thickness + Math.ceil(iconSize * (layout.most - 1)))];
            if (labelBox.visible && previewCard.expanded) {
                const r = Qt.rect(labelBox.x, labelBox.y, labelBox.width, labelBox.height);
                const b = tk.labelGap + 4;
                if (edge === "left")
                    rects.push(Qt.rect(r.x - b, r.y, r.width + b, r.height));
                else if (edge === "right")
                    rects.push(Qt.rect(r.x, r.y, r.width + b, r.height));
                else
                    rects.push(Qt.rect(r.x, r.y, r.width, r.height + b));
            }
            return rects;
        }
        readonly property var blurRects: {
            const rects = [], radii = [];
            const dx = -away.x * slide, dy = -away.y * slide;
            if (hideAmount < 1) {
                rects.push(Qt.rect(glass.x + dx, glass.y + dy, glass.width, glass.height));
                radii.push(glass.radius);
            }
            if (labelBox.visible) {
                rects.push(Qt.rect(labelBox.x + dx, labelBox.y + dy, labelBox.width, labelBox.height));
                radii.push(label.radius);
            }
            return { rects: rects, radii: radii };
        }
        function applyShape() {
            shell.setInputRegion(win, inputRects);
            shell.setBlurRegion(win, blurRects.rects, blurRects.radii);
        }
        onInputRectsChanged: Qt.callLater(applyShape)
        onBlurRectsChanged: Qt.callLater(applyShape)
        Component.onCompleted: {
            Qt.callLater(applyShape);
            Qt.callLater(checkOverlap);
            // Starting with nothing keeping it up (an auto-hiding dock), it shows once, then goes.
            if (!keepShown)
                hideDelay.restart();
        }

        // ---- Apps: Plasma's own task model, so pins, grouping and window state behave as in
        // Plasma's task manager. As Plasma's icons-only task manager: one icon per app, a running
        // app takes its pin's place, and the order is the user's. The pins live in covedockrc.
        TaskManager.VirtualDesktopInfo { id: desktopInfo }
        TaskManager.ActivityInfo { id: activityInfo }

        TaskManager.TasksModel {
            id: tasksModel

            virtualDesktop: desktopInfo.currentDesktop
            screenGeometry: dock.screenGeometry
            activity: activityInfo.currentActivity
            filterByVirtualDesktop: false
            filterByScreen: false
            filterByActivity: true

            sortMode: TaskManager.TasksModel.SortManual
            launchInPlace: true
            separateLaunchers: false
            hideActivatedLaunchers: true
            groupMode: TaskManager.TasksModel.GroupApplications
            groupInline: false
            groupingWindowTasksThreshold: -1
            taskReorderingEnabled: true

            property bool adopting: false
            onLauncherListChanged: {
                if (!adopting && JSON.stringify(launcherList) !== JSON.stringify(shell.launchers))
                    shell.launchers = launcherList;
            }
            Component.onCompleted: launcherList = shell.launchers
        }
        Connections {
            target: shell
            function onLaunchersChanged() {
                if (JSON.stringify(tasksModel.launcherList) !== JSON.stringify(shell.launchers))
                    dock.adoptLaunchers();
            }
        }
        // The pins changed outside the dock (another tool wrote covedockrc). Plasma's model keeps
        // running apps where they were, so put every pinned row in the file's order before the
        // model writes its own order back.
        function adoptLaunchers() {
            tasksModel.adopting = true;
            tasksModel.launcherList = shell.launchers;
            let to = 0;
            for (const url of shell.launchers) {
                const name = desktopName(url);
                for (let row = to; row < tasksModel.count; row++) {
                    const launcher = tasksModel.data(tasksModel.makeModelIndex(row), TaskManager.AbstractTasksModel.LauncherUrlWithoutIcon);
                    if (launcher && desktopName(launcher) === name) {
                        if (row !== to)
                            tasksModel.move(row, to);
                        to++;
                        break;
                    }
                }
            }
            tasksModel.syncLaunchers();
            tasksModel.adopting = false;
            if (JSON.stringify(tasksModel.launcherList) !== JSON.stringify(shell.launchers))
                shell.launchers = tasksModel.launcherList;
        }

        // ---- Hops. Plasma replaces an app's row as it goes from pin to starting to running, so
        // the hop lives here, keyed by the app, and each row draws the same hop from one clock. A
        // launch hop runs until the app's window shows (finishing the hop in progress), or gives up.
        readonly property int hopPeriod: tk.bounceMs * 2 + Math.round(tk.bounceMs / 3)
        property var hops: ({})      // app key -> { start, end } in ms
        property int hopCount: 0
        property real now: 0

        FrameAnimation {
            running: dock.hopCount > 0
            onTriggered: {
                dock.now = Date.now();
                const keep = {};
                let n = 0;
                for (const key in dock.hops) {
                    if (dock.hops[key].end > dock.now) {
                        keep[key] = dock.hops[key];
                        n++;
                    }
                }
                if (n !== dock.hopCount) {
                    dock.hops = keep;
                    dock.hopCount = n;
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

        // Left click: open a pinned app; minimise the focused window; bring an app forward, or
        // cycle through its windows when it already is.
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
        // place under the pointer; let go off the dock, or on the trash, and a pinned app leaves.
        property Item dragTask: null
        property bool dragInside: false
        // Where a dragged-in app would land (-1: nowhere); the app that dropped files would open
        // with; whether a drag is over the trash; whether something from outside is being dragged
        // over the dock.
        property int insertAt: -1
        property Item dropTarget: null
        property bool trashTarget: false
        property bool externalDrag: false
        // Removing by drag: off the dock, or onto the trash.
        readonly property bool dragRemoves: dragTask !== null && dragTask.pinned && (!dragInside || trashTarget)

        function beginDrag(task) {
            hideLabel();
            dragTask = task;
            dragInside = true;
        }
        function endDrag(task, dropAction, aborted) {
            // Let go anywhere off the dock: the desktop accepts any drop, so the drop action can't
            // tell "dropped off the dock" apart.
            const remove = !aborted && dragRemoves && dragTask === task;
            task.stopDrag();
            dragTask = null;
            dragInside = false;
            trashTarget = false;
            hideLabel();
            if (remove)
                setPinned(task, false);
            tasksModel.syncLaunchers();
        }
        onDragRemovesChanged: {
            // A pinned app's label says it will be removed.
            if (dragTask && dragRemoves)
                showLabel(dragTask, i18n("Remove from Dock"));
            else if (dragTask)
                hideLabel();
        }
        function dragTo(task, along) {
            const s = slotAt(along);
            trashTarget = s === trashSlot;
            if (trashTarget)
                return;
            const target = Math.max(0, Math.min(tasksModel.count - 1, s - firstAppSlot));
            if (target !== task.index)
                tasksModel.move(task.index, target);
        }

        // The file name of a .desktop URL ("applications:org.kde.kate.desktop" and
        // "file:///usr/share/applications/org.kde.kate.desktop" both give "org.kde.kate.desktop").
        function desktopName(url) {
            const s = url.toString();
            return s.substring(Math.max(s.lastIndexOf("/"), s.lastIndexOf(":")) + 1);
        }
        function isApp(url) {
            return url.toString().endsWith(".desktop");
        }
        // Installed apps (from the launcher) can't go to the trash; files can.
        function trashable(url) {
            const s = url.toString();
            return !s.startsWith("applications:") && !s.startsWith("file:///usr/");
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

        // ---- The name label / preview card. It shows the moment an icon is hovered and follows
        // the pointer from icon to icon (riding on the magnified icon), and stays while the
        // pointer is over it.
        property Item hoveredTask: null
        property Item labelTask: null
        property bool labelShown: false

        function setHovered(task, inside) {
            if (inside) {
                hoveredTask = task;
                if (!dragTask && !menuOpen)
                    showLabel(task, "");
            } else if (hoveredTask === task) {
                hoveredTask = null;
                labelHide.restart();
            }
        }
        function showLabel(task, text) {
            // Not while the app hops (just clicked, still starting): it would hop into its label.
            if (text === "" && task.hopKey && hops[task.hopKey])
                return;
            labelHide.stop();
            const keepExpanded = labelShown && previewCard.expanded && text === "" && task.running && labelTask === task;
            labelTask = task;
            previewCard.task = task;
            // The grid and the trash have no app behind them: just their name.
            previewCard.overrideText = text !== "" ? text : (task.model === undefined ? task.appName : "");
            previewCard.expanded = keepExpanded;
            labelShown = true;
            if (!keepExpanded && text === "" && task.running)
                expandTimer.restart();
            else
                expandTimer.stop();
        }
        function hideLabel() {
            labelHide.stop();
            expandTimer.stop();
            labelShown = false;
            previewCard.expanded = false;
            previewCard.overrideText = "";
        }
        onLabelTaskChanged: {
            if (!labelTask && labelShown)
                hideLabel();
        }
        Timer {
            id: expandTimer
            interval: dock.tk.previewDelay
            onTriggered: {
                if (dock.labelTask && dock.labelTask.running && dock.hoveredTask === dock.labelTask)
                    previewCard.expanded = true;
            }
        }
        Timer {
            id: labelHide
            interval: 150
            onTriggered: {
                if (!dock.hoveredTask && !previewCard.hovered && !dock.dragTask)
                    dock.hideLabel();
            }
        }
        Connections {
            target: previewCard
            function onHoveredChanged() {
                if (!previewCard.hovered)
                    labelHide.restart();
            }
        }

        // ---- Right-click menu: a real menu, so it is drawn by the Cove style like every other.
        property bool menuOpen: false
        property Item menuTask: null

        PlasmaExtras.Menu {
            id: contextMenu
            visualParent: menuAnchor
            placement: dock.edge === "left" ? PlasmaExtras.Menu.RightPosedTopAlignedPopup
                     : dock.edge === "right" ? PlasmaExtras.Menu.LeftPosedTopAlignedPopup
                     : PlasmaExtras.Menu.TopPosedLeftAlignedPopup
            onStatusChanged: {
                dock.menuOpen = status === PlasmaExtras.Menu.Open || status === PlasmaExtras.Menu.Opening;
                if (!dock.menuOpen)
                    dock.menuTask = null;
            }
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
        function popupMenu(item) {
            menuTask = item;
            contextMenu.openRelative();
        }

        function openMenu(task) {
            hideLabel();
            // clearMenuItems() deletes the items it was given, so the old ones need no cleanup.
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
                // Plasma reports CanLaunchNewInstance=false for apps that offer their own "new
                // window" action (Firefox, for one), but starting the app again opens a new window
                // for those too.
                addMenuItem({ text: i18n("New Window"), icon: "window-new-symbolic" }, () => tasksModel.requestNewInstance(modelIndex(task)));
                if (canPin)
                    addMenuItem({ text: i18n("Keep in Dock"), checkable: true, checked: pinned }, () => setPinned(task, !pinned));
                addMenuItem({ separator: true });
                addMenuItem({ text: i18n("Hide"), icon: "window-minimize-symbolic" }, () => hide(task));
                addMenuItem({ text: i18n("Quit"), icon: "application-exit-symbolic" }, () => tasksModel.requestClose(modelIndex(task)));
            }
            popupMenu(task);
        }

        function openTrashMenu() {
            hideLabel();
            contextMenu.clearMenuItems();
            addMenuItem({ text: i18n("Open"), icon: "folder-open-symbolic" }, () => shell.openTrash());
            addMenuItem({ separator: true });
            addMenuItem({ text: i18n("Empty Trash…"), icon: "edit-delete-symbolic", enabled: shell.trashFull }, () => shell.emptyTrash());
            popupMenu(trash);
        }

        // ---- The dock itself. Everything in here slides into the screen edge when hidden.
        Item {
            id: content
            anchors.fill: parent
            transform: Translate {
                x: -dock.away.x * dock.slide
                y: -dock.away.y * dock.slide
            }

            // Where the pointer is over the dock: the glass, out to the screen edge and up to the
            // top of the grown icons.
            Item {
                id: zone
                readonly property rect r: dock.edgeRect(dock.layout.glassStart, dock.layout.glassEnd - dock.layout.glassStart,
                                                        0, dock.gap + dock.thickness + Math.ceil(dock.iconSize * (dock.layout.most - 1)))
                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }
            // Hover is watched from here rather than on the zone itself: the icons' click areas
            // sit on top of the zone and would take its hover.
            HoverHandler {
                id: contentHover
                onPointChanged: dock.trackPointer()
                onHoveredChanged: dock.trackPointer()
            }

            // The slab, lengthening with the magnified icons. It slides with the row when apps
            // come and go.
            Glass {
                id: glass
                readonly property rect r: dock.edgeRect(dock.layout.glassStart, dock.layout.glassEnd - dock.layout.glassStart, dock.gap, dock.thickness)
                x: r.x
                y: r.y
                width: r.width
                height: r.height
                imagePath: "solid/widgets/panel-background"
            }

            // Hairline dividers after the app grid and before the trash.
            Repeater {
                model: [1, dock.endDividerSlot]
                delegate: Rectangle {
                    required property int modelData
                    readonly property rect c: dock.cellRect(dock.layout.starts[modelData] ?? 0, dock.layout.lens[modelData] ?? 0)
                    readonly property real length: Math.round(dock.iconSize * dock.tk.dividerLength)
                    x: dock.vertical ? c.x + (c.width - length) / 2 : Math.round(c.x + c.width / 2)
                    y: dock.vertical ? Math.round(c.y + c.height / 2) : c.y + (c.height - length) / 2
                    width: dock.vertical ? length : 1
                    height: dock.vertical ? 1 : length
                    color: Qt.alpha(Kirigami.Theme.textColor, dock.tk.dividerAlpha)
                }
            }

            DockItem {
                id: gridButton
                dock: dock
                slot: 0
                iconSource: "view-app-grid-symbolic"
                appName: i18n("Apps")
                highlighted: launcher.visible
                Connections {
                    target: gridButton.mouse
                    function onClicked(mouse) {
                        if (mouse.button === Qt.LeftButton)
                            launcher.toggle();
                    }
                }
            }

            Repeater {
                model: tasksModel
                delegate: TaskIcon {
                    dock: dock
                    tasksModel: tasksModel
                }
            }

            DockItem {
                id: trash
                dock: dock
                slot: dock.trashSlot
                iconSource: shell.trashFull ? "user-trash-full" : "user-trash"
                appName: i18n("Trash")
                highlighted: dock.trashTarget || (dock.menuOpen && dock.menuTask === trash)
                Connections {
                    target: trash.mouse
                    function onClicked(mouse) {
                        if (mouse.button === Qt.LeftButton)
                            shell.openTrash();
                        else if (mouse.button === Qt.RightButton)
                            dock.openTrashMenu();
                    }
                }
            }

            // Menus open from the icon they belong to.
            Item {
                id: menuAnchor
                readonly property Item item: dock.menuTask
                readonly property rect r: item ? dock.edgeRect(item.centre - item.size / 2, item.size, dock.gap + dock.tk.dotRoom, item.size + dock.tk.labelGap / 2)
                                               : Qt.rect(0, 0, 1, 1)
                x: r.x
                y: r.y
                width: r.width
                height: r.height
            }

            // Drops: a dock icon being moved; an app (a .desktop file, from the launcher or Files)
            // to pin where it lands; files onto an app to open them with it, or onto the trash.
            DropArea {
                id: drops

                property bool apps: false
                property bool trashing: false

                anchors.fill: zone

                function along(drag) {
                    const p = mapToItem(content, drag.x, drag.y);
                    return dock.vertical ? p.y : p.x;
                }
                // Where a dragged-in app would land. Before the gap opens: the place between icons
                // nearest the pointer. Once it is open, the gap is the place under the pointer, so
                // it keeps still while the pointer stays in it.
                function slot(a) {
                    const first = dock.layout.starts[dock.firstAppSlot];
                    const s = dock.insertAt < 0 ? Math.round((a - first) / dock.cell) : dock.slotAt(a) - dock.firstAppSlot;
                    return Math.max(0, Math.min(tasksModel.count, s));
                }
                function track(drag) {
                    const a = along(drag);
                    if (dock.dragTask) {
                        dock.dragTo(dock.dragTask, a);
                        return;
                    }
                    const s = dock.slotAt(a);
                    dock.trashTarget = trashing && s === dock.trashSlot;
                    if (dock.trashTarget) {
                        dock.insertAt = -1;
                        dock.dropTarget = null;
                    } else if (apps) {
                        dock.insertAt = slot(a);
                    } else {
                        const t = repeaterTaskAt(s);
                        dock.dropTarget = t && !t.isStartup ? t : null;
                    }
                }
                function repeaterTaskAt(s) {
                    const row = s - dock.firstAppSlot;
                    if (row < 0 || row >= tasksModel.count)
                        return null;
                    for (let i = 0; i < content.children.length; i++) {
                        const c = content.children[i];
                        if (c.hopKey !== undefined && c.index === row)
                            return c;
                    }
                    return null;
                }

                onEntered: drag => {
                    if (dock.dragTask) {
                        dock.dragInside = true;
                        drag.accept(Qt.MoveAction);
                    } else if (drag.hasUrls) {
                        apps = drag.urls.some(u => dock.isApp(u));
                        trashing = drag.urls.some(u => dock.trashable(u));
                        dock.externalDrag = true;
                        drag.accept(Qt.CopyAction);
                    } else {
                        drag.accepted = false;
                        return;
                    }
                    track(drag);
                }
                onPositionChanged: drag => track(drag)
                onExited: {
                    if (dock.dragTask)
                        dock.dragInside = false;
                    dock.insertAt = -1;
                    dock.dropTarget = null;
                    dock.trashTarget = false;
                    dock.externalDrag = false;
                }
                onDropped: drop => {
                    if (dock.dragTask) {
                        drop.accept(Qt.MoveAction);
                        return;
                    }
                    const at = dock.insertAt;
                    const target = dock.dropTarget;
                    const toTrash = dock.trashTarget;
                    dock.insertAt = -1;
                    dock.dropTarget = null;
                    dock.trashTarget = false;
                    dock.externalDrag = false;
                    if (!drop.hasUrls)
                        return;
                    if (toTrash) {
                        shell.trash(drop.urls.filter(u => dock.trashable(u)));
                        drop.accept(Qt.MoveAction);
                        return;
                    }
                    const pins = drop.urls.filter(u => dock.isApp(u));
                    if (pins.length > 0)
                        pins.forEach((u, i) => dock.addPin(u, at < 0 ? -1 : at + i));
                    else if (target)
                        tasksModel.requestOpenUrls(dock.modelIndex(target), drop.urls);
                    drop.accept(Qt.CopyAction);
                }
            }

            // The label, riding just past the icon it names.
            Item {
                id: labelBox

                readonly property Item task: dock.labelTask
                readonly property real from: task ? dock.gap + dock.tk.dotRoom + task.size + dock.tk.labelGap : 0
                readonly property real centre: task ? task.centre : 0
                function clampAlong(start, len) {
                    return Math.round(Math.max(8, Math.min(dock.alongSize - len - 8, start)));
                }

                width: previewCard.width + label.margins.left + label.margins.right
                height: previewCard.height + label.margins.top + label.margins.bottom
                x: dock.edge === "left" ? from
                 : dock.edge === "right" ? dock.width - from - width
                 : clampAlong(centre - width / 2, width)
                y: dock.vertical ? clampAlong(centre - height / 2, height) : dock.height - from - height

                opacity: dock.labelShown && task ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }

                Glass {
                    id: label
                    anchors.fill: parent
                    imagePath: "solid/widgets/tooltip"
                }
                PreviewCard {
                    id: previewCard
                    x: label.margins.left
                    y: label.margins.top
                    tasksModel: tasksModel
                    shown: labelBox.visible
                    maxColumns: dock.vertical ? dock.tk.previewMaxSide : dock.tk.previewMax
                    onDone: dock.hideLabel()
                }
            }
        }

        // The strip at the screen edge that brings a hidden dock back (by pointer or by drag).
        Item {
            id: strip
            readonly property rect r: dock.edgeRect(dock.baseStart, dock.baseLength, 0, Math.max(1, dock.tk.edgeStrip))
            x: r.x
            y: r.y
            width: r.width
            height: r.height
            enabled: !dock.revealed

            HoverHandler {
                id: stripHover
            }
            DropArea {
                anchors.fill: parent
                onEntered: drag => {
                    peek.restart();
                    drag.accepted = false;
                }
            }
        }
    }

    // The app grid: Cove's launcher card, over everything, opened from the dock's grid button.
    LauncherWindow {
        id: launcher
        dock: dock
        anchorItem: gridButton
    }
}
