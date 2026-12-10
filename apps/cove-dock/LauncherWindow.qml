// The dock's app grid: Cove's launcher card (Launcher.qml from the launcher widget, the same card as
// the top bar's logo menu, so pins and looks are shared) in a window of its own over the whole
// screen. The card opens flush with the dock, lined up with its leading edge; clicking anywhere
// outside it, pressing Escape or running something closes it. The card stands in for the widget, so this window gives it
// what the widget would: Plasma's launcher models (Kicker), the search text and an "expanded" flag.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.layershell as LayerShell
import org.kde.plasma.private.kicker as Kicker
import org.kde.ksvg as KSvg
import org.kde.kirigami as Kirigami

Window {
    id: win

    property Item dock

    function toggle() {
        host.expanded = !host.expanded;
    }

    title: i18n("Apps")
    // The dock's screen (Qt hands QML its own wrapper for each screen).
    screen: Qt.application.screens.find(s => shell.screen && s.name === shell.screen.name) ?? null
    transientParent: null
    color: "transparent"
    flags: Qt.FramelessWindowHint
    visible: false

    // A "dock" to KWin, like the dock: no window animations or corners of its own, and Better Blur
    // keeps to the card's blur region instead of blurring the whole screen.
    LayerShell.Window.scope: "dock"
    LayerShell.Window.layer: LayerShell.Window.LayerOverlay
    LayerShell.Window.anchors: LayerShell.Window.AnchorTop | LayerShell.Window.AnchorBottom | LayerShell.Window.AnchorLeft | LayerShell.Window.AnchorRight
    LayerShell.Window.exclusionZone: -1
    LayerShell.Window.keyboardInteractivity: LayerShell.Window.KeyboardInteractivityExclusive

    // What the card expects of the launcher widget.
    QtObject {
        id: host

        readonly property bool compact: false
        // As long as the dock (a bottom dock), so the card lines up with it at both ends.
        readonly property int fitWidth: win.dock && !win.dock.vertical ? Math.round(win.dock.baseLength) : 0
        property bool expanded: false
        property string query: ""

        readonly property Kicker.RootModel rootModel: Kicker.RootModel {
            autoPopulate: false
            appNameFormat: 0              // name only
            flat: true
            sorted: true
            showSeparators: false
            showTopLevelItems: true
            showAllApps: true
            showAllAppsCategorized: false
            showRecentApps: false
            showRecentDocs: false
            showPowerSession: false
            // Row 0 is then the favourites placeholder and row 1 "All applications", the layout
            // Plasma's own menus rely on.
            showFavoritesPlaceholder: true

            Component.onCompleted: {
                // The client every Cove launcher shares, so pins match the top bar's.
                favoritesModel.initForClient("org.cove.launcher.favorites");
                refresh();
            }
        }

        readonly property Kicker.RunnerModel runnerModel: Kicker.RunnerModel {
            mergeResults: true
            favoritesModel: host.rootModel.favoritesModel
            query: host.query
            onRequestUpdateQuery: text => host.query = text
        }

        readonly property Kicker.RecentUsageModel recentModel: Kicker.RecentUsageModel {
            favoritesModel: host.rootModel.favoritesModel
            ordering: 0                   // most recent first
        }

        readonly property Kicker.SystemModel systemModel: Kicker.SystemModel {
            favoritesModel: host.rootModel.systemFavoritesModel
        }

        // Runs an item (or one of its actions) and closes the card.
        function run(model, index, actionId, argument) {
            if (!model || !model.trigger)
                return;
            model.trigger(index, actionId || "", argument === undefined ? null : argument);
            expanded = false;
        }

        onExpandedChanged: {
            if (expanded) {
                win.visible = true;
                appear.restart();
            } else {
                win.visible = false;
                query = "";
            }
        }
    }

    // Losing the keyboard (another window came forward) closes it too.
    onActiveChanged: {
        if (!active && visible && opened.running === false)
            host.expanded = false;
    }
    // Just opened: not active yet, so don't close on the first focus change.
    Timer {
        id: opened
        interval: 300
    }
    // Each opening is a new surface, so its blur is asked for again once it is up.
    onVisibleChanged: {
        if (visible) {
            opened.restart();
            Qt.callLater(applyShape);
            reshape.restart();
        }
    }
    Timer {
        id: reshape
        interval: 50
        onTriggered: win.applyShape()
    }

    // Click outside the card: close.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: host.expanded = false
    }

    // The card's frame padding, which the card takes back so its footer reaches the glass's edges.
    KSvg.FrameSvgItem {
        id: pads
        visible: false
        imagePath: "dialogs/background"
        readonly property real padLeft: Math.round(margins.left - Math.max(inset.left, 0))
        readonly property real padTop: Math.round(margins.top - Math.max(inset.top, 0))
    }

    Item {
        id: card

        readonly property Item launcher: loader.item
        readonly property real cardWidth: launcher ? launcher.cardWidth : 0
        readonly property real cardHeight: launcher ? launcher.cardHeight : 0

        // Flush with the dock: its leading edge lines up with the glass's leading edge (where the
        // grid button is), on a bottom dock it's as long as the glass too (host.fitWidth), and it
        // stands off the glass by the same gap the glass keeps from the screen edge. Kept on screen. The dock's window sits against the screen's far edge along
        // the dock (see Main.qml), so its coordinates are offset here.
        readonly property real from: win.dock ? 2 * win.dock.gap + win.dock.thickness : 0
        readonly property real start: win.dock
                                      ? win.dock.baseStart + (win.dock.vertical ? win.height - win.dock.height : win.width - win.dock.width)
                                      : 0
        function clampAlong(start, len, size) {
            return Math.round(Math.max(Kirigami.Units.largeSpacing, Math.min(size - len - Kirigami.Units.largeSpacing, start)));
        }
        readonly property string edge: win.dock ? win.dock.edge : "bottom"

        width: cardWidth
        height: cardHeight
        x: edge === "left" ? from : edge === "right" ? win.width - from - width : clampAlong(start, width, win.width)
        y: edge === "bottom" ? win.height - from - height : clampAlong(start, height, win.height)

        // Opens with a short rise out of the dock.
        property real shownAmount: 1
        opacity: shownAmount
        transform: Translate {
            readonly property real d: (1 - card.shownAmount) * Kirigami.Units.gridUnit
            x: card.edge === "left" ? -d : card.edge === "right" ? d : 0
            y: card.edge === "bottom" ? d : 0
        }
        NumberAnimation {
            id: appear
            target: card
            property: "shownAmount"
            from: 0
            to: 1
            duration: Kirigami.Units.longDuration
            easing.type: Easing.OutCubic
        }

        Glass {
            id: glass
            anchors.fill: parent
            imagePath: "dialogs/background"
        }
        // Clicks on the card's own empty space stay on the card.
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
        }
        Loader {
            id: loader
            x: pads.padLeft
            y: pads.padTop
            width: item ? item.Layout.minimumWidth : 0
            height: item ? item.Layout.minimumHeight : 0
            Component.onCompleted: setSource(shell.launcherSource, { applet: host })
        }
    }

    function applyShape() {
        shell.setBlurRegion(win, [Qt.rect(card.x, card.y, card.width, card.height)], [glass.radius]);
    }
    Connections {
        target: card
        function onXChanged() { Qt.callLater(win.applyShape); }
        function onYChanged() { Qt.callLater(win.applyShape); }
        function onWidthChanged() { Qt.callLater(win.applyShape); }
        function onHeightChanged() { Qt.callLater(win.applyShape); }
    }
    Component.onCompleted: Qt.callLater(applyShape)
}
