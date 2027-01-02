pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import "BatteryRules.js" as BatteryRules

// 60 Hz off the charger (Settings → Battery, the battery's panels): the laptop's own screen goes
// to the rate nearest 60 at the same size. A runtime override of the compositor
// (mephisto_outputs.py rate), never in the settings, so the user's own rate is back the moment it
// is let go. A service of its own: Laptop needs Outputs, Power needs Laptop.
Singleton {
    id: root

    readonly property string calmMode: Outputs.inner && !DemoGuard.nested ? BatteryRules.calmMode(Outputs.outputs[Outputs.inner].modes) : ""
    readonly property bool available: Power.hasBattery && calmMode !== ""
    property bool ownRate: false      // a rate picked by hand on battery: kept until the charger is back
    readonly property bool want: available && Config.laptop.batteryRate && Power.discharging && !ownRate && !(Config.gaming.batteryFullRate && GameWatch.active)
    readonly property bool held: Outputs.heldMode !== ""

    onWantChanged: later.restart()
    Connections {
        target: Power
        function onPluggedIn() {
            root.ownRate = false;
        }
    }
    Connections {
        target: Outputs
        function onOwnRatePicked() {
            root.ownRate = true;
        }
    }
    // the first time after UPower has answered: a restart on battery must not flash the screen;
    // and on the charger too: a shell that went down on battery may have left 60 Hz behind
    Timer {
        id: later
        running: Config.ready && !Shell.dev && root.available
        interval: 1500
        onTriggered: {
            if (!Outputs.inner || Shell.dev)
                return;
            if (worker.running || !Power.settled) {
                restart();
                return;
            }
            worker.mode = root.want ? root.calmMode : "";
            worker.command = ["python3", Quickshell.shellDir + "/../adapter/mephisto_outputs.py", "rate", JSON.stringify({
                    "output": Outputs.inner,
                    "mode": worker.mode
                })];
            worker.running = true;
        }
    }
    Process {
        id: worker
        property string mode: ""
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const r = JSON.parse(text);
                    if (!r.ok) {
                        console.warn("BatteryRate:", r.error);
                        return;
                    }
                    Outputs.configuredMode = r.configured;
                    Outputs.heldMode = worker.mode;
                } catch (e) {
                    console.warn("BatteryRate:", e);
                }
            }
        }
        onExited: if ((mode !== "") !== root.want)
            later.restart()
    }
}
