// The clock's card: today's date as a heading, then a month grid (weeks start on the region's
// first day; today in the accent; days of the next and last month faded). Arrows move by month;
// "Today" comes back. A link at the bottom opens Date & Time in Cove Settings.
pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.plasma.components as PC3
import "CoveTokens.js" as T

Item {
    id: card

    required property var applet
    readonly property var tk: T.clock

    // The month shown: its first day.
    property date month: firstOfMonth(applet.now)
    readonly property bool onThisMonth: month.getFullYear() === applet.now.getFullYear()
                                        && month.getMonth() === applet.now.getMonth()

    function firstOfMonth(d) { return new Date(d.getFullYear(), d.getMonth(), 1); }
    function shift(months) { month = new Date(month.getFullYear(), month.getMonth() + months, 1); }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    // 0 = Sunday, as Date.getDay() counts.
    readonly property int firstWeekday: Qt.locale().firstDayOfWeek % 7
    // Six weeks from the first weekday on or before the 1st.
    readonly property date gridStart: {
        const back = (month.getDay() - firstWeekday + 7) % 7;
        return new Date(month.getFullYear(), month.getMonth(), 1 - back);
    }

    Connections {
        target: card.applet
        function onExpandedChanged() {
            if (card.applet.expanded)
                card.month = card.firstOfMonth(card.applet.now);
        }
    }

    readonly property int cardHeight: Math.ceil(content.implicitHeight)
    Layout.minimumWidth: tk.width
    Layout.maximumWidth: tk.width
    Layout.preferredWidth: tk.width
    Layout.minimumHeight: cardHeight
    Layout.maximumHeight: cardHeight
    Layout.preferredHeight: cardHeight

    Keys.onLeftPressed: shift(-1)
    Keys.onRightPressed: shift(1)
    Keys.onPressed: event => {
        if (event.key === Qt.Key_PageUp) { shift(-1); event.accepted = true; }
        else if (event.key === Qt.Key_PageDown) { shift(1); event.accepted = true; }
        else if (event.key === Qt.Key_Home) { month = firstOfMonth(applet.now); event.accepted = true; }
    }

    ColumnLayout {
        id: content
        anchors { left: parent.left; right: parent.right; top: parent.top }
        spacing: card.tk.padding

        // ---- today
        ColumnLayout {
            Layout.fillWidth: true
            Layout.leftMargin: Kirigami.Units.smallSpacing
            spacing: 0
            PC3.Label {
                text: Qt.formatDate(card.applet.now, "dddd")
                opacity: card.tk.dateAlpha
            }
            PC3.Label {
                Layout.fillWidth: true
                text: Qt.formatDate(card.applet.now, "d MMMM yyyy")
                font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 1.55)
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
        }

        // ---- month header
        RowLayout {
            Layout.fillWidth: true
            spacing: 0
            PC3.Label {
                Layout.fillWidth: true
                Layout.leftMargin: Kirigami.Units.smallSpacing
                text: Qt.formatDate(card.month, card.month.getFullYear() === card.applet.now.getFullYear()
                                                ? "MMMM" : "MMMM yyyy")
                font.weight: Font.DemiBold
            }
            PC3.ToolButton {
                visible: !card.onThisMonth
                text: i18n("Today")
                onClicked: card.month = card.firstOfMonth(card.applet.now)
            }
            PC3.ToolButton {
                icon.name: "go-previous-symbolic"
                display: PC3.AbstractButton.IconOnly
                text: i18n("Previous month")
                onClicked: card.shift(-1)
                PC3.ToolTip.text: text
                PC3.ToolTip.visible: hovered
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
            PC3.ToolButton {
                icon.name: "go-next-symbolic"
                display: PC3.AbstractButton.IconOnly
                text: i18n("Next month")
                onClicked: card.shift(1)
                PC3.ToolTip.text: text
                PC3.ToolTip.visible: hovered
                PC3.ToolTip.delay: Kirigami.Units.toolTipDelay
            }
        }

        // ---- grid
        Grid {
            id: grid
            Layout.alignment: Qt.AlignHCenter
            columns: 7
            readonly property real cell: Math.min(card.tk.cell, Math.floor(card.tk.width / 7))

            Repeater {
                model: 7
                delegate: PC3.Label {
                    required property int index
                    width: grid.cell
                    height: Math.round(grid.cell * 0.7)
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                    // Two letters read better than one and still fit.
                    text: Qt.locale().dayName((card.firstWeekday + index) % 7, Locale.ShortFormat).slice(0, 2)
                    font.pixelSize: Math.round(Kirigami.Theme.defaultFont.pixelSize * 0.85)
                    opacity: card.tk.weekdayAlpha
                }
            }

            Repeater {
                model: 42
                delegate: Item {
                    id: day
                    required property int index
                    readonly property date date: new Date(card.gridStart.getFullYear(), card.gridStart.getMonth(),
                                                          card.gridStart.getDate() + index)
                    readonly property bool inMonth: date.getMonth() === card.month.getMonth()
                    readonly property bool today: card.sameDay(date, card.applet.now)
                    width: grid.cell
                    height: grid.cell
                    Rectangle {
                        anchors.centerIn: parent
                        width: grid.cell - 6
                        height: width
                        radius: width / 2
                        color: day.today ? Kirigami.Theme.highlightColor : "transparent"
                    }
                    PC3.Label {
                        anchors.centerIn: parent
                        text: day.date.getDate()
                        color: day.today ? Kirigami.Theme.highlightedTextColor : Kirigami.Theme.textColor
                        opacity: day.inMonth || day.today ? 1 : card.tk.outsideAlpha
                        font.weight: day.today ? Font.DemiBold : Font.Normal
                    }
                }
            }
        }

        // ---- settings
        PC3.ToolButton {
            Layout.fillWidth: true
            text: i18n("Date & Time Settings…")
            icon.name: "preferences-system-time-symbolic"
            onClicked: {
                // Opened as a link so the Settings window can come forward when already open.
                Qt.openUrlExternally("cove-settings:datetime");
                card.applet.expanded = false;
            }
        }
    }
}
