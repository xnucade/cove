// Snap layouts (KWin script). While a window is dragged, a small handle waits at the top of its
// screen; bring the pointer up to it and it opens into a bar of layouts. Let go over a zone and
// the window fills it, with a preview of where it lands. Meta+Z opens the same bar for the
// active window, to click (Esc or Meta+Z again closes it).
//
// KWin holds the pointer during a move, so the drag overlay takes no input (outputOnly) and
// hit-tests the cursor itself; the Meta+Z picker is a separate, ordinary popup.
import QtQuick
import org.kde.kwin
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "Layouts.js" as L

Item {
    id: root

    // Cove's tiling gap (theme.tilingGap), from [Script-cove-snap] in kwinrc.
    readonly property int gap: KWin.readConfig("Gap", 8)
    readonly property real reveal: Kirigami.Units.gridUnit * 3.5

    property var dragged: null      // the window being moved
    property var area: Qt.rect(0, 0, 0, 0)
    property bool open: false       // handle opened into the bar
    property var hovered: null      // { layout, zone }
    property var pickerWindow: null // Meta+Z target

    function areaFor(window) {
        return Workspace.clientArea(KWin.MaximizeArea, window);
    }

    function targetRect(target, a) {
        return L.zoneRect(a, L.layouts[target.layout][target.zone], gap);
    }

    function place(window, target, a) {
        if (!window || !target)
            return;
        const r = targetRect(target, a);
        if (window.maximizeMode !== undefined && window.maximizeMode !== 0)
            window.setMaximize(false, false);
        window.frameGeometry = r;
    }

    // ---- dragging ----------------------------------------------------------------------------
    function track(window) {
        if (!window.normalWindow)
            return;
        window.interactiveMoveResizeStarted.connect(() => {
            if (!window.move || !window.resizeable || window.fullScreen)
                return;
            dragged = window;
            area = areaFor(window);
            open = false;
            hovered = null;
            overlay.visible = true;
        });
        window.interactiveMoveResizeStepped.connect(() => {
            if (dragged !== window)
                return;
            area = areaFor(window);
            const c = Workspace.cursorPos;
            const inside = c.x >= area.x && c.x < area.x + area.width;
            open = inside && c.y - area.y < reveal + (open ? dragBar.height : 0);
            if (!open) {
                hovered = null;
                return;
            }
            const p = dragBar.mapFromItem(null, c.x - overlay.x, c.y - overlay.y);
            hovered = dragBar.zoneAt(p.x, p.y);
        });
        window.interactiveMoveResizeFinished.connect(() => {
            if (dragged !== window)
                return;
            const target = hovered, a = area;
            dragged = null;
            open = false;
            hovered = null;
            overlay.visible = false;
            // After KWin has finished its own handling of the move.
            if (target)
                Qt.callLater(() => place(window, target, a));
        });
    }

    Component.onCompleted: Workspace.windows.forEach(track)
    Connections {
        target: Workspace
        function onWindowAdded(window) { track(window); }
        // Another app window coming forward closes the picker (the picker itself isn't a normal window).
        function onWindowActivated(window) {
            if (picker.visible && window && window.normalWindow && window !== root.pickerWindow)
                root.closePicker();
        }
    }

    // ---- Meta+Z ------------------------------------------------------------------------------
    function openPicker() {
        const w = Workspace.activeWindow;
        if (!w || !w.normalWindow || !w.resizeable || w.fullScreen)
            return;
        pickerWindow = w;
        area = areaFor(w);
        hovered = null;
        picker.x = Math.round(area.x + (area.width - pickerBar.implicitWidth) / 2);
        picker.y = Math.round(area.y + Kirigami.Units.gridUnit);
        overlay.visible = true;
        picker.visible = true;
        picker.requestActivate();
        pickerBar.forceActiveFocus();
    }
    function closePicker() {
        picker.visible = false;
        if (!dragged)
            overlay.visible = false;
        pickerWindow = null;
        hovered = null;
    }

    ShortcutHandler {
        name: "Cove Snap Layouts"
        text: "Snap the active window into a layout"
        sequence: "Meta+Z"
        onActivated: picker.visible ? root.closePicker() : root.openPicker()
    }

    // ---- drawing -----------------------------------------------------------------------------
    // Full-screen, see-through, no input: the handle / bar while dragging, and the preview.
    PlasmaCore.Dialog {
        id: overlay
        visible: false
        outputOnly: true
        location: PlasmaCore.Types.Floating
        backgroundHints: PlasmaCore.Types.NoBackground
        type: PlasmaCore.Dialog.OnScreenDisplay
        flags: Qt.FramelessWindowHint | Qt.WindowDoesNotAcceptFocus
        x: Workspace.virtualScreenGeometry.x
        y: Workspace.virtualScreenGeometry.y
        width: Workspace.virtualScreenGeometry.width
        height: Workspace.virtualScreenGeometry.height

        mainItem: Item {
            width: overlay.width
            height: overlay.height

            // Where the window will land.
            Rectangle {
                readonly property var r: root.hovered ? root.targetRect(root.hovered, root.area) : null
                visible: r !== null
                x: r ? r.x - overlay.x : 0
                y: r ? r.y - overlay.y : 0
                width: r ? r.width : 0
                height: r ? r.height : 0
                radius: 16 // radius.window
                color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.18)
                border.width: 2
                border.color: Qt.rgba(Kirigami.Theme.highlightColor.r, Kirigami.Theme.highlightColor.g, Kirigami.Theme.highlightColor.b, 0.7)
                Behavior on x { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                Behavior on y { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                Behavior on width { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
                Behavior on height { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
            }

            // The handle: a short pill at the top of the screen while a window is dragged.
            Rectangle {
                visible: root.dragged !== null
                opacity: root.open ? 0 : 1
                width: Kirigami.Units.gridUnit * 5
                height: 6
                radius: 3
                x: root.area.x - overlay.x + (root.area.width - width) / 2
                y: root.area.y - overlay.y + Kirigami.Units.smallSpacing * 2
                color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.45)
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
            }

            LayoutBar {
                id: dragBar
                visible: root.dragged !== null
                opacity: root.open ? 1 : 0
                scale: root.open ? 1 : 0.9
                transformOrigin: Item.Top
                aspect: root.area.height > 0 ? root.area.width / root.area.height : 16 / 9
                hovered: root.hovered
                width: implicitWidth
                height: implicitHeight
                x: root.area.x - overlay.x + (root.area.width - width) / 2
                y: root.area.y - overlay.y + Kirigami.Units.smallSpacing * 2
                Behavior on opacity { NumberAnimation { duration: Kirigami.Units.shortDuration } }
                Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
            }
        }
    }

    // The Meta+Z picker: the same bar, to click.
    PlasmaCore.Dialog {
        id: picker
        visible: false
        location: PlasmaCore.Types.Floating
        backgroundHints: PlasmaCore.Types.NoBackground
        type: PlasmaCore.Dialog.PopupMenu
        flags: Qt.FramelessWindowHint

        mainItem: LayoutBar {
            id: pickerBar
            interactive: true
            focus: true
            aspect: root.area.height > 0 ? root.area.width / root.area.height : 16 / 9
            hovered: root.hovered
            width: implicitWidth
            height: implicitHeight
            Keys.onEscapePressed: root.closePicker()
            onHoverChanged: (target) => root.hovered = target
            onPicked: (layout, zone) => {
                const w = root.pickerWindow, a = root.area;
                root.closePicker();
                root.place(w, { layout: layout, zone: zone }, a);
            }
        }
    }
}
