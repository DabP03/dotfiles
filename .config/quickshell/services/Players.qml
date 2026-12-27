pragma Singleton

import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import QtQml

import "../config/"

Singleton {
    id: root

    readonly property list<MprisPlayer> list: Mpris.players.values
    readonly property var playbackStates: list.map(p => p.playbackState)

    property MprisPlayer lastConfirmedPlaying: null

    // Track when each player last *started* playing so that, when several
    // players are playing at once, we can prefer the most recently started one
    // (e.g. play Spotify after Strawberry -> show Spotify) instead of always
    // picking the first player in Mpris.players.values. Records a transition
    // from not-playing to playing, so pausing one and starting another (or
    // resuming) updates its timestamp.
    property var startTimes: ({})
    property var prevStates: ({})

    // Normalized once: shownPlayers is static config, so membership tests
    // should not re-normalize every identity on every evaluation.
    readonly property var shownSet: {
        const s = new Set();
        for (const id of shownPlayers)
            s.add(normId(id));
        return s;
    }

    property int reconputeToken: 0

    // A player appears already playing (e.g. at startup): count it as a
    // start, matching the old first-snapshot behavior.
    function notePlayer(player) {
        const id = normId(getIdentity(player))
        prevStates[id] = player.playbackState
        if (player.playbackState === MprisPlaybackState.Playing)
            startTimes[id] = Date.now()
    }

    // Drop bookkeeping for players that left `list`.
    function pruneStalePlayers() {
        const ids = new Set()
        for (const p of list)
            ids.add(normId(getIdentity(p)))
        for (const id of Object.keys(prevStates)) {
            if (!ids.has(id)) {
                delete prevStates[id]
                delete startTimes[id]
            }
        }
    }

    onListChanged: pruneStalePlayers()

    // One Connections per player (same Instantiator pattern as
    // NetworkService's wifi list): playbackStateChanged is a NOTIFY
    // signal, so transitions are pushed instead of polled. startTimes /
    // prevStates are mutated in place and reconputeToken bumped, which is
    // what re-evaluates candidatePlaying.
    function onPlayerStateChanged(player) {
        const id = normId(getIdentity(player))
        const prev = prevStates[id]
        const now = player.playbackState
        if (prev !== MprisPlaybackState.Playing && now === MprisPlaybackState.Playing) {
            startTimes[id] = Date.now()
            // A manual pick yields when some other tracked player starts.
            if (shownSet.has(id) && props.manualActive && props.manualActive !== player)
                props.manualActive = null
        }
        prevStates[id] = now
        reconputeToken = reconputeToken + 1
    }

    Instantiator {
        model: root.list

        delegate: Connections {
            target: modelData

            Component.onCompleted: root.notePlayer(modelData)

            function onPlaybackStateChanged() {
                root.onPlayerStateChanged(modelData)
            }
        }
    }

    readonly property MprisPlayer candidatePlaying: {
        reconputeToken
        playbackStates
        let best = null
        let bestTime = -1
        for (const p of list) {
            const id = normId(getIdentity(p))
            if (shownSet.has(id) && p.playbackState === MprisPlaybackState.Playing) {
                const t = startTimes[id] ?? 0
                if (t >= bestTime) {
                    best = p
                    bestTime = t
                }
            }
        }
        return best
    }

    // Only update lastConfirmedPlaying when something IS playing (not when it drops)
    onCandidatePlayingChanged: {
        if (candidatePlaying) lastConfirmedPlaying = candidatePlaying
    }

    readonly property MprisPlayer active: {
        playbackStates

        if (props.manualActive?.playbackState === MprisPlaybackState.Playing)
        return props.manualActive

        if (candidatePlaying) return candidatePlaying

        // Hold the last known playing player during the brief gap between
        // tracks, but only while it is still in `list`: a player that has
        // exited must not keep `active` pointing at a removed object.
        if (lastConfirmedPlaying) {
            for (const p of list) {
                if (p === lastConfirmedPlaying)
                    return lastConfirmedPlaying;
            }
        }

        if (props.manualActive) return props.manualActive

        const defaultId = normId(Options.defaultPlayer)
        return list.find(p => normId(getIdentity(p)) === defaultId)
            ?? list.find(p => shownSet.has(normId(getIdentity(p))))
            ?? null
    }
    readonly property real volume: active?.volume ?? 1
    property list<var> shownPlayers: [
        "spotify",
        "tidal-hifi",
        "strawberry",
        "vox scripti",
        "rox",
        "spotifast"
    ]
    readonly property string songInfo: {
        if (!active || !active.trackTitle) return ""
        if (active.trackArtist)
        return qsTr("%1 - %2").arg(active.trackTitle).arg(active.trackArtist)
        return active.trackTitle
    }
    property alias manualActive: props.manualActive

    // Icon glyph + display name per player identity. Add entries here as needed;
    // falls back to a generic music icon / the raw identity string.
    readonly property var playerIcons: ({
        "spotify": "spotify",
        "tidal-hifi": "tidal-hifi",
        "strawberry": "org.strawberrymusicplayer.strawberry",
        "spotifast" : "spotifast",
        "rox": "rox",
    })
    readonly property var playerNames: ({
        "spotify": "Spotify",
        "tidal-hifi": "Tidal",
        "strawberry": "Strawberry",
        "vox scripti": "Vox Scripti",
        "spotifast" : "Spotifast",
        "rox": "rox"
    })

    function getSourceIcon(identity: string): string {
        return playerIcons[normId(identity)] ?? ""
    }

    function getSourceName(identity: string): string {
        return playerNames[normId(identity)] ?? identity
    }

    function formatTime(seconds: real): string {
        if (!seconds || seconds < 0) return "0:00"
        const total = Math.floor(seconds)
        const mins = Math.floor(total / 60)
        const secs = total % 60
        return mins + ":" + (secs < 10 ? "0" : "") + secs
    }

    function getIdentity(player: MprisPlayer): string {
        return player.identity;
    }

    // Normalize an identity to a stable lowercase key so lookups are
    // case-insensitive. MPRIS exposes e.g. "Spotify" but players may also
    // report "spotify"; we don't want that to break shownPlayers/startTimes.
    function normId(id: string): string {
        return String(id).toLowerCase()
    }


    function changeVolume(amount: real): void {
        const active = root.active;
        if (active.canControl && active.volumeSupported) {
            let new_volume = active.volume + amount;
            active.volume = new_volume > 1.0 ? 1.0 : new_volume < 0.0 ? 0.0 : new_volume
        }
    }

    function shuffle(): void {
        const active = root.active;
        if (active.shuffleSupported) {
            active.shuffle = !active.shuffle;
        }
    }

    function loop(): void {
        const active = root.active;
        if (active.loopSupported) {
            switch (active.loopState) {
                case MprisLoopState.Playlist:
                    active.loopState = MprisLoopState.Track;
                    break;
                case MprisLoopState.Track:
                    active.loopState = MprisLoopState.None;
                    break;
                case MprisLoopState.None:
                    active.loopState = MprisLoopState.Playlist;
                    break;
            }
        }
    }


    function play(): void {
        const active = root.active;
        if (active?.canPlay)
        active.play();
    }

    function pause(): void {
        const active = root.active;
        if (active?.canPause)
        active.pause();
    }

    function playPause(): void {
        const active = root.active;
        if (active?.canTogglePlaying)
        active.togglePlaying();
    }

    function previous(): void {
        const active = root.active;
        if (active?.canGoPrevious)
        active.previous();
    }

    function next(): void {
        const active = root.active;
        if (active?.canGoNext)
        active.next();
    }

    function stop(): void {
        root.active?.stop();
    }


    // No Connections handler here: `songInfo` is a declarative binding
    // (lines 126-131) and an imperative `songInfo = ...` would permanently
    // tear that binding down. Position nudging is handled by
    // positionTimer's `running` binding below.

    // MPRIS players rarely push position updates on their own, so nudge it
    // along manually while something is playing (see Quickshell docs for
    // MprisPlayer.position). Consumers like a seek slider bind to
    // Players.active.position and rely on this to stay current.
    Timer {
        id: positionTimer
        running: root.active != null && root.active.playbackState == MprisPlaybackState.Playing
        interval: 1000
        repeat: true
        onTriggered: root.active.positionChanged()
    }



    PersistentProperties {
        id: props

        property MprisPlayer manualActive

        reloadableId: "players"
    }

}
