/* Cove Settings: a sidebar of everyday settings, each a page in Appearance's style. Pages for
   rarer options are KDE's own; they open from "All Settings" and from the link at the end of
   each page. `appearance` and `system` are set from C++ (backend.h, system.h). */
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

Kirigami.ApplicationWindow {
    id: root
    title: current ? current.name : qsTr("Settings")
    width: Kirigami.Units.gridUnit * 58
    height: Kirigami.Units.gridUnit * 44
    minimumWidth: Kirigami.Units.gridUnit * 40
    minimumHeight: Kirigami.Units.gridUnit * 28
    pageStack.globalToolBar.style: Kirigami.ApplicationHeaderStyle.None

    // id: native page (a file here) or kcm: KDE's page, opened in its own window.
    readonly property var entries: [
        { group: "", id: "wifi", name: qsTr("Wi-Fi & Network"), icon: "network-wireless-symbolic", tint: "Blue", file: "NetworkPage.qml",
          keywords: "remote login ssh wifi wireless internet ethernet network airplane vpn hotspot" },
        { group: "", id: "bluetooth", name: qsTr("Bluetooth"), icon: "network-bluetooth-symbolic", tint: "Blue", file: "BluetoothPage.qml",
          keywords: "bluetooth headphones pair devices" },
        { group: qsTr("Device"), id: "sound", name: qsTr("Sound"), icon: "audio-volume-high-symbolic", tint: "Pink", file: "SoundPage.qml",
          keywords: "sound audio volume speakers microphone input output" },
        { group: qsTr("Device"), id: "displays", name: qsTr("Displays"), icon: "monitor-symbolic", tint: "Indigo", file: "DisplaysPage.qml",
          keywords: "display screen monitor brightness resolution scale night light colour temperature" },
        { group: qsTr("Device"), id: "pointer", name: qsTr("Mouse & Trackpad"), icon: "input-mouse-symbolic", tint: "Graphite", file: "PointerPage.qml",
          keywords: "mouse trackpad touchpad pointer scroll natural tap click speed cursor" },
        { group: qsTr("Device"), id: "keyboard", name: qsTr("Keyboard"), icon: "input-keyboard-symbolic", tint: "Graphite", file: "KeyboardPage.qml",
          keywords: "keyboard layout language input source repeat num lock shortcuts typing" },
        { group: qsTr("Device"), id: "power", name: qsTr("Power & Battery"), icon: "battery-full-symbolic", tint: "Green", file: "PowerPage.qml",
          keywords: "power battery energy sleep suspend profile performance" },
        { group: qsTr("Personal"), id: "appearance", name: qsTr("Appearance"), icon: "palette-symbolic", tint: "Purple", file: "AppearancePage.qml",
          keywords: "appearance wallpaper background dark light theme accent colour dock glass corners animation" },
        { group: qsTr("Personal"), id: "notifications", name: qsTr("Notifications"), icon: "notifications-symbolic", tint: "Red", file: "NotificationsPage.qml",
          keywords: "notifications do not disturb alerts badges" },
        { group: qsTr("System"), id: "users", name: qsTr("Users"), icon: "system-users-symbolic", tint: "Orange", file: "UsersPage.qml",
          keywords: "users accounts people password login sign in avatar picture name" },
        { group: qsTr("System"), id: "datetime", name: qsTr("Date & Time"), icon: "clock-symbolic", tint: "Teal", file: "DateTimePage.qml",
          keywords: "date time clock timezone time zone 24-hour network ntp" },
        { group: qsTr("System"), id: "updates", name: qsTr("Updates & Recovery"), icon: "system-software-update-symbolic", tint: "Blue", file: "UpdatesPage.qml",
          keywords: "updates upgrade software download restore snapshot rollback undo recovery version" },
        { group: qsTr("System"), id: "about", name: qsTr("About"), icon: "help-about-symbolic", tint: "Graphite", file: "AboutPage.qml",
          keywords: "about system computer version memory processor graphics storage" },
        { group: qsTr("System"), id: "all", name: qsTr("All Settings"), icon: "view-grid-symbolic", tint: "Graphite", file: "AllSettingsPage.qml",
          keywords: "" }
    ]
    property var current: null
    property string query: ""

    function entry(id) {
        for (const e of entries)
            if (e.id === id)
                return e;
        return null;
    }
    function matches(e, q) {
        q = q.toLowerCase();
        return q.length === 0 || e.name.toLowerCase().includes(q) || e.keywords.includes(q);
    }

    // Opens a page by id, scrolled to a section if one is named. Called from C++ when Settings is
    // started again (`cove-control --page appearance --section wallpaper`).
    function showPage(id, section, instant) {
        const e = entry(id) || entry("appearance");
        if (e.kcm) {
            system.openPage(e.kcm);
            return;
        }
        if (!current || current.id !== e.id) {
            pendingSection = section || "";
            pendingInstant = !!instant;
            current = e;
        } else if (section) {
            loader.item.showSection(section, instant);
        }
    }
    property string pendingSection: ""
    property bool pendingInstant: true
    property bool scrollReady: false

    Connections {
        target: root
        enabled: root.scrollReady
        function onFrameSwapped() {
            const name = root.pendingSection, instant = root.pendingInstant;
            root.scrollReady = false;
            root.pendingSection = "";
            if (loader.item)
                loader.item.showSection(name, instant);
        }
    }

    Connections {
        target: appearance
        function onMessage(text) { root.showPassiveNotification(text) }
    }
    Component.onCompleted: showPage(startPage || "appearance", startSection, true)

    pageStack.initialPage: Kirigami.Page {
        padding: 0
        globalToolBarStyle: Kirigami.ApplicationHeaderStyle.None

        RowLayout {
            anchors.fill: parent
            spacing: 0

            // ---- Sidebar ------------------------------------------------------------------------
            Rectangle {
                Layout.fillHeight: true
                Layout.preferredWidth: Kirigami.Units.gridUnit * 15
                Kirigami.Theme.colorSet: Kirigami.Theme.Window
                Kirigami.Theme.inherit: false
                color: Kirigami.Theme.backgroundColor

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Kirigami.Units.largeSpacing
                    anchors.topMargin: Kirigami.Units.gridUnit
                    spacing: Kirigami.Units.largeSpacing

                    Kirigami.SearchField {
                        id: search
                        Layout.fillWidth: true
                        placeholderText: qsTr("Search")
                        onTextChanged: root.query = text.trim()
                        Keys.onReturnPressed: {
                            const hits = root.entries.filter(e => root.matches(e, root.query));
                            if (hits.length > 0) root.showPage(hits[0].id);
                        }
                    }

                    QQC2.ScrollView {
                        id: sidebarScroll
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff

                        ColumnLayout {
                            width: sidebarScroll.availableWidth
                            spacing: 2
                            Repeater {
                                id: sidebar
                                model: root.entries.filter(e => root.matches(e, root.query))
                                ColumnLayout {
                                    id: line
                                    required property var modelData
                                    required property int index
                                    readonly property bool firstOfGroup: index === 0 || sidebar.model[index - 1].group !== modelData.group
                                    Layout.fillWidth: true
                                    spacing: 2
                                    Kirigami.Heading {
                                        visible: line.firstOfGroup && line.modelData.group.length > 0
                                        Layout.fillWidth: true
                                        Layout.topMargin: Kirigami.Units.largeSpacing
                                        Layout.leftMargin: Kirigami.Units.smallSpacing
                                        level: 5
                                        text: line.modelData.group
                                        opacity: 0.6
                                    }
                                    SidebarItem {
                                        Layout.fillWidth: true
                                        entryData: line.modelData
                                        selected: root.current !== null && root.current.id === line.modelData.id
                                        onClicked: root.showPage(line.modelData.id)
                                    }
                                }
                            }
                            SidebarItem {
                                Layout.fillWidth: true
                                Layout.topMargin: Kirigami.Units.largeSpacing
                                visible: root.query.length > 0
                                entryData: ({ name: qsTr("Search all settings for “%1”").arg(root.query), icon: "search-symbolic", tint: "Graphite" })
                                onClicked: root.showPage("all")
                            }
                        }
                    }
                }
                Kirigami.Separator {
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                }
            }

            // ---- Page ---------------------------------------------------------------------------
            Loader {
                id: loader
                Layout.fillWidth: true
                Layout.fillHeight: true
                source: root.current && root.current.file ? root.current.file : ""
                onLoaded: {
                    if (item.filter !== undefined)
                        item.filter = Qt.binding(() => root.query);
                    // A section waits for the page's first frame (below), when it is laid out.
                    root.scrollReady = root.pendingSection.length > 0;
                    if (Kirigami.Units.longDuration > 0) {
                        item.opacity = 0;
                        item.y = Kirigami.Units.gridUnit;
                        appear.restart();
                    }
                }
                ParallelAnimation {
                    id: appear
                    NumberAnimation { target: loader.item; property: "opacity"; to: 1; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                    NumberAnimation { target: loader.item; property: "y"; to: 0; duration: Kirigami.Units.longDuration; easing.type: Easing.OutCubic }
                }
            }
        }
    }

    // One line in the sidebar: icon tile and name. KDE pages that open on their own get a small arrow.
    component SidebarItem: QQC2.AbstractButton {
        id: si
        property var entryData
        property bool selected
        hoverEnabled: true
        text: entryData.name
        implicitHeight: Kirigami.Units.gridUnit * 2
        Accessible.role: Accessible.ListItem

        background: Rectangle {
            radius: T.radius.control
            color: si.selected ? Kirigami.Theme.highlightColor
                 : Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b,
                           si.pressed ? 0.1 : si.hovered || si.visualFocus ? 0.06 : 0)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
        contentItem: RowLayout {
            spacing: Kirigami.Units.largeSpacing
            IconTile {
                Layout.leftMargin: Kirigami.Units.smallSpacing
                size: Kirigami.Units.iconSizes.smallMedium + 4
                iconName: si.entryData.icon
                tint: si.entryData.tint
            }
            QQC2.Label {
                Layout.fillWidth: true
                text: si.text
                elide: Text.ElideRight
                color: si.selected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
            }
            Kirigami.Icon {
                visible: !!si.entryData.kcm
                Layout.rightMargin: Kirigami.Units.smallSpacing
                implicitWidth: Kirigami.Units.iconSizes.small
                implicitHeight: implicitWidth
                source: "window-new-symbolic"
                color: si.selected ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                opacity: 0.5
            }
        }
    }
}
