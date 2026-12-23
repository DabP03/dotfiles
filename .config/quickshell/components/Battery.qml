import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets
import Quickshell.Hyprland

import "../config/"
import "../services/"
import "../widgets/"

Rectangle {
    id: root
    required property var bar
    color: "transparent"
    implicitHeight: parent.implicitHeight - 16
    implicitWidth: icon.implicitWidth + percent.implicitWidth * Power.isLaptopBattery + 8 + 16 * !Power.isLaptopBattery
    radius: 8

    MouseArea {
        id: mouseArea1
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: qsTr("Battery")
        anchors.fill: parent
        hoverEnabled: true // Needed for scroll wheel detection

        onClicked: popup.toggle()
    }

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: mouseArea1.containsMouse ? Qt.lighter(Colors.green, 1.1) : Colors.green

        Behavior on color {
            ColorAnimation {
                duration: Motion.micro
                easing.type: Motion.arrive
            }
        }

        RowLayout {
            anchors {
                centerIn: parent
            }
            spacing: -8

            Icon {
                id: icon
                color: Colors.base 
                bottomPadding: 2
                fill: 1
                text: Power.icon
            }

            Text {
                id: percent
                visible: Power.isLaptopBattery
                color: Colors.base 
                font.pixelSize: Options.font.size
                font.family: Options.font.family
                font.bold: true
                text: " " + Math.round(Power.percentage * 100) + "%"
            }
        }

        BarPopup {
            id: popup
            target: root
            bar: root.bar
            implicitWidth: contentItem ? contentItem.implicitWidth : 0
            implicitHeight: contentItem ? contentItem.fullHeight : 0

            PowerPanel {
                anchors.fill: parent
            }
        }
    }
}
