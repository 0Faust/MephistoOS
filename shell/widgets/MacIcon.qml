pragma ComponentBehavior: Bound

import QtQuick

// Compatibility shim for AngelOS plugins that reference MacIcon.
// MephistoOS does not ship the Golden Gate Mac look, so this renders nothing.
Item {
    property string name: ""
    property int size: 16
    property int stroke: 1
    property color color: "#000000"
    visible: false
    implicitWidth: 0
    implicitHeight: 0
}
EOF