// Date & Time: the clock, time zone and network time, and how the top bar shows the time.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: qsTr("Date & Time")
    subtitle: qsTr("Time zone, network time and the clock in the top bar.")
    iconName: "clock-symbolic"
    tint: "Teal"
    sections: ({ timezone: zoneSection })

    Component.onCompleted: clock.load()

    Connections {
        target: clock
        function onFailed(message) { applicationWindow().showPassiveNotification(message) }
    }

    Section {
        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            Layout.bottomMargin: Kirigami.Units.smallSpacing
            spacing: 0
            QQC2.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: clock.time
                font.pixelSize: Kirigami.Units.gridUnit * 3
                font.weight: Font.Light
            }
            QQC2.Label {
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: clock.date
                opacity: 0.7
            }
        }
    }

    Section {
        id: zoneSection
        heading: qsTr("Time zone")
        ListItem {
            text: clock.timeZoneName || qsTr("Not set")
            subtitle: clock.timeZoneOffset
            iconName: "globe-symbolic"
            onClicked: {
                page.zonePicker.items = clock.timeZones();
                page.zonePicker.currentKey = clock.timeZone;
                page.zonePicker.open();
            }
            QQC2.Label { text: qsTr("Change…"); color: Kirigami.Theme.linkColor }
        }
    }

    Section {
        heading: qsTr("Date and time")
        description: clock.automatic
            ? (clock.synchronized ? qsTr("The time comes from the internet and is up to date.") : qsTr("Waiting to reach a time server."))
            : qsTr("Changes to the clock need an administrator to confirm.")
        SettingRow {
            label: qsTr("Set automatically")
            hint: qsTr("Uses network time servers.")
            visible: clock.canAutomatic
            QQC2.Switch {
                checked: clock.automatic
                onToggled: clock.setAutomatic(checked)
                Accessible.name: qsTr("Set the time automatically")
            }
        }
        SettingRow {
            label: qsTr("Date")
            visible: !clock.automatic
            QQC2.TextField {
                id: dateField
                implicitWidth: Kirigami.Units.gridUnit * 7
                horizontalAlignment: Text.AlignHCenter
                inputMask: "9999-99-99"
                Accessible.name: qsTr("Date, year-month-day")
            }
        }
        SettingRow {
            label: qsTr("Time")
            visible: !clock.automatic
            QQC2.TextField {
                id: timeField
                implicitWidth: Kirigami.Units.gridUnit * 7
                horizontalAlignment: Text.AlignHCenter
                inputMask: "99:99"
                Accessible.name: qsTr("Time, 24-hour")
                onAccepted: setButton.clicked()
            }
        }
        RowLayout {
            visible: !clock.automatic
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            QQC2.Button {
                text: qsTr("Now")
                onClicked: page.fillNow()
            }
            QQC2.Button {
                id: setButton
                text: qsTr("Set")
                highlighted: true
                onClicked: {
                    if (!clock.setDateTime(dateField.text, timeField.text))
                        applicationWindow().showPassiveNotification(qsTr("Use the form 2026-12-31 and 18:45."));
                }
            }
        }
    }

    function fillNow() {
        dateField.text = clock.isoDate;
        timeField.text = clock.isoTime;
    }
    Connections {
        target: clock
        function onChanged() {
            if (!clock.automatic && !dateField.activeFocus && !timeField.activeFocus)
                page.fillNow();
        }
    }

    Section {
        heading: qsTr("Top bar clock")
        SettingRow {
            label: qsTr("24-hour time")
            QQC2.Switch {
                checked: clock.use24h
                onToggled: clock.setUse24h(checked)
                Accessible.name: qsTr("24-hour time")
            }
        }
        SettingRow {
            label: qsTr("Show the date")
            QQC2.Switch {
                checked: clock.showDate
                onToggled: clock.setShowDate(checked)
                Accessible.name: qsTr("Show the date in the top bar")
            }
        }
    }

    DetailLink {
        text: qsTr("More date and time settings")
        page: "kcm_clock"
    }

    // Kept out of the page's column, so it doesn't take part in the page's layout.
    readonly property Picker zonePicker: Picker {
        parent: page
        title: qsTr("Time zone")
        placeholder: qsTr("Search cities and countries")
        onPicked: key => clock.setTimeZone(key)
    }
}
