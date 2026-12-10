/* A card holding a searchable, single-choice list.
   Rows read `labelRole` from the model (or the string itself for string lists).
   `selected(index)` fires on click / Enter; set currentIndex from your config, or, for models
   where only a key is known (time zones), keyRole + currentKey. `labelFn(modelData, row)` can
   replace the label (locale codes → readable names). */
import QtQuick
import QtQuick.Controls.Basic
import "CoveUi.js" as U

Rectangle {
    id: card

    property var model
    property string labelRole: "label"
    property int currentIndex: -1
    property string keyRole: ""
    property string currentKey: ""
    property var labelFn: null
    property bool searchable: true
    property string placeholder: qsTr("Search")
    property string emptyText: qsTr("No matches")
    property alias view: list
    signal selected(int index)

    readonly property string filter: search.text.trim().toLowerCase()

    function labelOf(row, modelData) {
        if (labelFn) return labelFn(modelData, row);
        if (typeof modelData === "string") return modelData;
        return row[labelRole] !== undefined ? String(row[labelRole]) : "";
    }
    function focusInput() {
        if (searchable) search.forceActiveFocus(); else list.forceActiveFocus();
    }
    function scrollToCurrent() {
        if (list.currentIndex >= 0) list.positionViewAtIndex(list.currentIndex, ListView.Center);
    }

    radius: U.radiusCard
    color: U.card
    border.width: 1
    border.color: U.line
    clip: true

    TextField {
        id: search
        visible: card.searchable
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 10
        implicitHeight: visible ? 42 : 0
        leftPadding: 40
        font.family: U.font
        font.pixelSize: 15
        color: U.ink
        placeholderText: card.placeholder
        placeholderTextColor: U.inkFaint
        background: Rectangle {
            radius: 12
            color: U.bg
            border.width: search.activeFocus ? 2 : 0
            border.color: U.accent
        }
        CoveIcon { x: 13; anchors.verticalCenter: parent.verticalCenter; kind: "search"; size: 17; color: U.inkSoft }
        Keys.onDownPressed: { list.forceActiveFocus(); list.currentIndex = Math.max(0, list.currentIndex); }
        onTextChanged: list.positionViewAtBeginning()
    }

    ListView {
        id: list
        anchors.top: search.visible ? search.bottom : parent.top
        anchors.topMargin: search.visible ? 6 : 8
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 8
        anchors.leftMargin: 8
        clip: true
        model: card.model
        currentIndex: card.currentIndex
        cacheBuffer: card.keyRole !== "" ? 100000 : 400   // key lookups need every row built
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: true
        highlightFollowsCurrentItem: false
        ScrollBar.vertical: ScrollBar { }
        Component.onCompleted: card.scrollToCurrent()

        delegate: Item {
            id: row
            required property int index
            required property var model
            readonly property var modelData: model.modelData
            readonly property string label: card.labelOf(model, modelData)
            readonly property bool match: card.filter === "" || label.toLowerCase().indexOf(card.filter) >= 0
            readonly property bool chosen: card.keyRole !== ""
                ? card.currentKey !== "" && String(model[card.keyRole]) === card.currentKey
                : index === card.currentIndex
            onChosenChanged: if (chosen && card.keyRole !== "") { list.currentIndex = index; card.scrollToCurrent(); }
            Component.onCompleted: if (chosen && card.keyRole !== "") { list.currentIndex = index; Qt.callLater(card.scrollToCurrent); }
            width: ListView.view.width - 6
            height: match ? 42 : 0
            visible: match

            Rectangle {
                anchors.fill: parent
                anchors.topMargin: 1
                anchors.bottomMargin: 1
                radius: 10
                color: row.chosen ? U.accentSoft : hover.hovered ? U.bg : "transparent"
                border.width: list.activeFocus && list.currentIndex === row.index ? 2 : 0
                border.color: U.accent
            }
            Text {
                anchors.left: parent.left
                anchors.leftMargin: 14
                anchors.right: tick.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                text: row.label
                elide: Text.ElideRight
                color: row.chosen ? U.accent : U.ink
                font.family: U.font
                font.pixelSize: 15
                font.weight: row.chosen ? Font.DemiBold : Font.Normal
            }
            CoveIcon {
                id: tick
                anchors.right: parent.right
                anchors.rightMargin: 14
                anchors.verticalCenter: parent.verticalCenter
                kind: "check"
                size: 18
                weight: 2.2
                color: U.accent
                visible: row.chosen
            }
            HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
            TapHandler { onTapped: { list.currentIndex = row.index; card.selected(row.index); } }
            Accessible.role: Accessible.ListItem
            Accessible.name: row.label
            Accessible.selected: row.chosen
        }

        Keys.onReturnPressed: card.selected(currentIndex)
        Keys.onEnterPressed: card.selected(currentIndex)
        Keys.onSpacePressed: card.selected(currentIndex)
    }

    Text {
        anchors.centerIn: list
        visible: card.filter !== "" && list.contentHeight < 1
        text: card.emptyText
        color: U.inkSoft
        font.family: U.font
        font.pixelSize: 15
    }
}
