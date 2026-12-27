pragma Singleton

import Quickshell
import Quickshell.Services.UPower
import QtQuick
import Quickshell.Io

// UPower state and power profiles for the bar pill, plus the sensors and
// history the power popup draws.
//
// CPU/GPU wattage and the backlight are sysfs-only (no Quickshell service
// exposes them), so they are sampled here:
//   - one discovery pass finds readable sensor paths (a transient sh),
//   - one resident 1 Hz sh loop emits labelled "cpu <uj>" / "gpu <uw>" lines,
//   - the backlight is read through a watched FileView and written by a
//     one-shot echo.
// Everything degrades gracefully: a sensor that is not readable (e.g. a
// root-only RAPL counter) simply does not exist, and the UI hides it.
Singleton {
    id: root

    // ---- UPower ----
    readonly property var state: UPower.displayDevice.state
    readonly property var profile: PowerProfiles.profile
    readonly property bool isLaptopBattery: UPower.displayDevice.isLaptopBattery
    readonly property bool charging: state === UPowerDeviceState.Charging
    readonly property real percentage: UPower.displayDevice.percentage
    readonly property real timeToEmpty: UPower.displayDevice.timeToEmpty
    readonly property real timeToFull: UPower.displayDevice.timeToFull
    readonly property string icon: {
        if (isLaptopBattery) {
            if (charging) {
                return "electric_bolt"
            } else if (percentage < .1) {
                return "battery_android_0"
            } else if (percentage < .25) {
                return "battery_android_1"
            } else if (percentage < .5) {
                return "battery_android_3"
            } else if (percentage < .75) {
                return "battery_android_5"
            } else {
                return "battery_android_full"
            }
        } else {
                return "power"
        }
    }

    // ---- status card text ----
    readonly property string statusText: {
        if (!isLaptopBattery)
            return qsTr("No battery detected");
        if (charging) {
            const t = formatDuration(timeToFull);
            return t ? qsTr("Charging · %1 until full").arg(t) : qsTr("Charging");
        }
        if (state === UPowerDeviceState.FullyCharged)
            return qsTr("Fully charged");
        const t = formatDuration(timeToEmpty);
        return t ? qsTr("Discharging · %1 left").arg(t) : qsTr("Discharging");
    }
    readonly property string sourceText: {
        if (!isLaptopBattery)
            return qsTr("Plugged in");
        return charging ? qsTr("Charging") : qsTr("On battery");
    }
    function formatDuration(secs: real): string {
        if (!(secs > 0))
            return "";
        const h = Math.floor(secs / 3600);
        const m = Math.floor(secs / 60) % 60;
        if (h <= 0)
            return m + " min";
        return h + " h" + (m > 0 ? " " + m + " min" : "");
    }

    // ---- CPU / GPU power ----
    // CPU: RAPL energy counter — two samples make a delta, and the counter
    // wraps at max_energy_range_uj (both exceed int32, hence real).
    // GPU: amdgpu hwmon power — instantaneous watts, no delta needed.
    property string cpuEnergyPath: ""
    property real cpuEnergyRange: 0
    property string gpuPowerPath: ""
    property string gpuUtilPath: ""

    readonly property bool hasCpuPower: cpuEnergyPath !== ""
    readonly property bool hasGpuPower: gpuPowerPath !== ""
    readonly property bool hasGpuUtil: gpuUtilPath !== ""

    property real cpuWatts: -1        // -1 = no sample yet
    property real gpuWatts: -1
    // Decaying maximum (0.995 decay per sample), not a true peak.
    property real cpuDecayingPeak: -1
    property real gpuDecayingPeak: -1

    property var cpuSpark: []        // newest last, capped at sparkSize
    property var gpuSpark: []
    property real cpuUtil: -1        // percent, -1 = no sample yet
    property real gpuUtil: -1
    property var cpuUtilSpark: []
    property var gpuUtilSpark: []
    readonly property int sparkSize: 60

    property real lastUj: 0
    // Per-kind last-sample timestamp. A single shared timestamp is wrong:
    // the sampler emits cpuutil before cpu in the same tick, so a shared
    // timestamp makes the cpu dt ~milliseconds and inflates watts ~100x.
    property var lastSampleMsByKind: ({})
    property real lastCpuBusy: 0     // /proc/stat jiffies, for the delta
    property real lastCpuTotal: 0

    // Discovery: one readable sensor of each kind, at startup.
    //   cpu: first RAPL domain with a readable energy counter
    //   gpu: first amdgpu hwmon; power1_average preferred (smoothed) over
    //        power1_input (instantaneous)
    //   bl:  first backlight device
    Process {
        id: discoverProc
        running: true
        command: ["sh", "-c", root.discoverScript]
        stdout: StdioCollector {
            onStreamFinished: {
                const text = this.text.trim();
                if (text !== "") {
                    for (const line of text.split("\n")) {
                        const parts = line.split(" ");
                        if (parts[0] === "cpu") {
                            root.cpuEnergyPath = parts[1];
                            root.cpuEnergyRange = Number(parts[2]) || 0;
                        } else if (parts[0] === "gpu") {
                            root.gpuPowerPath = parts[1];
                        } else if (parts[0] === "gpuutil") {
                            root.gpuUtilPath = parts[1];
                        } else if (parts[0] === "bl") {
                            root.backlightDir = parts[1];
                            root.backlightMax = Number(parts[2]) || 1;
                        }
                    }
                }
                root.discoveryDone = true;
                if (root.samplerUsers > 0)
                    root.startSamplerLoop();
            }
        }
    }

    // Paths are interpolated on purpose; they come from sysfs discovery.
    // No ${...} braces in the script body so the JS template literal stays
    // inert there — plain $var is enough for sh.
    readonly property string discoverScript: `
for d in /sys/class/powercap/intel-rapl*:*/; do
  if [ -r "$d/energy_uj" ] && [ -r "$d/max_energy_range_uj" ]; then
    echo "cpu $d/energy_uj $(cat $d/max_energy_range_uj 2>/dev/null)"
    break
  fi
done
gpu_avg=""; gpu_any=""; gpuslot=""
for h in /sys/class/hwmon/hwmon*/; do
  [ "$(cat $h/name 2>/dev/null)" = "amdgpu" ] || continue
  if [ -r "$h/power1_average" ]; then
    gpu_avg="$h/power1_average"
    gpuslot=$(basename $(readlink -f $h/device))
    break
  fi
  if [ -z "$gpu_any" ] && [ -r "$h/power1_input" ]; then
    gpu_any="$h/power1_input"
    gpuslot=$(basename $(readlink -f $h/device))
  fi
done
if [ -n "$gpu_avg" ]; then echo "gpu $gpu_avg"; elif [ -n "$gpu_any" ]; then echo "gpu $gpu_any"; fi
gpuutil=""
for c in /sys/class/drm/card*/device/gpu_busy_percent; do
  [ -r "$c" ] || continue
  if [ -z "$gpuutil" ]; then gpuutil="$c"; fi
  if [ -n "$gpuslot" ]; then
    cslot=$(basename $(readlink -f $(dirname $c)))
    if [ "$cslot" = "$gpuslot" ]; then gpuutil="$c"; break; fi
  fi
done
[ -n "$gpuutil" ] && echo "gpuutil $gpuutil"
for b in /sys/class/backlight/*/; do
  if [ -r "$b/brightness" ] && [ -r "$b/max_brightness" ]; then
    echo "bl $b $(cat $b/max_brightness 2>/dev/null)"
    break
  fi
done
`

    // Resident 1 Hz sampler: one sh process, started only while a power
    // panel is open (see acquireSampler). The bar pill needs only UPower,
    // so watts/sparks cost nothing for the rest of the session. A refcount
    // covers one panel per monitor being open at the same time.
    property int samplerUsers: 0
    property bool discoveryDone: false

    function acquireSampler() {
        samplerUsers++;
        if (samplerUsers === 1 && discoveryDone)
            startSamplerLoop();
    }

    function releaseSampler() {
        if (samplerUsers > 0)
            samplerUsers--;
        if (samplerUsers === 0)
            sampleProc.running = false;
    }

    Process {
        id: sampleProc
        stdout: SplitParser {
            onRead: (data) => root.sampleLine(data)
        }
    }

    function startSamplerLoop() {
        if (sampleProc.running)
            return;
        const reads = [];
        // /proc/stat is universal: CPU utilization runs everywhere.
        reads.push(`echo "cpuutil $(head -1 /proc/stat | tr -s ' ' | cut -d' ' -f2-)"`);
        if (cpuEnergyPath !== "")
            reads.push(`echo "cpu $(cat ${cpuEnergyPath} 2>/dev/null)"`);
        if (gpuPowerPath !== "")
            reads.push(`echo "gpu $(cat ${gpuPowerPath} 2>/dev/null)"`);
        if (gpuUtilPath !== "")
            reads.push(`echo "gpuutil $(cat ${gpuUtilPath} 2>/dev/null)"`);
        sampleProc.command = ["sh", "-c", "while :; do\n" + reads.join("\n") + "\nsleep 1\ndone\n"];
        sampleProc.running = true;
    }

    // Append one sample, trimming in place, then return a copy: assigning
    // the same (mutated) array back would not re-fire the property
    // notification the chart bindings depend on.
    function pushSpark(arr, value) {
        arr.push(value);
        if (arr.length > sparkSize)
            arr.splice(0, arr.length - sparkSize);
        return arr.slice();
    }

    function sampleLine(line: string) {
        const sep = line.indexOf(" ");
        if (sep < 0)
            return;
        const kind = line.slice(0, sep);
        if (kind === "cpuutil") {
            // user nice system idle iowait irq softirq steal
            const f = line.slice(sep + 1).trim().split(/\s+/).map(Number);
            if (f.length < 8 || f.some(isNaN))
                return;
            const busy = f[0] + f[1] + f[2] + f[5] + f[6] + f[7];
            const total = busy + f[3] + f[4];
            if (lastCpuTotal > 0 && total > lastCpuTotal) {
                const u = Math.max(0, Math.min(100, (busy - lastCpuBusy) / (total - lastCpuTotal) * 100));
                cpuUtil = u;
                cpuUtilSpark = pushSpark(cpuUtilSpark, u);
            }
            lastCpuBusy = busy;
            lastCpuTotal = total;
            return;
        }
        const value = Number(line.slice(sep + 1));
        if (isNaN(value))
            return;
        if (kind === "cpu") {
            const now = Date.now();
            const prev = lastSampleMsByKind.cpu ?? 0;
            const dt = prev > 0 ? (now - prev) / 1000 : 0;
            const stamps = Object.assign({}, lastSampleMsByKind);
            stamps.cpu = now;
            lastSampleMsByKind = stamps;
            if (dt <= 0) {           // first sample: baseline only
                lastUj = value;
                return;
            }
            let delta = value - lastUj;
            if (delta < 0 && cpuEnergyRange > 0)
                delta += cpuEnergyRange;   // counter wrapped
            lastUj = value;
            if (delta < 0)
                return;                   // wrapped but no range info: skip
            const watts = delta / 1e6 / dt;
            cpuWatts = watts;
            cpuDecayingPeak = Math.max(cpuDecayingPeak * 0.995, watts);
            cpuSpark = pushSpark(cpuSpark, watts);
            return;
        } else if (kind === "gpu") {
            const watts = value / 1e6;    // hwmon power is µW
            gpuWatts = watts;
            gpuDecayingPeak = Math.max(gpuDecayingPeak * 0.995, watts);
            gpuSpark = pushSpark(gpuSpark, watts);
        } else if (kind === "gpuutil") {
            const u = Math.max(0, Math.min(100, value));
            gpuUtil = u;
            gpuUtilSpark = pushSpark(gpuUtilSpark, u);
        }
    }

    // ---- history: 6 h window, one sample per minute, laptop only ----
    property var batteryHistory: []     // percent, oldest first
    property var powerHistory: []       // cpu+gpu watts, oldest first
    readonly property int historySize: 360

    Timer {
        interval: 60000
        repeat: true
        running: root.isLaptopBattery
        onTriggered: root.sampleHistory()
    }

    Component.onCompleted: {
        if (root.isLaptopBattery)
            root.sampleHistory();
    }

    function sampleHistory() {
        if (isLaptopBattery && percentage >= 0)
            batteryHistory = batteryHistory.concat([percentage * 100]).slice(-historySize);
        // Power history only accumulates while the sampler runs (panel open);
        // recording the last watts after it stops would fill the chart with
        // stale values. Battery % above is UPower-only and always sampled.
        if (sampleProc.running && (cpuWatts >= 0 || gpuWatts >= 0)) {
            const total = (cpuWatts >= 0 ? cpuWatts : 0) + (gpuWatts >= 0 ? gpuWatts : 0);
            powerHistory = powerHistory.concat([total]).slice(-historySize);
        }
    }

    // ---- brightness (sysfs backlight) ----
    property string backlightDir: ""
    property int backlightMax: 1
    readonly property bool hasBrightness: backlightDir !== ""

    FileView {
        id: backlightView
        path: root.hasBrightness ? root.backlightDir + "/brightness" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: backlightView.reload()
    }

    readonly property real brightnessPercent: {
        if (!hasBrightness || backlightMax <= 0)
            return 0;
        const v = Number(backlightView.text());
        return isNaN(v) ? 0 : Math.min(100, Math.round(v / backlightMax * 100));
    }

    // inotify on sysfs is not guaranteed, so the panel also calls this when
    // it loads to resync a slider that an external tool moved.
    function refreshBrightness() {
        if (hasBrightness)
            backlightView.reload();
    }

    // Write through the watched FileView instead of a shell string: no
    // interpolation of backlightDir into `sh -c` at all.
    function setBrightness(percent: real) {
        if (!hasBrightness)
            return;
        const p = Math.max(1, Math.min(100, Math.round(percent)));
        const raw = Math.max(1, Math.round(backlightMax * p / 100));
        backlightView.setText(String(raw));
    }
}