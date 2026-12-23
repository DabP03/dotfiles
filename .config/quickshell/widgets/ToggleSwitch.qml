import QtQuick

import "../config/"

// Simple on/off switch. It does not flip itself: bind `checked` to the real
// state and handle `clicked`, so the visual always matches the backend.
//
//   ToggleSwitch {
//       checked: NetworkService.wifiEnabled
//       enabled: NetworkService.wifiHardwareEnabled
//       onClicked: NetworkService.setWifiEnabled(!NetworkService.wifiEnabled)
//   }

Rectangle {
    id: root

    property bool checked: false
    property string backColor: Colors.blue
    property string accessibleName: ""
    signal clicked()

    implicitWidth: 44
    implicitHeight: 24
    radius: height / 2
    color: checked ? backColor : Colors.surface1
    opacity: enabled ? 1 : 0.4

    Behavior on color {
        ColorAnimation {
            duration: Motion.state
            easing.type: Motion.arrive
        }
    }

    Rectangle {
        id: knob
        width: root.height - 8
        height: width
        radius: width / 2
        anchors.verticalCenter: parent.verticalCenter
        x: root.checked ? root.width - width - 4 : 4
        color: root.checked ? Colors.base : Colors.text

        Behavior on x {
            NumberAnimation {
                duration: Motion.state
                easing.type: Motion.arrive
            }
        }
    }

    MouseArea {
        activeFocusOnTab: true
        Accessible.role: Accessible.Switch
        Accessible.name: root.accessibleName !== "" ? root.accessibleName
            : (root.checked ? qsTr("on") : qsTr("off"))
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
}
