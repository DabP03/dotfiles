import QtQuick

import "../config/"
import "../services/"
import "../widgets/"

// One app on the dock: a 48px tile, window dots, a tooltip and a notification
// badge. Magnification is passed in by the dock row so the layout never moves.
Item {
    id: root

    required property var item
    property real scaleFactor: 1
    property bool docked: false
    property bool popupOpen: false

    signal clicked()
    signal middleClicked()
    signal rightClicked()

    // Drag-to-reorder gestures. Pinned tiles only; emitted from the MouseArea.
    // dragMoved/dragEnded carry the pointer x in scene coordinates so the dock
    // can convert it to row coordinates regardless of the tile's own transform.
    signal dragStarted()
    signal dragMoved(real sceneX)
    signal dragEnded(real sceneX)
    signal dragCanceled()

    property real pressX: 0
    property real pressY: 0
    property bool dragCandidate: false
    property bool dragging: false

    readonly property bool active: DockService.isActive(item)
    readonly property bool launching: DockService.isLaunching(item)
    readonly property int badge: DockService.badgeCount(item)
    readonly property int activeDot: DockService.activeWindowIndex(item)
    readonly property bool showTooltip: hover.hovered && !root.popupOpen
        && !root.dragging && root.item && !root.item.separator

    property real bounceOffset: 0

    implicitWidth: 48
    implicitHeight: iconWrap.height + 5 + dots.height

    HoverHandler { id: hover }

    Item {
        id: iconWrap

        width: 48
        height: 48
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top

        transformOrigin: Item.Bottom
        scale: root.scaleFactor * (root.dragging ? 1.08 : 1)
        z: root.scaleFactor > 1.001 ? 2 : 0
        transform: Translate { y: root.bounceOffset }

        Behavior on scale {
            NumberAnimation {
                duration: 90
                easing.type: Easing.OutCubic
            }
        }

        AppTile {
            anchors.fill: parent
            size: 48
            name: root.item && root.item.name ? root.item.name : ""
            iconName: root.item && root.item.icon ? root.item.icon : ""
        }
    }

    // One dot per window, capped at three. The focused window is a wide accent
    // pill instead of a dot.
    Row {
        id: dots
        anchors.top: iconWrap.bottom
        anchors.topMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        height: 4
        spacing: 3

        Repeater {
            model: root.item && root.item.windows
                ? Math.min(root.item.windows.length, 3)
                : 0

            Rectangle {
                required property int index
                width: index === root.activeDot ? 14 : 4
                height: 4
                radius: 2
                color: index === root.activeDot ? Colors.blue : Colors.subtext0

                Behavior on width {
                    NumberAnimation {
                        duration: Motion.pop
                        easing.type: Motion.arrive
                    }
                }

                Behavior on color {
                    ColorAnimation {
                        duration: Motion.state
                        easing.type: Motion.arrive
                    }
                }
            }
        }
    }

    Rectangle {
        id: badgeRect
        visible: root.badge > 0
        z: 4

        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: -5 - iconWrap.height * (iconWrap.scale - 1)
        anchors.rightMargin: -5

        implicitWidth: Math.max(18, badgeText.implicitWidth + 10)
        implicitHeight: 18
        radius: 9
        color: Colors.red
        border.width: 2
        border.color: Colors.base

        Text {
            id: badgeText
            anchors.centerIn: parent
            text: root.badge > 99 ? "99+" : String(root.badge)
            color: Colors.base
            font.family: Options.font.family
            font.pixelSize: 11
            font.bold: true
        }
    }

    Rectangle {
        id: tooltip
        visible: opacity > 0
        opacity: root.showTooltip ? 1 : 0
        z: 10

        width: Math.max(54, tooltipText.implicitWidth + 20)
        height: tooltipText.implicitHeight + 8
        x: (parent.width - width) / 2
        // 30px above the item, as in the mockup. A magnified icon grows 24px
        // upward, so the tooltip still clears it.
        y: -height - 30

        radius: 8
        color: Colors.surface0
        border.width: 1
        border.color: Colors.surface2

        Behavior on opacity {
            NumberAnimation {
                duration: Motion.micro
                easing.type: Motion.arrive
            }
        }

        Text {
            id: tooltipText
            anchors.centerIn: parent
            text: root.item && root.item.name ? root.item.name : ""
            color: Colors.text
            font.family: Options.font.family
            font.pixelSize: 12
            font.weight: Font.Medium
        }
    }

    MouseArea {
        id: mouseArea
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: root.item && root.item.name ? root.item.name : ""
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton

        // Scene coordinate of the pointer, independent of the tile's own drag
        // translation (the transform cancels out when mapping back to scene).
        function pointerSceneX(mouse) {
            return mouseArea.mapToItem(null, mouse.x, mouse.y).x;
        }

        onPressed: (mouse) => {
            root.pressX = mouse.x;
            root.pressY = mouse.y;
            root.dragging = false;
            root.dragCandidate = mouse.button === Qt.LeftButton
                && root.item && root.item.pinned === true
                && root.item.separator !== true;
        }

        onPositionChanged: (mouse) => {
            if (!root.dragCandidate || !mouseArea.pressed)
                return;
            if (!root.dragging) {
                const dx = Math.abs(mouse.x - root.pressX);
                const dy = Math.abs(mouse.y - root.pressY);
                // Require a deliberate horizontal move so a vertical hover
                // toward the tooltip never starts a drag.
                if (dx > 6 && dx >= dy) {
                    root.dragging = true;
                    root.dragStarted();
                }
            }
            if (root.dragging)
                root.dragMoved(pointerSceneX(mouse));
        }

        onReleased: (mouse) => {
            const wasDragging = root.dragging;
            root.dragging = false;
            root.dragCandidate = false;

            if (wasDragging) {
                root.dragMoved(pointerSceneX(mouse));
                root.dragEnded(pointerSceneX(mouse));
                return;
            }

            if (mouse.button === Qt.LeftButton)
                root.clicked();
            else if (mouse.button === Qt.MiddleButton)
                root.middleClicked();
            else if (mouse.button === Qt.RightButton)
                root.rightClicked();
        }

        onCanceled: {
            const wasDragging = root.dragging;
            root.dragging = false;
            root.dragCandidate = false;
            if (wasDragging)
                root.dragCanceled();
        }
    }

    SequentialAnimation {
        id: bounceAnim

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: -16
            duration: 140
            easing.type: Easing.OutCubic
        }

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: -4
            duration: 140
            easing.type: Easing.InOutCubic
        }

        NumberAnimation {
            target: root
            property: "bounceOffset"
            to: 0
            duration: 180
            easing.type: Easing.OutBounce
        }
    }

    onLaunchingChanged: {
        if (launching)
            bounceAnim.restart();
    }

    Component.onCompleted: {
        if (launching)
            bounceAnim.start();
    }
}
