import QtQuick
import QtQuick.Layouts
import QtQuick.Controls

import "../config/"

Rectangle {
    id: root
    color: "transparent"
    readonly property bool containsMouse: mouseArea.containsMouse
    readonly property var textWidth: icon.implicitWidth
    required property var onClick
    required property var buttonColor
    required property var buttonText
    required property var buttonTextColor
    property var fontFamily: Options.font.family
    property int fill: 0
    property var fontSize: Options.font.size
    // Human-readable name for screen readers; defaults to buttonText
    // (an icon glyph for icon buttons, so set it where it matters).
    property string accessibleName: ""

    MouseArea {
        id: mouseArea
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: root.accessibleName !== "" ? root.accessibleName : root.buttonText
        anchors.fill: parent
        hoverEnabled: true // Needed for scroll wheel detection

        onClicked: () => {
            root.onClick()
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: Options.buttonRadius
        color: mouseArea.containsMouse ? Qt.lighter(root.buttonColor, 1.1) : root.buttonColor

        Behavior on color {
            ColorAnimation {
                duration: Motion.micro
                easing.type: Motion.arrive
            }
        }

        Text {
            id: icon
            color: root.buttonTextColor
            font.pixelSize: fontSize
            font.family: fontFamily
            font.bold: true
            renderType: Text.NativeRendering
            font.variableAxes: ({ "FILL": root.fill })
            anchors.centerIn: parent
            text: root.buttonText
        }
    }
}
