pragma Singleton

import QtQuick
import Quickshell
import qs.config

// Nested-session safety: system actions must never reach the real machine.
// run.fish sets MEPHISTO_NESTED=1; every guard then writes down what was asked
// and shows a short message instead of running it.
Singleton {
    id: root

    readonly property bool nested: Quickshell.env("MEPHISTO_NESTED") === "1"
    property string message: ""
    property string lastAction: ""

    function block(action) {
        if (!nested)
            return false;
        lastAction = action;
        message = I18n.t("Демо-режим: «%1» не выполнено. Настоящая система не тронута.", "Demo mode: «%1» was not done. The real system is untouched.").arg(action);
        console.log("demo guard: " + action + " blocked");
        hide.restart();
        return true;
    }

    Timer {
        id: hide
        interval: 4500
        onTriggered: root.message = ""
    }
}
