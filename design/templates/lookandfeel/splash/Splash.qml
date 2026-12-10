/* Cove login splash (ksplash): the logo on the desktop colour, a thin progress line,
   then a fade into the desktop. Generated colours come from design/tokens.json. */
import QtQuick

Rectangle {
    id: root
    color: "%%BACKGROUND%%"

    property int stage

    onStageChanged: {
        if (stage === 2) intro.start()
    }

    Image {
        id: logo
        anchors.centerIn: parent
        anchors.verticalCenterOffset: -24
        source: "images/logo.svg"
        sourceSize.width: 96
        sourceSize.height: 96
        opacity: 0
        scale: 0.96
    }

    Rectangle {
        id: track
        anchors.top: logo.bottom
        anchors.topMargin: 40
        anchors.horizontalCenter: parent.horizontalCenter
        width: 160
        height: 4
        radius: 2
        color: "%%TRACK%%"
        opacity: logo.opacity

        Rectangle {
            height: parent.height
            radius: parent.radius
            color: "%%ACCENT%%"
            width: parent.width * Math.min(1, Math.max(0, (root.stage - 1) / 5))
            Behavior on width { NumberAnimation { duration: @motion.slow@; easing.type: Easing.OutCubic } }
        }
    }

    ParallelAnimation {
        id: intro
        NumberAnimation { target: logo; property: "opacity"; from: 0; to: 1; duration: @motion.slow@; easing.type: Easing.OutCubic }
        NumberAnimation { target: logo; property: "scale"; from: 0.96; to: 1; duration: @motion.slow@; easing.type: Easing.OutCubic }
    }
}
