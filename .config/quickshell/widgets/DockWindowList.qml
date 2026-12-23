import QtQuick
import QtQuick.Layouts

import "../config/"
import "../services/"
import "../widgets/"

// Window list for an app with more than one window.
Rectangle {
    id: root

    property var item: null

    signal closeRequested()

    readonly property real fullHeight: column.implicitHeight + 2 * 12
    readonly property real shownHeight: fullHeight

    implicitWidth: 320
    implicitHeight: fullHeight
    radius: 14
    color: Colors.base
    border.width: Options.borderWidth
    border.color: Colors.peach

    function activateWindow(toplevel) {
        if (!toplevel)
            return;
        if (toplevel.minimized)
            toplevel.minimized = false;
        toplevel.activate();
        root.closeRequested();
    }

    Column {
        id: column

        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            margins: 12
        }
        spacing: 2

        Text {
            width: parent.width
            text: root.item
                ? root.item.name + " · " + root.item.windows.length
                    + (root.item.windows.length === 1 ? " window" : " windows")
                : ""
            color: Colors.subtext0
            font.family: Options.font.family
            font.pixelSize: 12
            font.bold: true
            elide: Text.ElideRight
        }

        Item { width: 1; height: 4 }

        Repeater {
            model: root.item && root.item.windows ? root.item.windows : []

            Rectangle {
                id: row

                required property var modelData
                required property int index

                width: column.width
                height: 44
                radius: 8
                color: rowMouse.containsMouse || modelData.activated
                    ? Colors.surface0
                    : "transparent"

                Behavior on color {
                    ColorAnimation {
                        duration: Motion.micro
                        easing.type: Motion.arrive
                    }
                }

                Rectangle {
                    visible: row.modelData.activated
                    width: 3
                    height: parent.height - 12
                    radius: 2
                    color: Colors.blue
                    anchors {
                        left: parent.left
                        leftMargin: 2
                        verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: rowMouse
                    activeFocusOnTab: true
                    Accessible.role: Accessible.Button
                    Accessible.name: row.modelData.title || ""
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.activateWindow(row.modelData)
                }

                RowLayout {
                    anchors {
                        fill: parent
                        leftMargin: 10
                        rightMargin: 6
                    }
                    spacing: 10

                    Rectangle {
                        Layout.preferredWidth: 54
                        Layout.preferredHeight: 34
                        radius: 6
                        color: Colors.mantle
                        border.width: 1
                        border.color: Colors.surface1

                        AppTile {
                            anchors.centerIn: parent
                            size: 24
                            name: root.item ? root.item.name : ""
                            iconName: root.item ? root.item.icon : ""
                        }
                    }

                    Text {
                        Layout.fillWidth: true
                        Layout.minimumWidth: 0
                        text: String(row.modelData.title || "")
                        color: row.modelData.activated ? Colors.text : Colors.subtext1
                        font.family: Options.font.family
                        font.pixelSize: 13
                        elide: Text.ElideRight
                        maximumLineCount: 1
                        textFormat: Text.PlainText
                    }

                    Rectangle {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
                        radius: 6
                        color: closeMouse.containsMouse ? Colors.surface1 : "transparent"

                        Behavior on color {
                            ColorAnimation {
                                duration: Motion.micro
                                easing.type: Motion.arrive
                            }
                        }

                        Icon {
                            anchors.centerIn: parent
                            text: "close"
                            fill: 0
                            color: closeMouse.containsMouse ? Colors.text : Colors.subtext0
                            font.pixelSize: 14
                        }

                        MouseArea {
                            id: closeMouse
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: qsTr("Close window")
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (row.modelData)
                                    row.modelData.close();
                            }
                        }
                    }
                }
            }
        }
    }
}
