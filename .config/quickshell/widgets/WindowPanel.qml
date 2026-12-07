import QtQuick
import QtQuick.Layouts
import Quickshell.Io

import "../config/"
import "../services/"

// Active window popup content. Mirrors the PowerPanel sizing contract with
// BarPopup:
//   implicitWidth -> popup window width
//   fullHeight    -> popup body height
//
// Float/pin target the window by address, not by "active", so a slow focus
// change or the popup's own focus grab cannot redirect them at the wrong
// window. Terminate/Kill signal the client PID reported by Hyprland.
Rectangle {
    id: root

    required property var toplevel
    property string appName: ""

    readonly property var ipc: root.toplevel && root.toplevel.lastIpcObject
        ? root.toplevel.lastIpcObject
        : null
    readonly property string address: root.ipc && root.ipc.address
        ? String(root.ipc.address)
        : ""
    readonly property bool floating: root.ipc ? root.ipc.floating === true : false
    readonly property bool pinned: root.ipc ? root.ipc.pinned === true : false
    readonly property int pid: root.ipc && root.ipc.pid ? root.ipc.pid : -1
    readonly property string windowTitle: root.toplevel && root.toplevel.title
        ? root.toplevel.title
        : ""

    signal dismissed()

    readonly property real cardPadding: 12
    readonly property int cardRadius: 12
    readonly property int cardSpacing: 8

    implicitWidth: 360
    readonly property real fullHeight: column.implicitHeight + 2 * Options.margin.outer

    Process {
        id: signalProcess
    }

    color: Colors.base
    radius: Options.radius
    border.color: Colors.peach
    border.width: Options.borderWidth
    topLeftRadius: 0
    topRightRadius: 0

    // Covers the bar's bottom stroke where the popup overlaps it (see BarPopup).
    Rectangle {
        width: parent.width - Options.borderWidth * 2
        height: Options.borderWidth
        anchors.top: parent.top
        anchors.horizontalCenter: parent.horizontalCenter
        color: Colors.base
    }

    // One action button. Kept as a tile (icon over label) to match the
    // profile tiles in PowerPanel.
    component ActionTile: Rectangle {
        id: tile
        required property string icon
        required property string label
        required property color accent
        property int iconFill: 0
        signal clicked()

        implicitHeight: 64
        radius: root.cardRadius
        color: tileMouse.containsMouse ? Colors.surface0 : Colors.mantle

        Behavior on color {
            ColorAnimation { duration: Motion.micro; easing.type: Motion.arrive }
        }

        ColumnLayout {
            anchors.centerIn: parent
            spacing: 4

            Icon {
                Layout.alignment: Qt.AlignHCenter
                text: tile.icon
                fill: tile.iconFill
                color: tile.accent
                font.pixelSize: 20
                font.family: Options.font.iconFamily
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: tile.label
                color: tileMouse.containsMouse ? Colors.text : Colors.subtext0
                font.pixelSize: 12
                font.family: Options.font.family

                Behavior on color {
                    ColorAnimation { duration: Motion.micro; easing.type: Motion.arrive }
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.clicked()
        }
    }

    ColumnLayout {
        id: column
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: Options.margin.outer
            leftMargin: Options.margin.outer
            rightMargin: Options.margin.outer
        }
        spacing: root.cardSpacing

        // ---- window identity ----
        Rectangle {
            id: headerCard
            Layout.fillWidth: true
            implicitHeight: headerRow.implicitHeight + 2 * root.cardPadding
            radius: root.cardRadius
            color: Colors.mantle

            RowLayout {
                id: headerRow
                anchors.fill: parent
                anchors.margins: root.cardPadding
                spacing: 10

                Rectangle {
                    implicitWidth: 40
                    implicitHeight: 40
                    radius: Options.buttonRadius
                    color: Colors.base

                    Icon {
                        anchors.centerIn: parent
                        text: "web_asset"
                        fill: 0
                        color: Colors.lavender
                        font.pixelSize: 20
                        font.family: Options.font.iconFamily
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        Layout.fillWidth: true
                        text: root.appName !== "" ? root.appName : "Unknown window"
                        color: Colors.text
                        font.pixelSize: 16
                        font.family: Options.font.family
                        font.bold: true
                        elide: Text.ElideRight
                    }

                    Text {
                        Layout.fillWidth: true
                        text: root.windowTitle !== "" ? root.windowTitle : "No title"
                        color: Colors.subtext0
                        font.pixelSize: 12
                        font.family: Options.font.family
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    implicitWidth: stateText.implicitWidth + 16
                    implicitHeight: stateText.implicitHeight + 6
                    radius: height / 2
                    color: Colors.base

                    Text {
                        id: stateText
                        anchors.centerIn: parent
                        text: root.floating ? "Floating" : "Tiled"
                        color: root.floating ? Colors.yellow : Colors.subtext0
                        font.pixelSize: 11
                        font.family: Options.font.family
                    }
                }
            }
        }

        // ---- actions ----
        RowLayout {
            Layout.fillWidth: true
            spacing: root.cardSpacing

            ActionTile {
                Layout.fillWidth: true
                icon: "dangerous"
                label: "Kill"
                accent: Colors.red
                onClicked: root.killWindow()
            }

            ActionTile {
                Layout.fillWidth: true
                icon: "power_settings_new"
                label: "Terminate"
                accent: Colors.blue
                onClicked: root.terminateWindow()
            }

            ActionTile {
                Layout.fillWidth: true
                icon: root.floating ? "grid_view" : "picture_in_picture_alt"
                label: root.floating ? "Unfloat" : "Float"
                accent: Colors.yellow
                onClicked: root.toggleFloating()
            }

            ActionTile {
                Layout.fillWidth: true
                icon: root.pinned ? "keep_off" : "push_pin"
                iconFill: root.pinned ? 0 : 1
                label: root.pinned ? "Unpin" : "Pin"
                accent: Colors.lavender
                onClicked: root.togglePinned()
            }
        }
    }

    function targetSelector(): string {
        return root.address !== "" ? `"address:${root.address}"` : "";
    }

    function killWindow() {
        if (root.pid <= 0)
            return;
        // SIGKILL cannot be caught or ignored.
        signalProcess.exec(["/usr/bin/kill", "-KILL", String(root.pid)]);
        root.dismissed();
    }

    function terminateWindow() {
        if (root.pid <= 0)
            return;
        // SIGTERM lets the application clean up before exiting.
        signalProcess.exec(["/usr/bin/kill", "-TERM", String(root.pid)]);
        root.dismissed();
    }

    function toggleFloating() {
        if (root.address === "")
            return;
        // Use the state shown on the tile, not "toggle", so the action always
        // does what its label says even if the refresh is a moment behind.
        const action = root.floating ? "off" : "on";
        Hyprland.dispatch(`hl.dsp.window.float({ window = ${root.targetSelector()}, action = "${action}" })`);
        root.dismissed();
    }

    function togglePinned() {
        if (root.address === "")
            return;
        // Hyprland only pins floating windows. When pinning a tiled window,
        // float it first. "on" rather than "toggle" keeps this idempotent.
        const action = root.pinned ? "off" : "on";
        if (!root.pinned && !root.floating)
            Hyprland.dispatch(`hl.dsp.window.float({ window = ${root.targetSelector()}, action = "on" })`);
        Hyprland.dispatch(`hl.dsp.window.pin({ window = ${root.targetSelector()}, action = "${action}" })`);
        root.dismissed();
    }
}
