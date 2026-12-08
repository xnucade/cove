// Cove clock: the date and time at the right end of the top bar, sized like the status icons beside
// it rather than filling the bar (Plasma's digital clock grows with the panel). The date is
// quieter than the time. 12-hour time has no leading zero. Click for a month calendar.
// Settings (Appearance group, the same keys as Plasma's digital clock, which Cove Settings
// writes): use24hFormat (0 = 12-hour, 1 = region, 2 = 24-hour) and showDate.
// Sizes and alphas: the clock group in design/tokens.json (CoveTokens.js).
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

PlasmoidItem {
    id: root

    readonly property var tk: T.clock
    property date now: new Date()

    function timeFormat() {
        const mode = Plasmoid.configuration.use24hFormat;
        if (mode === 2)
            return "HH:mm";
        if (mode === 0)
            return "h:mm AP";
        // The region's short format, without seconds and without a leading zero on 12-hour time.
        let fmt = Qt.locale().timeFormat(Locale.ShortFormat).replace(/[:.]ss/, "");
        if (/a/i.test(fmt))
            fmt = fmt.replace(/hh/, "h");
        return fmt;
    }
    readonly property string timeText: Qt.formatTime(now, timeFormat())
    readonly property string dateText: Qt.formatDate(now, "ddd d MMM")

    // Wakes on the minute rather than every second.
    Timer {
        id: minute
        running: true
        triggeredOnStart: true
        onTriggered: {
            root.now = new Date();
            interval = 60000 - (root.now.getSeconds() * 1000 + root.now.getMilliseconds()) + 20;
            restart();
        }
    }
    // After sleep or a time change the next minute may be far off: catch up when it matters.
    onExpandedChanged: root.now = new Date()

    Plasmoid.icon: "preferences-system-time"
    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    preferredRepresentation: compactRepresentation
    hideOnWindowDeactivate: true
    switchWidth: Kirigami.Units.gridUnit * 80
    switchHeight: Kirigami.Units.gridUnit * 80

    toolTipMainText: Qt.formatDate(now, Qt.locale().dateFormat(Locale.LongFormat))
    toolTipSubText: ""
    toolTipTextFormat: Text.PlainText

    compactRepresentation: MouseArea {
        id: button

        property bool wasExpanded: false

        Layout.minimumWidth: label.implicitWidth + 2 * root.tk.barPadding
        Layout.preferredWidth: Layout.minimumWidth
        Layout.fillHeight: true
        hoverEnabled: true
        Accessible.name: root.dateText + " " + root.timeText
        Accessible.role: Accessible.Button

        onPressed: wasExpanded = root.expanded
        onClicked: root.expanded = !wasExpanded

        // The same soft tile as the status menu while hovered or open.
        Rectangle {
            anchors.fill: parent
            anchors.topMargin: Math.round((parent.height - height) / 2)
            anchors.bottomMargin: anchors.topMargin
            height: Math.min(parent.height, T.status.barIconSize + 2 * T.status.barPadding)
            radius: T.radius.tile
            color: Qt.alpha(Kirigami.Theme.textColor,
                            button.pressed ? T.status.pressAlpha
                                           : (button.containsMouse || root.expanded) ? T.status.hoverAlpha : 0)
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }

        Row {
            id: label
            anchors.centerIn: parent
            spacing: root.tk.gap
            Text {
                visible: Plasmoid.configuration.showDate
                text: root.dateText
                color: Qt.alpha(Kirigami.Theme.textColor, root.tk.dateAlpha)
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: root.tk.fontSize
                renderType: Text.NativeRendering
            }
            Text {
                text: root.timeText
                color: Kirigami.Theme.textColor
                font.family: Kirigami.Theme.defaultFont.family
                font.pixelSize: root.tk.fontSize
                font.weight: Font.Medium
                renderType: Text.NativeRendering
            }
        }
    }

    fullRepresentation: CalendarCard {
        applet: root
    }
}
