// Cove launcher: a search field, pinned apps, recent files and apps, every app A to Z, and the
// account and power buttons at the bottom. One widget serves both places: the dock's app grid and,
// with the "compact" setting, the logo menu in the top bar. Pins are shared by every copy.
// App data comes from Plasma's launcher models (the same ones its own menus use).
// Sizes and alphas: the launcher group in design/tokens.json (CoveTokens.js).
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.private.kicker as Kicker
import org.kde.kirigami as Kirigami

PlasmoidItem {
    id: root

    readonly property bool compact: Plasmoid.configuration.compact
    // What the search field holds; the runner model searches for it.
    property string query: ""

    readonly property Kicker.RootModel rootModel: Kicker.RootModel {
        autoPopulate: false
        appletInterface: root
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
            // One client for every Cove launcher, so a pin made in the dock shows in the top bar too.
            favoritesModel.initForClient("org.cove.launcher.favorites");
            if (!Plasmoid.configuration.favoritesPortedToKAstats) {
                if (favoritesModel.count < 1)
                    favoritesModel.portOldFavorites(Plasmoid.configuration.favorites);
                Plasmoid.configuration.favoritesPortedToKAstats = true;
            }
            refresh();
        }
    }

    readonly property Kicker.RunnerModel runnerModel: Kicker.RunnerModel {
        appletInterface: root
        mergeResults: true
        favoritesModel: root.rootModel.favoritesModel
        query: root.query
        onRequestUpdateQuery: text => root.query = text
    }

    readonly property Kicker.RecentUsageModel recentModel: Kicker.RecentUsageModel {
        favoritesModel: root.rootModel.favoritesModel
        ordering: 0                   // most recent first
    }

    readonly property Kicker.SystemModel systemModel: Kicker.SystemModel {
        favoritesModel: root.rootModel.systemFavoritesModel
    }

    // Runs an item (or one of its actions) and closes the launcher.
    function run(model, index, actionId, argument) {
        if (!model || !model.trigger)
            return;
        model.trigger(index, actionId || "", argument === undefined ? null : argument);
        root.expanded = false;
    }

    Plasmoid.icon: Plasmoid.configuration.icon
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true
    toolTipMainText: i18n("Apps")
    toolTipSubText: i18n("Search, pinned apps and everything installed")
    toolTipTextFormat: Text.PlainText
    // Always a popup, never drawn inline on the panel.
    switchWidth: Kirigami.Units.gridUnit * 80
    switchHeight: Kirigami.Units.gridUnit * 80

    compactRepresentation: MouseArea {
        id: button

        property bool wasExpanded: false
        readonly property bool vertical: Plasmoid.formFactor === PlasmaCore.Types.Vertical

        Layout.minimumWidth: vertical ? -1 : height
        Layout.minimumHeight: vertical ? width : -1
        Layout.preferredWidth: Layout.minimumWidth
        Layout.preferredHeight: Layout.minimumHeight

        hoverEnabled: true
        acceptedButtons: Qt.LeftButton
        Accessible.name: Plasmoid.title
        Accessible.role: Accessible.Button

        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded

        Kirigami.Icon {
            anchors.fill: parent
            source: Plasmoid.icon
            active: button.containsMouse || root.expanded
            // A small press-in, the same feel as the tiles inside.
            scale: button.pressed ? 0.88 : 1
            Behavior on scale { NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic } }
        }
    }

    fullRepresentation: Launcher {
        applet: root
    }
}
