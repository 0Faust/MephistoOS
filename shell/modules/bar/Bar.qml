pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import qs.config
import qs.services

// One taskbar per screen.
Variants {
    model: Shell.desktopHeld ? [] : Shell.screens.filter(s => !Config.bar.screens || Config.bar.screens.length === 0 || Config.bar.screens.includes(s.name))

    TaskbarWindow {}
}
