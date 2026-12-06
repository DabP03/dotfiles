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
            return "No battery detected";
        if (charging) {
            const t = formatDuration(timeToFull);
            return t ? "Charging · " + t + " until full" : "Charging";
        }
        if (state === UPowerDeviceState.FullyCharged)
            return "Fully charged";
        const t = formatDuration(timeToEmpty);
        return t ? "Discharging · " + t + " left" : "Discharging";
    }
    readonly property string sourceText: {
        if (!isLaptopBattery)
            return "Plugged in";
        return charging ? "Charging" : "On battery";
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

    readonly property bool hasCpuPower: cpuEnergyPath !== ""
    readonly property bool hasGpuPower: gpuPowerPath !== ""

    property real cpuWatts: -1        // -1 = no sample yet
    property real gpuWatts: -1
    property real cpuPeak: -1
    property real gpuPeak: -1

    property var cpuSpark: []        // newest last, capped at sparkSize
    property var gpuSpark: []
    readonly property int sparkSize: 60

    property real lastUj: 0
    property real lastSampleMs: 0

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
                        } else if (parts[0] === "bl") {
                            root.backlightDir = parts[1];
                            root.backlightMax = Number(parts[2]) || 1;
                        }
                    }
                }
                root.startSampler();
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
gpu_avg=""; gpu_any=""
for h in /sys/class/hwmon/hwmon*/; do
  [ "$(cat $h/name 2>/dev/null)" = "amdgpu" ] || continue
  if [ -r "$h/power1_average" ]; then gpu_avg="$h/power1_average"; break; fi
  if [ -z "$gpu_any" ] && [ -r "$h/power1_input" ]; then gpu_any="$h/power1_input"; fi
done
if [ -n "$gpu_avg" ]; then echo "gpu $gpu_avg"; elif [ -n "$gpu_any" ]; then echo "gpu $gpu_any"; fi
for b in /sys/class/backlight/*/; do
  if [ -r "$b/brightness" ] && [ -r "$b/max_brightness" ]; then
    echo "bl $b $(cat $b/max_brightness 2>/dev/null)"
    break
  fi
done
`

    // Resident 1 Hz sampler: one sh process for the whole shell.
    Process {
        id: sampleProc
        stdout: SplitParser {
            onRead: (data) => root.sampleLine(data)
        }
    }

    function startSampler() {
        const reads = [];
        if (cpuEnergyPath !== "")
            reads.push(`echo "cpu $(cat ${cpuEnergyPath} 2>/dev/null)"`);
        if (gpuPowerPath !== "")
            reads.push(`echo "gpu $(cat ${gpuPowerPath} 2>/dev/null)"`);
        if (reads.length === 0)
            return;
        sampleProc.command = ["sh", "-c", "while :; do\n" + reads.join("\n") + "\nsleep 1\ndone\n"];
        sampleProc.running = true;
    }

    function sampleLine(line: string) {
        const sep = line.indexOf(" ");
        if (sep < 0)
            return;
        const kind = line.slice(0, sep);
        const value = Number(line.slice(sep + 1));
        if (isNaN(value))
            return;

        const now = Date.now();
        const dt = lastSampleMs > 0 ? (now - lastSampleMs) / 1000 : 0;
        lastSampleMs = now;

        if (kind === "cpu") {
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
            cpuPeak = Math.max(cpuPeak * 0.995, watts);
            cpuSpark = cpuSpark.concat([watts]).slice(-sparkSize);
        } else if (kind === "gpu") {
            const watts = value / 1e6;    // hwmon power is µW
            gpuWatts = watts;
            gpuPeak = Math.max(gpuPeak * 0.995, watts);
            gpuSpark = gpuSpark.concat([watts]).slice(-sparkSize);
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
        if (cpuWatts >= 0 || gpuWatts >= 0) {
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

    Process {
        id: brightnessWriteProc
    }

    function setBrightness(percent: real) {
        if (!hasBrightness)
            return;
        const p = Math.max(1, Math.min(100, Math.round(percent)));
        const raw = Math.max(1, Math.round(backlightMax * p / 100));
        brightnessWriteProc.exec(["sh", "-c", "echo " + raw + " > " + backlightDir + "/brightness"]);
    }
}