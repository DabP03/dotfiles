import QtQuick

import "../config/"
import "../services/"

// Right-click menu for a dock item. Desktop entry actions come first, then
// pin/unpin, then closing every window of the app.
Rectangle {
    id: root

    property var item: null

    signal closeRequested()

    readonly property real fullHeight: column.implicitHeight + 2 * 6
    readonly property real shownHeight: fullHeight

    implicitWidth: 260
    implicitHeight: fullHeight
    radius: 14
    color: Colors.base
    border.width: Options.borderWidth
    border.color: Colors.peach

    component MenuRow: Rectangle {
        id: row

        property string label: ""
        property bool danger: false
        signal clicked()

        width: parent ? parent.width : 0
        height: 32
        radius: 8
        color: mouse.containsMouse ? Colors.surface0 : "transparent"

        Behavior on color {
            ColorAnimation {
                duration: Motion.micro
                easing.type: Motion.arrive
            }
        }

        Text {
            anchors {
                left: parent.left
                right: parent.right
                verticalCenter: parent.verticalCenter
                leftMargin: 8
                rightMargin: 8
            }
            text: row.label
            color: row.danger ? Colors.red : Colors.text
            font.family: Options.font.family
            font.pixelSize: 13
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        MouseArea {
            id: mouse
            activeFocusOnTab: true
            Accessible.role: Accessible.Button
            Accessible.name: row.label
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: row.clicked()
        }
    }

    Column {
        id: column

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 6
        }
        spacing: 2

        Text {
            width: parent.width
            leftPadding: 8
            rightPadding: 8
            topPadding: 4
            bottomPadding: 4
            text: root.item ? root.item.name : ""
            color: Colors.subtext0
            font.family: Options.font.family
            font.pixelSize: 12
            font.bold: true
            elide: Text.ElideRight
        }

        Repeater {
            model: root.item && root.item.entry ? root.item.entry.actions : []

            MenuRow {
                required property var modelData
                label: modelData.name
                onClicked: {
                    modelData.execute();
                    root.closeRequested();
                }
            }
        }

        MenuRow {
            label: root.item && root.item.pinned ? qsTr("Unpin from dock") : qsTr("Pin to dock")
            onClicked: {
                DockService.togglePin(root.item);
                root.closeRequested();
            }
        }

        Rectangle {
            visible: root.item && root.item.windows && root.item.windows.length > 0
            width: parent.width - 12
            x: 6
            height: 1
            color: Colors.surface0
        }

        MenuRow {
            visible: root.item && root.item.windows && root.item.windows.length > 0
            label: qsTr("Close all windows")
            danger: true
            onClicked: {
                DockService.closeAll(root.item);
                root.closeRequested();
            }
        }
    }
}
