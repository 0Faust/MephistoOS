import QtQuick
import qs.config
import qs.services

// The weather of the Mosaic look: a small flat picture in its own colours (a yellow sun, a pale
// cloud, blue rain), for the clock widget.
Image {
    id: root

    property int code: -1
    property bool day: true
    property real size: 48

    readonly property string name: Forecast.icon(code, day)
    function picture(kind) {
        const cloud = Theme.dark ? "#dfe6f0" : "#8fa3bd", sun = "#fbbc2c", moon = Theme.dark ? "#cdd6ff" : "#6f7fc4", wet = "#5aa9f8";
        const at = y => '<path transform="translate(0 ' + y + ')" fill="' + cloud + '" d="M7 19a4.6 4.6 0 0 1-.7-9.15A6.1 6.1 0 0 1 18 9.9 4.6 4.6 0 0 1 17.6 19Z"/>';
        const stroke = (c, d) => '<path fill="none" stroke="' + c + '" stroke-width="1.7" stroke-linecap="round" d="' + d + '"/>';
        const crescent = '<path fill="' + moon + '" d="M20.5 14.2A8.8 8.8 0 1 1 9.8 3.5a7 7 0 0 0 10.7 10.7Z"/>';
        switch (kind) {
        case "sun":
            return '<circle cx="12" cy="12" r="5" fill="' + sun + '"/>' + stroke(sun, "M12 1.8v2.4M12 19.8v2.4M1.8 12h2.4M19.8 12h2.4M4.8 4.8l1.7 1.7M17.5 17.5l1.7 1.7M4.8 19.2l1.7-1.7M17.5 6.5l1.7-1.7");
        case "moon":
            return crescent;
        case "cloudSun":
            return (day ? '<circle cx="16" cy="8" r="5" fill="' + sun + '"/>' : '<g transform="translate(9 0) scale(.6)">' + crescent + "</g>") + at(1.5);
        case "rain":
            return at(-3) + stroke(wet, "M8 19l-1 2.6M12.3 19l-1 2.6M16.6 19l-1 2.6");
        case "snow":
            return at(-3) + stroke(wet, "M7.5 19.4v.01M12 21.6v.01M16.5 19.4v.01M12 18.6v.01");
        case "storm":
            return at(-3) + '<path fill="' + sun + '" d="M13 14l-4 5h2.6l-1 4 4.4-5.4h-2.7Z"/>';
        case "fog":
            return at(-3) + stroke(cloud, "M5 19h14M8 22h8");
        }
        return at(0);
    }

    width: Math.round(size)
    height: width
    sourceSize: Qt.size(width * 2, width * 2)
    source: "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">' + picture(name) + "</svg>")
    mipmap: true
    retainWhileLoading: true
}
