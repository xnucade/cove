// The launcher card. A rounded search field on top, then one of three pages that slide and fade
// into each other: Home (pinned apps and recent items), All apps (A to Z) and search results.
// The account and the files, settings and power buttons sit on a footer band at the bottom.
// The search field keeps the keyboard: typing searches, the arrows move the selection on the page
// that is showing and Enter opens it.
pragma ComponentBehavior: Bound

import QtCore
import QtQuick
import QtQuick.Layouts
import QtQml
import org.kde.plasma.components as PC3
import org.kde.plasma.extras as PlasmaExtras
import org.kde.ksvg as KSvg
import org.kde.kirigami as Kirigami
import org.kde.coreaddons as KCoreAddons
import org.kde.kcmutils as KCM
import "CoveTokens.js" as T

Item {
    id: launcher

    required property var applet

    readonly property var tk: T.launcher
    readonly property bool compact: applet.compact
    // A width to fill exactly (the dock's grid passes the dock's length, so the card lines up
    // with it at both ends): as many tile columns as fit, stretched to fill, never fewer than the
    // compact card's. 0: the usual width.
    readonly property int fitWidth: applet.fitWidth ?? 0
    readonly property int fitInner: fitWidth - 2 * tk.padding
    readonly property int columns: fitWidth > 0 ? Math.max(tk.compactColumns, Math.floor(fitInner / tk.tileWidth))
                                   : compact ? tk.compactColumns : tk.columns
    readonly property int pinnedRows: compact ? tk.compactPinnedRows : tk.pinnedRows
    readonly property int recentColumns: compact ? 1 : 2
    readonly property int recentRows: compact ? tk.compactRecentRows : tk.recentRows
    readonly property int innerWidth: Math.max(columns * tk.tileWidth, fitWidth > 0 ? fitInner : 0)
    readonly property int bodyHeight: tk.headerHeight + pinnedRows * tk.tileHeight + tk.sectionGap
                                      + tk.headerHeight + recentRows * tk.rowHeight

    // "home" or "apps"; any text in the search field shows the results instead.
    property string page: "home"
    readonly property string shownPage: applet.query.length > 0 ? "search" : page

    // The card reaches the popup's rounded edges (the footer band runs to them), so the popup's
    // own padding is taken back here and the launcher's padding is used instead.
    KSvg.FrameSvgItem {
        id: frame
        visible: false
        imagePath: "dialogs/background"
        readonly property real padLeft: Math.round(margins.left - Math.max(inset.left, 0))
        readonly property real padRight: Math.round(margins.right - Math.max(inset.right, 0))
        readonly property real padTop: Math.round(margins.top - Math.max(inset.top, 0))
        readonly property real padBottom: Math.round(margins.bottom - Math.max(inset.bottom, 0))
    }

    readonly property int cardWidth: innerWidth + 2 * tk.padding
    readonly property int cardHeight: tk.padding + tk.fieldHeight + tk.sectionGap + bodyHeight + tk.padding
                                      + footer.implicitHeight
    Layout.minimumWidth: cardWidth - frame.padLeft - frame.padRight
    Layout.maximumWidth: Layout.minimumWidth
    Layout.preferredWidth: Layout.minimumWidth
    Layout.minimumHeight: cardHeight - frame.padTop - frame.padBottom
    Layout.maximumHeight: Layout.minimumHeight
    Layout.preferredHeight: Layout.minimumHeight

    KCoreAddons.KUser {
        id: kuser
    }

    // Kicker's "All applications" list. modelForRow() isn't a binding source, so it is looked up
    // again whenever the root model refreshes (apps installed or removed).
    property int appsRow: 1
    readonly property var appsModel: applet.rootModel.modelForRow(appsRow)
    Connections {
        target: launcher.applet.rootModel
        function onRefreshed() { launcher.appsRowChanged(); }
    }

    function reset() {
        search.text = "";
        page = "home";
        pinnedView.currentIndex = -1;
        recentView.currentIndex = -1;
        appsView.currentIndex = -1;
        pinnedView.positionViewAtBeginning();
        recentView.positionViewAtBeginning();
        appsView.positionViewAtBeginning();
    }

    Connections {
        target: launcher.applet
        function onExpandedChanged() {
            if (launcher.applet.expanded)
                search.forceActiveFocus(Qt.ShortcutFocusReason);
            else
                launcher.reset();
        }
        function onQueryChanged() {
            if (search.text !== launcher.applet.query)
                search.text = launcher.applet.query;
        }
    }

    onPageChanged: {
        pinnedView.currentIndex = -1;
        recentView.currentIndex = -1;
        appsView.currentIndex = -1;
        search.forceActiveFocus();
    }

    // ---- Keyboard: the search field keeps focus and drives the page that is showing.
    function navigate(key) {
        if (shownPage === "search") {
            if (key === Qt.Key_Down) searchView.incrementCurrentIndex();
            else if (key === Qt.Key_Up) searchView.decrementCurrentIndex();
            else return false;
            return true;
        }
        if (shownPage === "apps") {
            if (appsView.currentIndex < 0) appsView.currentIndex = 0;
            else if (key === Qt.Key_Down) appsView.incrementCurrentIndex();
            else if (key === Qt.Key_Up) appsView.decrementCurrentIndex();
            else return false;
            return true;
        }
        // Home: the pinned grid, then down into the recent items and back.
        if (recentView.currentIndex >= 0) {
            if (key === Qt.Key_Up && recentView.currentIndex < recentColumns) {
                recentView.currentIndex = -1;
                pinnedView.currentIndex = Math.max(0, pinnedView.count - 1);
            } else if (key === Qt.Key_Up) recentView.moveCurrentIndexUp();
            else if (key === Qt.Key_Down) recentView.moveCurrentIndexDown();
            else if (key === Qt.Key_Left) recentView.moveCurrentIndexLeft();
            else if (key === Qt.Key_Right) recentView.moveCurrentIndexRight();
            return true;
        }
        if (pinnedView.currentIndex < 0) {
            if (pinnedView.count > 0) pinnedView.currentIndex = 0;
            else if (recentView.count > 0) recentView.currentIndex = 0;
            return true;
        }
        const last = pinnedView.currentIndex + columns >= pinnedView.count;
        if (key === Qt.Key_Down && last && recentView.count > 0) {
            pinnedView.currentIndex = -1;
            recentView.currentIndex = 0;
        } else if (key === Qt.Key_Down) pinnedView.moveCurrentIndexDown();
        else if (key === Qt.Key_Up) pinnedView.moveCurrentIndexUp();
        else if (key === Qt.Key_Left) pinnedView.moveCurrentIndexLeft();
        else if (key === Qt.Key_Right) pinnedView.moveCurrentIndexRight();
        return true;
    }

    function activateCurrent() {
        if (shownPage === "search") {
            if (searchView.count > 0)
                applet.run(searchView.model, Math.max(0, searchView.currentIndex));
        } else if (shownPage === "apps") {
            if (appsView.currentIndex >= 0)
                applet.run(appsModel, appsView.currentIndex);
        } else if (pinnedView.currentIndex >= 0) {
            applet.run(pinnedView.model, pinnedView.currentIndex);
        } else if (recentView.currentIndex >= 0) {
            applet.run(recentView.model, recentView.currentIndex);
        }
    }

    // ---- Right-click menu for any item: pin / unpin, then the item's own actions.
    property var menuEntries: []
    property var menuModel: null
    property int menuIndex: -1
    property string menuFavoriteId: ""

    function openMenu(item, model, index, data, x, y) {
        const favorites = applet.rootModel.favoritesModel;
        const id = data.favoriteId ? String(data.favoriteId) : "";
        let entries = [];
        if (id.length > 0) {
            entries.push(favorites.isFavorite(id)
                ? { text: i18n("Unpin"), icon: "window-unpin", kind: "unpin" }
                : { text: i18n("Pin to Home"), icon: "window-pin", kind: "pin" });
        }
        const actions = data.hasActionList ? Array.from(data.actionList || []) : [];
        if (actions.length > 0) {
            if (entries.length > 0)
                entries.push({ type: "separator" });
            entries = entries.concat(actions);
        }
        if (entries.length === 0)
            return;
        menuModel = model;
        menuIndex = index;
        menuFavoriteId = id;
        menuEntries = entries;
        itemMenu.visualParent = item;
        itemMenu.open(x, y);
    }

    function runMenuEntry(entry) {
        const favorites = applet.rootModel.favoritesModel;
        if (entry.kind === "pin") {
            favorites.addFavorite(menuFavoriteId);
        } else if (entry.kind === "unpin") {
            favorites.removeFavorite(menuFavoriteId);
        } else if (menuModel && menuModel.trigger) {
            menuModel.trigger(menuIndex, entry.actionId, entry.actionArgument);
            applet.expanded = false;
        }
    }

    PlasmaExtras.Menu {
        id: itemMenu
        placement: PlasmaExtras.Menu.BottomPosedLeftAlignedPopup
    }
    Instantiator {
        model: launcher.menuEntries
        delegate: PlasmaExtras.MenuItem {
            required property var modelData
            text: modelData.text ?? ""
            icon: modelData.icon ?? null
            separator: modelData.type === "separator"
            section: modelData.type === "title"
            enabled: modelData.type !== "title" && (modelData.enabled ?? true)
            onClicked: launcher.runMenuEntry(modelData)
        }
        onObjectAdded: (index, object) => itemMenu.addMenuItem(object)
        onObjectRemoved: (index, object) => itemMenu.removeMenuItem(object)
    }

    PlasmaExtras.Menu {
        id: powerMenu
        placement: PlasmaExtras.Menu.TopPosedRightAlignedPopup
    }
    Instantiator {
        model: launcher.applet.systemModel
        delegate: PlasmaExtras.MenuItem {
            required property int index
            required property var model
            text: model.display
            icon: model.decoration
            onClicked: {
                launcher.applet.systemModel.trigger(index, "", null);
                launcher.applet.expanded = false;
            }
        }
        onObjectAdded: (index, object) => powerMenu.addMenuItem(object)
        onObjectRemoved: (index, object) => powerMenu.removeMenuItem(object)
    }

    // ---- Pieces shared by the pages
    component Title: PC3.Label {
        textFormat: Text.PlainText
        font.weight: Font.DemiBold
        font.pointSize: Kirigami.Theme.defaultFont.pointSize * 1.05
    }

    component Placeholder: PC3.Label {
        anchors.centerIn: parent
        width: parent.width - 40
        horizontalAlignment: Text.AlignHCenter
        wrapMode: Text.WordWrap
        textFormat: Text.PlainText
        opacity: 0.55
    }

    // A page that fades and slides in from `offset` (x) or `rise` (y) when it is the one showing.
    component Page: Item {
        property bool shown: false
        property real offset: 0
        property real rise: 0
        anchors.fill: parent
        opacity: shown ? 1 : 0
        visible: opacity > 0
        enabled: shown
        transform: Translate {
            x: shown ? 0 : offset
            y: shown ? 0 : rise
            Behavior on x { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
        }
        Behavior on opacity { NumberAnimation { duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic } }
    }

    // ---- Layout
    Item {
        id: card
        anchors.fill: parent
        anchors.leftMargin: -frame.padLeft
        anchors.rightMargin: -frame.padRight
        anchors.topMargin: -frame.padTop
        anchors.bottomMargin: -frame.padBottom

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // Search
            PC3.TextField {
                id: search
                Layout.fillWidth: true
                Layout.leftMargin: launcher.tk.padding
                Layout.rightMargin: launcher.tk.padding
                Layout.topMargin: launcher.tk.padding
                Layout.preferredHeight: launcher.tk.fieldHeight
                leftPadding: 42
                rightPadding: clearButton.visible ? 40 : 16
                placeholderText: i18n("Search apps, files and settings")
                focus: true
                Accessible.name: i18n("Search")
                onTextChanged: launcher.applet.query = text

                background: Rectangle {
                    radius: height / 2
                    color: Qt.alpha(Kirigami.Theme.textColor, launcher.tk.fieldAlpha)
                    border.width: search.activeFocus ? 1.5 : 1
                    border.color: search.activeFocus ? Kirigami.Theme.highlightColor
                                                     : Qt.alpha(Kirigami.Theme.textColor, launcher.tk.outlineAlpha)
                    Behavior on border.color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                }

                Kirigami.Icon {
                    anchors.left: parent.left
                    anchors.leftMargin: 16
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: Kirigami.Units.iconSizes.small
                    implicitHeight: implicitWidth
                    source: "search"
                    opacity: 0.7
                }

                RoundButton {
                    id: clearButton
                    anchors.right: parent.right
                    anchors.rightMargin: 4
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 30
                    implicitHeight: 30
                    visible: search.text.length > 0
                    iconName: "window-close-symbolic"
                    text: i18n("Clear")
                    activeFocusOnTab: false
                    onClicked: { search.text = ""; search.forceActiveFocus(); }
                }

                Keys.onPressed: event => {
                    const arrows = [Qt.Key_Up, Qt.Key_Down, Qt.Key_Left, Qt.Key_Right];
                    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        launcher.activateCurrent();
                        event.accepted = true;
                    } else if (event.key === Qt.Key_Escape) {
                        if (search.text.length > 0) search.text = "";
                        else if (launcher.page !== "home") launcher.page = "home";
                        else launcher.applet.expanded = false;
                        event.accepted = true;
                    } else if (arrows.includes(event.key)) {
                        // Left and right stay with the text while searching.
                        const sideways = event.key === Qt.Key_Left || event.key === Qt.Key_Right;
                        if (!(sideways && search.text.length > 0))
                            event.accepted = launcher.navigate(event.key);
                    }
                }
            }

            // Pages
            Item {
                Layout.fillWidth: true
                Layout.preferredHeight: launcher.bodyHeight
                Layout.leftMargin: launcher.tk.padding
                Layout.rightMargin: launcher.tk.padding
                Layout.topMargin: launcher.tk.sectionGap

                // Home: pinned apps, then recent apps and files
                Page {
                    id: homePage
                    shown: launcher.shownPage === "home"
                    offset: -28

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: launcher.tk.headerHeight
                            Layout.leftMargin: 8
                            Title { text: i18n("Pinned"); Layout.fillWidth: true }
                            PillButton {
                                text: i18n("All apps")
                                trailingIcon: "go-next-symbolic"
                                onClicked: launcher.page = "apps"
                            }
                        }

                        GridView {
                            id: pinnedView
                            Layout.fillWidth: true
                            Layout.preferredHeight: launcher.pinnedRows * launcher.tk.tileHeight
                            cellWidth: Math.floor(width / launcher.columns)
                            cellHeight: launcher.tk.tileHeight
                            model: launcher.applet.rootModel.favoritesModel
                            currentIndex: -1
                            clip: true
                            interactive: contentHeight > height
                            boundsBehavior: Flickable.StopAtBounds
                            keyNavigationEnabled: false
                            highlightFollowsCurrentItem: false
                            PC3.ScrollBar.vertical: PC3.ScrollBar { }

                            delegate: AppTile {
                                id: pinTile
                                required property int index
                                required property var model
                                width: GridView.view.cellWidth
                                height: GridView.view.cellHeight
                                text: model.display ?? ""
                                icon: model.decoration
                                dragUrl: model.url ?? ""
                                current: GridView.isCurrentItem
                                onActivated: launcher.applet.run(GridView.view.model, index)
                                onMenuRequested: (x, y) => launcher.openMenu(pinTile, GridView.view.model, index, model, x, y)
                            }

                            Placeholder {
                                parent: pinnedView
                                visible: pinnedView.count === 0
                                text: i18n("Right-click an app in All apps to pin it here.")
                            }
                        }

                        Item { Layout.preferredHeight: launcher.tk.sectionGap }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: launcher.tk.headerHeight
                            Layout.leftMargin: 8
                            Title { text: i18n("Recent"); Layout.fillWidth: true }
                        }

                        GridView {
                            id: recentView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            cellWidth: Math.floor(width / launcher.recentColumns)
                            cellHeight: launcher.tk.rowHeight
                            model: launcher.applet.recentModel
                            currentIndex: -1
                            clip: true
                            // Wheel and keyboard still reach older items; no scroll bar, so the
                            // section reads as a short list rather than a scrolling pane.
                            interactive: contentHeight > height
                            boundsBehavior: Flickable.StopAtBounds
                            keyNavigationEnabled: false
                            highlightFollowsCurrentItem: false
                            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, GridView.Contain)

                            delegate: AppRow {
                                id: recentRow
                                required property int index
                                required property var model
                                width: GridView.view.cellWidth
                                height: GridView.view.cellHeight
                                iconSize: launcher.tk.rowIconSize
                                text: model.display ?? ""
                                subtitle: model.description ?? ""
                                icon: model.decoration
                                dragUrl: model.url ?? ""
                                current: GridView.isCurrentItem
                                onActivated: launcher.applet.run(GridView.view.model, index)
                                onMenuRequested: (x, y) => launcher.openMenu(recentRow, GridView.view.model, index, model, x, y)
                            }

                            Placeholder {
                                parent: recentView
                                visible: recentView.count === 0
                                text: i18n("Apps and files you open will show up here.")
                            }
                        }
                    }
                }

                // All apps, A to Z
                Page {
                    id: appsPage
                    shown: launcher.shownPage === "apps"
                    offset: 28

                    ColumnLayout {
                        anchors.fill: parent
                        spacing: 0

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.preferredHeight: launcher.tk.headerHeight
                            Layout.leftMargin: 8
                            Title { text: i18n("All apps"); Layout.fillWidth: true }
                            PillButton {
                                text: i18n("Back")
                                leadingIcon: "go-previous-symbolic"
                                onClicked: launcher.page = "home"
                            }
                        }

                        ListView {
                            id: appsView
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            Layout.topMargin: 4
                            model: launcher.appsModel
                            currentIndex: -1
                            clip: true
                            boundsBehavior: Flickable.StopAtBounds
                            keyNavigationEnabled: false
                            highlightFollowsCurrentItem: false
                            reuseItems: true
                            PC3.ScrollBar.vertical: PC3.ScrollBar { }
                            onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

                            section.property: "group"
                            section.criteria: ViewSection.FirstCharacter
                            section.delegate: Item {
                                required property string section
                                width: ListView.view.width
                                height: 30
                                PC3.Label {
                                    anchors.left: parent.left
                                    anchors.leftMargin: 12
                                    anchors.bottom: parent.bottom
                                    anchors.bottomMargin: 4
                                    text: parent.section.toUpperCase()
                                    textFormat: Text.PlainText
                                    font.weight: Font.DemiBold
                                    font.pointSize: Kirigami.Theme.smallFont.pointSize
                                    color: Kirigami.Theme.highlightColor
                                }
                            }

                            delegate: AppRow {
                                id: appRow
                                required property int index
                                required property var model
                                width: ListView.view.width - 12
                                height: launcher.tk.listRowHeight
                                text: model.display ?? ""
                                icon: model.decoration
                                dragUrl: model.url ?? ""
                                current: ListView.isCurrentItem
                                onActivated: launcher.applet.run(ListView.view.model, index)
                                onMenuRequested: (x, y) => launcher.openMenu(appRow, ListView.view.model, index, model, x, y)
                            }
                        }
                    }
                }

                // Search results, grouped by kind
                Page {
                    id: searchPage
                    shown: launcher.shownPage === "search"
                    rise: 14

                    ListView {
                        id: searchView
                        anchors.fill: parent
                        model: launcher.applet.runnerModel.count ? launcher.applet.runnerModel.modelForRow(0) : null
                        currentIndex: 0
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        keyNavigationEnabled: false
                        highlightFollowsCurrentItem: false
                        PC3.ScrollBar.vertical: PC3.ScrollBar { }
                        onCountChanged: currentIndex = 0
                        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

                        section.property: "group"
                        section.criteria: ViewSection.FullString
                        section.delegate: Item {
                            required property string section
                            width: ListView.view.width
                            height: 32
                            PC3.Label {
                                anchors.left: parent.left
                                anchors.leftMargin: 10
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 6
                                text: parent.section
                                textFormat: Text.PlainText
                                font.weight: Font.DemiBold
                                font.pointSize: Kirigami.Theme.smallFont.pointSize
                                opacity: 0.65
                            }
                        }

                        delegate: AppRow {
                            id: resultRow
                            required property int index
                            required property var model
                            width: ListView.view.width - 12
                            height: launcher.tk.rowHeight
                            iconSize: launcher.tk.rowIconSize
                            text: model.display ?? ""
                            subtitle: model.description ?? ""
                            icon: model.decoration
                            dragUrl: model.url ?? ""
                            current: ListView.isCurrentItem
                            onActivated: launcher.applet.run(ListView.view.model, index)
                            onMenuRequested: (x, y) => launcher.openMenu(resultRow, ListView.view.model, index, model, x, y)
                        }

                        Placeholder {
                            parent: searchView
                            visible: searchView.count === 0 && launcher.applet.query.length > 0
                            text: i18n("No results for “%1”", launcher.applet.query)
                        }
                    }
                }
            }

            Item { Layout.fillHeight: true; Layout.minimumHeight: launcher.tk.padding }

            // Footer band: account on the left, files / settings / power on the right
            PlasmaExtras.PlasmoidHeading {
                id: footer
                Layout.fillWidth: true
                position: PC3.ToolBar.Footer
                topInset: 0
                leftInset: 0
                rightInset: 0
                bottomInset: 0
                leftPadding: launcher.tk.padding
                rightPadding: launcher.tk.padding
                topPadding: Math.round((launcher.tk.footerHeight - 34) / 2) + 2
                bottomPadding: Math.round((launcher.tk.footerHeight - 34) / 2) + 4

                contentItem: RowLayout {
                    spacing: 4

                    PC3.AbstractButton {
                        id: account
                        implicitHeight: 38
                        implicitWidth: accountRow.implicitWidth + 20
                        Layout.maximumWidth: launcher.cardWidth * 0.55
                        hoverEnabled: true
                        text: kuser.fullName || kuser.loginName
                        Accessible.name: i18n("Account: %1", text)
                        PC3.ToolTip.text: i18n("Change your picture, name or password")
                        PC3.ToolTip.visible: hovered
                        PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
                        onClicked: {
                            KCM.KCMLauncher.openSystemSettings("kcm_users");
                            launcher.applet.expanded = false;
                        }

                        background: Rectangle {
                            radius: height / 2
                            color: Qt.alpha(Kirigami.Theme.textColor,
                                            account.pressed ? launcher.tk.pressAlpha
                                                            : account.hovered ? launcher.tk.hoverAlpha : 0)
                            border.width: account.visualFocus ? 1.5 : 0
                            border.color: Kirigami.Theme.highlightColor
                            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
                        }

                        contentItem: Item {
                            RowLayout {
                                id: accountRow
                                anchors.verticalCenter: parent.verticalCenter
                                anchors.left: parent.left
                                anchors.leftMargin: 4
                                width: Math.min(implicitWidth, parent.width - 8)
                                spacing: 10
                                Kirigami.Avatar {
                                    implicitWidth: launcher.tk.avatarSize
                                    implicitHeight: launcher.tk.avatarSize
                                    source: kuser.faceIconUrl
                                    name: account.text
                                }
                                PC3.Label {
                                    Layout.fillWidth: true
                                    text: account.text
                                    textFormat: Text.PlainText
                                    elide: Text.ElideRight
                                }
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    RoundButton {
                        text: i18n("Files")
                        iconName: "folder-symbolic"
                        onClicked: {
                            Qt.openUrlExternally(StandardPaths.writableLocation(StandardPaths.HomeLocation));
                            launcher.applet.expanded = false;
                        }
                    }
                    RoundButton {
                        text: i18n("Settings")
                        iconName: "configure-symbolic"
                        onClicked: {
                            // Cove Settings, opened as a link so it comes forward if already open.
                            Qt.openUrlExternally("cove-settings:");
                            launcher.applet.expanded = false;
                        }

                    }
                    RoundButton {
                        id: powerButton
                        text: i18n("Power")
                        iconName: "system-shutdown-symbolic"
                        onClicked: {
                            powerMenu.visualParent = powerButton;
                            powerMenu.openRelative();
                        }
                    }
                }
            }
        }
    }
}
