// Opening a Windows program: what it is, and the ways forward (see windowsapp.h).
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

QQC2.ApplicationWindow {
    id: root
    title: windowsApp.fileName
    width: Kirigami.Units.gridUnit * 28
    height: body.implicitHeight + Kirigami.Units.gridUnit * 3
    minimumWidth: width
    maximumWidth: width
    minimumHeight: height
    maximumHeight: height
    visible: true
    flags: Qt.Dialog

    // Back from Discover with Bottles installed: offer to open with it.
    onActiveChanged: if (active) windowsApp.refresh()

    Kirigami.Theme.colorSet: Kirigami.Theme.Window
    color: Kirigami.Theme.backgroundColor

    Shortcut { sequences: [StandardKey.Cancel]; onActivated: root.close() }

    ColumnLayout {
        id: body
        anchors.fill: parent
        anchors.margins: Kirigami.Units.gridUnit * 1.5
        spacing: Kirigami.Units.largeSpacing

        RowLayout {
            spacing: Kirigami.Units.largeSpacing
            Kirigami.Icon {
                source: "application-x-ms-dos-executable"
                implicitWidth: Kirigami.Units.iconSizes.large
                implicitHeight: implicitWidth
            }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: Kirigami.Units.smallSpacing
                Kirigami.Heading {
                    Layout.fillWidth: true
                    level: 3
                    wrapMode: Text.Wrap
                    text: qsTr("“%1” is a Windows program").arg(windowsApp.fileName)
                }
                QQC2.Label {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    opacity: 0.7
                    text: windowsApp.installer
                          ? qsTr("It installs an app made for Windows. Most apps have a version for Cove, which works best; many others run with Bottles.")
                          : qsTr("It was made for Windows. Most apps have a version for Cove, which works best; many others run with Bottles.")
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            implicitHeight: options.implicitHeight + Kirigami.Units.largeSpacing * 2
            radius: T.radius.card
            color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.04)
            border.width: 1
            border.color: Qt.rgba(Kirigami.Theme.textColor.r, Kirigami.Theme.textColor.g, Kirigami.Theme.textColor.b, 0.08)

            ColumnLayout {
                id: options
                anchors.fill: parent
                anchors.margins: Kirigami.Units.largeSpacing
                anchors.leftMargin: Kirigami.Units.largeSpacing * 2
                anchors.rightMargin: Kirigami.Units.largeSpacing * 2
                spacing: Kirigami.Units.smallSpacing

                ListItem {
                    iconName: "plasmadiscover"
                    text: qsTr("Look for “%1” for Cove").arg(windowsApp.appName)
                    subtitle: qsTr("Search Discover for a version made for this computer")
                    onClicked: { windowsApp.searchLinux(); root.close(); }
                    Kirigami.Icon { source: "go-next-symbolic"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                }
                ListItem {
                    iconName: "com.usebottles.bottles"
                    text: windowsApp.bottlesInstalled ? qsTr("Open with Bottles") : qsTr("Get Bottles")
                    subtitle: windowsApp.bottlesInstalled
                              ? qsTr("Runs Windows programs in a space of their own")
                              : qsTr("A free app that runs most Windows programs. Discover installs it.")
                    onClicked: {
                        if (!windowsApp.bottlesInstalled)
                            windowsApp.getBottles();
                        else if (windowsApp.openWithBottles())
                            root.close();
                    }
                    Kirigami.Icon { source: "go-next-symbolic"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                }
                ListItem {
                    visible: windowsApp.wineInstalled
                    iconName: "wine"
                    text: qsTr("Run with Wine")
                    subtitle: qsTr("Start it straight away with Wine")
                    onClicked: if (windowsApp.runWithWine()) root.close()
                    Kirigami.Icon { source: "go-next-symbolic"; implicitWidth: Kirigami.Units.iconSizes.small; implicitHeight: implicitWidth }
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: Kirigami.Units.smallSpacing
            QQC2.Label {
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                opacity: 0.6
                font: Kirigami.Theme.smallFont
                text: qsTr("Games: Steam runs most Windows games by itself.")
            }
            QQC2.Button {
                text: qsTr("Cancel")
                onClicked: root.close()
            }
        }
    }
}
