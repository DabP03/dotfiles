import QtQuick
import Quickshell

import "../config/"
import "../services/"
import "../widgets/"

// The dock for one screen. The window itself is a fixed tall surface; only the
// dock row takes input, so the headroom above it never blocks clicks.
Item {
    id: root

    required property var panelWindow

    readonly property string style: DockService.style
    readonly property bool docked: style === "docked"
    readonly property bool autoHide: style === "auto"
    readonly property bool magnify: !docked

    readonly property var items: DockService.items

    property string popupKey: ""
    property int popupKind: 0
    readonly property var popupItem: DockService.itemByKey(root.popupKey)
    readonly property bool popupOpen: windowsPopup.live || menuPopup.live

    readonly property bool rowHovered: rowHover.hovered
    readonly property bool dockHovered: dockHover.hovered
    readonly property bool handleHovered: handleHover.hovered
    // Set by the input-area HoverHandler. Kept as a plain property (rather than
    // reading the handler's id here) so evaluating `revealed` while inputArea is
    // still being built does not create a binding cycle through the handler.
    property bool areaHovered: false
    readonly property bool revealed: !autoHide || rowHovered || dockHovered
        || handleHovered || areaHovered || popupOpen

    readonly property real pointerX: rowHover.hovered
        ? rowHover.point.position.x
        : -10000

    readonly property real bottomMargin: docked ? 0 : 14
    readonly property real dockHeight: dockRow.height
    readonly property Item inputItem: root.autoHide ? inputArea : dockRow

    function openWindows(item, anchor) {
        if (!item || !anchor)
            return;
        menuPopup.close();
        root.popupKey = item.key;
        root.popupKind = 1;
        windowsPopup.target = anchor;
        windowsPopup.open();
    }

    function openMenu(item, anchor) {
        if (!item || !anchor)
            return;
        windowsPopup.close();
        root.popupKey = item.key;
        root.popupKind = 2;
        menuPopup.target = anchor;
        menuPopup.open();
    }

    function closePopups() {
        windowsPopup.close();
        menuPopup.close();
    }

    function itemClicked(item, anchor) {
        if (!item || item.separator)
            return;

        if (root.popupOpen && root.popupKind === 1 && root.popupKey === item.key) {
            root.closePopups();
            return;
        }

        root.closePopups();

        if (!item.windows || item.windows.length === 0)
            DockService.launch(item);
        else if (item.windows.length === 1)
            DockService.activate(item);
        else
            root.openWindows(item, anchor);
    }

    function itemMiddleClicked(item) {
        if (!item || item.separator)
            return;
        DockService.launch(item);
    }

    function itemRightClicked(item, anchor) {
        if (!item || item.separator)
            return;
        root.openMenu(item, anchor);
    }

    onPopupItemChanged: {
        if (!popupItem)
            root.closePopups();
    }

    onStyleChanged: root.closePopups()

    // Thin strip along the bottom edge. It is the only input while the dock is
    // hidden, and the visible pill is a hint that the dock is there.
    Item {
        id: handle

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: 8
        visible: root.autoHide

        HoverHandler { id: handleHover }

        Rectangle {
            anchors.centerIn: parent
            width: 90
            height: 4
            radius: 2
            color: Colors.surface2
            opacity: root.autoHide && !root.revealed ? 0.8 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Motion.micro
                    easing.type: Motion.arrive
                }
            }
        }
    }

    // In auto-hide mode the input region must cover both the handle strip and
    // the revealed row. If it switched to the row alone, the pointer sitting on
    // the handle would leave the region as soon as the row slid up, and the
    // dock would oscillate between shown and hidden.
    Item {
        id: inputArea

        visible: root.autoHide
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        // Match the dock width so the reveal target is easy to hit, and keep it
        // constant between states so the region never shrinks out from under the
        // pointer as the row slides up.
        width: dockRow.width
        height: root.revealed ? parent.height - dockRow.y : 8

        HoverHandler {
            onHoveredChanged: root.areaHovered = hovered
        }
    }

    Rectangle {
        id: dockRow

        anchors {
            bottom: parent.bottom
            bottomMargin: root.bottomMargin
            horizontalCenter: parent.horizontalCenter
        }

        width: root.docked ? parent.width : row.implicitWidth + 24
        height: row.implicitHeight + 20
        radius: root.docked ? 0 : 22
        color: Colors.base
        border.width: root.docked ? 0 : Options.borderWidth
        border.color: Colors.peach

        // Docked style keeps only the top stroke, like the bar's bottom edge.
        Rectangle {
            visible: root.docked
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
            }
            height: Options.borderWidth
            color: Colors.peach
        }

        transform: Translate {
            id: slide

            y: root.autoHide && !root.revealed
                ? dockRow.height + root.bottomMargin + 6
                : 0

            Behavior on y {
                NumberAnimation {
                    duration: Motion.slide
                    easing.type: Motion.arrive
                }
            }
        }

        HoverHandler { id: dockHover }

        Row {
            id: row

            anchors {
                top: parent.top
                topMargin: 12
                horizontalCenter: parent.horizontalCenter
            }
            spacing: 8

            HoverHandler { id: rowHover }

            Repeater {
                model: ScriptModel {
                    values: root.items
                    objectProp: "key"
                }

                delegate: Item {
                    id: delegateRoot

                    required property var modelData

                    readonly property var liveItem: DockService.itemByKey(modelData.key)
                    readonly property bool isSeparator: (liveItem || modelData).separator === true
                    readonly property real centerX: x + width / 2
                    readonly property real distance: Math.abs(root.pointerX - centerX)
                    readonly property real magnifiedScale: root.magnify && root.rowHovered
                        ? 1 + 0.5 * Math.exp(-(distance * distance) / (2 * 55 * 55))
                        : 1

                    width: isSeparator ? 9 : 48
                    height: isSeparator ? 48 : 57

                    Rectangle {
                        visible: delegateRoot.isSeparator
                        anchors.centerIn: parent
                        width: 1
                        height: 38
                        radius: 1
                        color: Colors.surface2
                    }

                    DockItem {
                        id: dockItem

                        visible: !delegateRoot.isSeparator
                        item: delegateRoot.liveItem || delegateRoot.modelData
                        scaleFactor: delegateRoot.magnifiedScale
                        docked: root.docked
                        popupOpen: root.popupOpen

                        onClicked: root.itemClicked(dockItem.item, dockItem)
                        onMiddleClicked: root.itemMiddleClicked(dockItem.item)
                        onRightClicked: root.itemRightClicked(dockItem.item, dockItem)
                    }
                }
            }
        }
    }

    DockPopup {
        id: windowsPopup

        implicitWidth: contentItem ? contentItem.implicitWidth : 320
        implicitHeight: contentItem ? contentItem.fullHeight : 0
        bodyHeight: contentItem ? contentItem.shownHeight : 0

        content: Component {
            DockWindowList {
                item: root.popupItem
                onCloseRequested: root.closePopups()
            }
        }
    }

    DockPopup {
        id: menuPopup

        implicitWidth: contentItem ? contentItem.implicitWidth : 260
        implicitHeight: contentItem ? contentItem.fullHeight : 0
        bodyHeight: contentItem ? contentItem.shownHeight : 0

        content: Component {
            DockMenu {
                item: root.popupItem
                onCloseRequested: root.closePopups()
            }
        }
    }
}
