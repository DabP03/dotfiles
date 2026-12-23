import QtQuick

import "../config/"

// Shared enter/exit lifecycle for BarPopup and DockPopup. The popups
// differ only in anchoring (top vs bottom) and grab handling; the
// phase/progress animation was duplicated in both, so it lives here.
// Callers keep their own open()/close()/toggle() wrappers and call
// openAnim()/closeAnim() after setting their grab/anchor state.
// Root must be Item, not QtObject: SequentialAnimation children need a
// parent with a default property (Item.children). QtObject has none, so
// the animations failed with "Cannot assign to non-existent default
// property". The Item is invisible (no size/colour) inside the popup.
Item {
    id: root

    required property var popup

    // 0 closed · 1 entering · 2 open · 3 leaving
    property int phase: 0
    readonly property bool live: phase > 0
    property real progress: 0

    function openAnim() {
        exitAnim.stop()
        phase = 1
        enterAnim.restart()
    }

    function closeAnim() {
        if (phase === 0 || phase === 3)
            return
        enterAnim.stop()
        phase = 3
        exitAnim.restart()
    }

    function toggleAnim() {
        live ? closeAnim() : openAnim()
    }

    SequentialAnimation {
        id: enterAnim
        NumberAnimation {
            target: root
            property: "progress"
            to: 1
            duration: Motion.popIn
            easing.type: Motion.arrive
        }
        onFinished: root.phase = 2
    }

    SequentialAnimation {
        id: exitAnim
        NumberAnimation {
            target: root
            property: "progress"
            to: 0
            duration: Motion.popOut
            easing.type: Motion.leave
        }
        PauseAnimation { duration: 50 }
        ScriptAction {
            script: root.phase = 0
        }
    }
}
