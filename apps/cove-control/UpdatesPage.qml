// Updates & Recovery: what's waiting to be installed, background downloads, and the snapshots the
// system takes around every update, any of which can become the system again from the next start.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami

SettingsPage {
    id: page
    title: qsTr("Updates & Recovery")
    subtitle: qsTr("Cove %1").arg(maintenance.version)
    iconName: "system-software-update-symbolic"
    tint: "Blue"
    sections: ({ snapshots: snapshotSection })

    Component.onCompleted: maintenance.refresh()

    Connections {
        target: maintenance
        function onActionFailed(message) { applicationWindow().showPassiveNotification(message) }
    }

    Section {
        heading: qsTr("Software updates")
        description: qsTr("Apps, the system and the firmware of supported devices all update in Discover.")
        SettingRow {
            label: maintenance.pendingUpdates.length > 0
                   ? qsTr("%n update(s) ready to install", "", maintenance.pendingUpdates.length)
                   : maintenance.autoDownload && maintenance.pendingChecked.length > 0
                     ? qsTr("Up to date") : qsTr("Updates")
            hint: maintenance.pendingUpdates.length > 0
                  ? maintenance.pendingUpdates.slice(0, 6).join(", ")
                    + (maintenance.pendingUpdates.length > 6 ? qsTr(" and %n more", "", maintenance.pendingUpdates.length - 6) : "")
                  : maintenance.pendingChecked.length > 0 ? qsTr("Checked %1").arg(maintenance.pendingChecked) : ""
            QQC2.Button {
                text: maintenance.pendingUpdates.length > 0 ? qsTr("Install…") : qsTr("Check for Updates")
                icon.name: "system-software-update-symbolic"
                onClicked: maintenance.openUpdates()
            }
        }
        SettingRow {
            label: qsTr("Download updates automatically")
            hint: qsTr("Downloads quietly while plugged in, so installing takes moments. Nothing is installed until you say so.")
            QQC2.Switch {
                checked: maintenance.autoDownload
                enabled: !maintenance.busy
                onToggled: {
                    maintenance.setAutoDownload(checked);
                    checked = Qt.binding(() => maintenance.autoDownload);
                }
            }
        }
    }

    Section {
        id: snapshotSection
        heading: qsTr("Snapshots")
        description: qsTr("A snapshot is taken before and after every update. If something stops working, restore one: the computer starts from it next time, and nothing in your home folder changes.")

        QQC2.BusyIndicator {
            Layout.alignment: Qt.AlignHCenter
            visible: !maintenance.snapshotsLoaded
            running: visible
        }
        QQC2.Label {
            Layout.fillWidth: true
            visible: maintenance.snapshotsLoaded && (!maintenance.snapshotsAvailable || maintenance.snapshots.length === 0)
            text: maintenance.snapshotsAvailable
                  ? qsTr("No snapshots yet. The first one is taken at your next update.")
                  : qsTr("Snapshots aren't set up on this computer.")
            wrapMode: Text.WordWrap
            opacity: 0.6
        }
        Repeater {
            model: maintenance.snapshots
            delegate: ListItem {
                required property var modelData
                text: modelData.title
                subtitle: modelData.detail.length > 0 ? modelData.when + " · " + modelData.detail : modelData.when
                iconName: modelData.important ? "starred-symbolic" : "document-open-recent-symbolic"
                onClicked: restoreSheet.ask(modelData)
                QQC2.Button {
                    text: qsTr("Restore…")
                    enabled: !maintenance.busy
                    onClicked: restoreSheet.ask(modelData)
                }
            }
        }
    }

    Sheet {
        id: restoreSheet
        width: Kirigami.Units.gridUnit * 24
        // "ask", "busy", "done"
        property string stage: "ask"
        property var snapshot: null
        property string message
        function ask(s) {
            snapshot = s;
            stage = "ask";
            message = "";
            open();
        }
        closePolicy: stage === "busy" ? QQC2.Popup.NoAutoClose : QQC2.Popup.CloseOnEscape | QQC2.Popup.CloseOnPressOutside

        Connections {
            target: maintenance
            function onRestoreFinished(ok, message) {
                if (ok) {
                    restoreSheet.stage = "done";
                } else {
                    restoreSheet.stage = "ask";
                    restoreSheet.message = message;
                }
            }
        }

        contentItem: ColumnLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Heading {
                level: 3
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: restoreSheet.stage === "done" ? qsTr("Restart to finish") : qsTr("Restore this snapshot?")
            }
            QQC2.Label {
                Layout.fillWidth: true
                wrapMode: Text.WordWrap
                text: restoreSheet.stage === "done"
                      ? qsTr("The computer will start from the snapshot. The system as it is now is kept, so this can be undone.")
                      : restoreSheet.snapshot
                        ? qsTr("The computer will start from “%1” (%2). Apps and settings installed since then go away; your files stay as they are.")
                            .arg(restoreSheet.snapshot.title).arg(restoreSheet.snapshot.when)
                        : ""
            }
            QQC2.Label {
                Layout.fillWidth: true
                visible: restoreSheet.message.length > 0
                text: restoreSheet.message
                wrapMode: Text.WordWrap
                color: Kirigami.Theme.negativeTextColor
            }
            RowLayout {
                Layout.alignment: Qt.AlignRight
                spacing: Kirigami.Units.smallSpacing
                QQC2.BusyIndicator {
                    visible: restoreSheet.stage === "busy"
                    running: visible
                    Layout.preferredHeight: Kirigami.Units.iconSizes.medium
                    Layout.preferredWidth: Layout.preferredHeight
                }
                QQC2.Button {
                    text: restoreSheet.stage === "done" ? qsTr("Later") : qsTr("Cancel")
                    enabled: restoreSheet.stage !== "busy"
                    onClicked: restoreSheet.close()
                }
                QQC2.Button {
                    visible: restoreSheet.stage !== "done"
                    enabled: restoreSheet.stage === "ask"
                    text: qsTr("Restore")
                    highlighted: true
                    onClicked: {
                        restoreSheet.stage = "busy";
                        restoreSheet.message = "";
                        maintenance.restore(restoreSheet.snapshot.number);
                    }
                }
                QQC2.Button {
                    visible: restoreSheet.stage === "done"
                    text: qsTr("Restart Now")
                    highlighted: true
                    onClicked: maintenance.restartComputer()
                }
            }
        }
    }
}
