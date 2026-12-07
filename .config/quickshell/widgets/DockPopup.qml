import QtQuick
import Quickshell
import Quickshell.Hyprland

import "../config/"

// Popup that grows upward from a dock item. Same lifecycle as BarPopup, but
// the reveal clip is anchored to the bottom so the body comes out of the dock.
PopupWindow {
    id: popup

    property Item target: null

    property alias grabActive: grab.active

    default property Component content

    readonly property Item contentItem: loader.item

    property real bodyHeight: implicitHeight
    property real progress: 0
    property int phase: 0
    readonly property bool live: phase > 0

    visible: target !== null && implicitWidth > 0 && implicitHeight > 0
    mask: Region { item: (popup.phase === 1 || popup.phase === 2) ? container : noInput }

    implicitWidth: 300
    implicitHeight: 200
    color: "transparent"

    function open() {
        if (!target)
            return;
        exitAnim.stop();
        popup.phase = 1;
        grab.active = true;
        popup.anchor.updateAnchor();
        enterAnim.restart();
    }

    function close() {
        if (popup.phase === 0 || popup.phase === 3)
            return;
        enterAnim.stop();
        popup.phase = 3;
        exitAnim.restart();
    }

    function toggle() {
        popup.live ? popup.close() : popup.open();
    }

    onTargetChanged: {
        if (popup.live)
            popup.anchor.updateAnchor();
    }

    anchor.item: popup.target
    anchor.rect.x: 0
    // The dock row has 12px of top padding, so -24 puts the popup's bottom
    // edge 12px above the dock itself.
    anchor.rect.y: -24
    anchor.rect.width: popup.target ? popup.target.width : 1
    anchor.rect.height: 0
    anchor.edges: Edges.Top
    anchor.gravity: Edges.Top
    anchor.adjustment: PopupAdjustment.SlideX

    HyprlandFocusGrab {
        id: grab
        windows: [ popup ]
        active: popup.phase === 1 || popup.phase === 2
        onCleared: popup.close()
    }

    Item {
        id: noInput
        width: 0
        height: 0
    }

    Item {
        id: container

        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        width: popup.implicitWidth
        height: popup.progress >= 1 ? popup.bodyHeight
            : Math.floor(popup.bodyHeight * popup.progress)
        clip: true

        Item {
            id: body

            anchors.bottom: parent.bottom
            width: popup.implicitWidth
            height: popup.bodyHeight

            Loader {
                id: loader
                anchors.fill: parent
                active: popup.live
                sourceComponent: popup.content
            }
        }
    }

    Behavior on bodyHeight {
        enabled: popup.phase === 2
        NumberAnimation {
            duration: Motion.grow
            easing.type: Motion.inOut
        }
    }

    SequentialAnimation {
        id: enterAnim
        NumberAnimation {
            target: popup
            property: "progress"
            to: 1
            duration: Motion.popIn
            easing.type: Motion.arrive
        }
        onFinished: popup.phase = 2
    }

    SequentialAnimation {
        id: exitAnim
        NumberAnimation {
            target: popup
            property: "progress"
            to: 0
            duration: Motion.popOut
            easing.type: Motion.leave
        }
        PauseAnimation { duration: 50 }
        ScriptAction {
            script: {
                popup.phase = 0;
                grab.active = false;
            }
        }
    }
}
