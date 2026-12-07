// A wide, soft slider: a rounded track that fills with the accent colour, with its icon inside the
// filled end. Tapping the icon runs iconClicked (mute, for sound). No knob; the fill is the value.
import QtQuick
import QtQuick.Templates as QT
import org.kde.kirigami as Kirigami
import "CoveTokens.js" as T

QT.Slider {
    id: control

    property string iconName
    property bool dimmed: false
    signal iconClicked()

    from: 0
    to: 100
    stepSize: 1
    implicitWidth: 200
    implicitHeight: T.status.sliderHeight
    padding: 0
    hoverEnabled: true
    activeFocusOnTab: true

    readonly property real fillWidth: Math.max(height, height + control.visualPosition * (width - height))

    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Kirigami.Theme.textColor, T.status.trackAlpha)
        border.width: control.visualFocus ? 1.5 : 0
        border.color: Kirigami.Theme.highlightColor

        Rectangle {
            width: control.fillWidth
            height: parent.height
            radius: height / 2
            color: control.dimmed ? Qt.alpha(Kirigami.Theme.textColor, 0.32) : Kirigami.Theme.highlightColor
            Behavior on width {
                enabled: !control.pressed
                NumberAnimation { duration: Kirigami.Units.shortDuration; easing.type: Easing.OutCubic }
            }
            Behavior on color { ColorAnimation { duration: Kirigami.Units.shortDuration } }
        }
    }

    handle: Item {
        x: 0
        width: control.height
        height: control.height

        Kirigami.Icon {
            anchors.centerIn: parent
            implicitWidth: Kirigami.Units.iconSizes.small
            implicitHeight: implicitWidth
            source: control.iconName
            isMask: true
            color: control.dimmed ? Kirigami.Theme.textColor : Kirigami.Theme.highlightedTextColor
        }

        // The icon end is a button of its own (mute), so dragging starts beside it.
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: control.iconClicked()
        }
    }
}
