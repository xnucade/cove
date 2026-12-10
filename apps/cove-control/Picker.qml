// A searchable list in a small window over the page: keyboard layouts, time zones. `items` are
// { key, title, subtitle, search } (search is lower-case text to match against).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

Sheet {
    id: picker
    property string title
    property string placeholder: qsTr("Search")
    property var items: []
    property string currentKey
    signal picked(string key)

    width: Math.min(Kirigami.Units.gridUnit * 26, parent ? parent.width - Kirigami.Units.gridUnit * 4 : 0)
    height: Math.min(Kirigami.Units.gridUnit * 30, parent ? parent.height - Kirigami.Units.gridUnit * 4 : 0)

    readonly property var shown: {
        const q = search.text.trim().toLowerCase();
        if (q.length === 0)
            return items;
        const words = q.split(/\s+/);
        return items.filter(i => words.every(w => i.search.includes(w)));
    }
    function pick(i) {
        if (!i)
            return;
        picked(i.key);
        close();
    }
    onOpened: {
        search.text = "";
        search.forceActiveFocus();
        list.positionViewAtBeginning();
    }

    contentItem: ColumnLayout {
        spacing: Kirigami.Units.largeSpacing
        Kirigami.Heading {
            Layout.fillWidth: true
            visible: picker.title.length > 0
            text: picker.title
            level: 3
        }
        Kirigami.SearchField {
            id: search
            Layout.fillWidth: true
            placeholderText: picker.placeholder
            // Enter picks the first match; typing only filters.
            autoAccept: false
            Keys.onDownPressed: { list.forceActiveFocus(); list.currentIndex = 0; }
            onAccepted: picker.pick(picker.shown[0])
        }
        QQC2.ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            QQC2.ScrollBar.horizontal.policy: QQC2.ScrollBar.AlwaysOff
            ListView {
                id: list
                clip: true
                model: picker.shown
                reuseItems: true
                keyNavigationEnabled: true
                highlightFollowsCurrentItem: true
                Keys.onReturnPressed: picker.pick(picker.shown[currentIndex])
                delegate: Item {
                    id: row
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    implicitHeight: entry.implicitHeight
                    ListItem {
                        id: entry
                        x: Kirigami.Units.smallSpacing * 2
                        width: parent.width - Kirigami.Units.smallSpacing * 4
                        text: row.modelData.title
                        subtitle: row.modelData.subtitle || ""
                        current: row.modelData.key === picker.currentKey || (list.activeFocus && list.currentIndex === row.index)
                        onClicked: picker.pick(row.modelData)
                        Kirigami.Icon {
                            visible: row.modelData.key === picker.currentKey
                            implicitWidth: Kirigami.Units.iconSizes.small
                            implicitHeight: implicitWidth
                            source: "checkmark-symbolic"
                            color: Kirigami.Theme.highlightColor
                        }
                    }
                }
                QQC2.Label {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: qsTr("No matches")
                    opacity: 0.6
                }
            }
        }
    }
}
