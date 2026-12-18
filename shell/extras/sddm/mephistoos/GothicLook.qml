import QtQuick

// MephistoOS login, the "gothic" look: the desktop's blood-moon castle kept sharp, a bronze medallion
// with the user's portrait whose rings answer the password (a golden breath while it is checked,
// blood-red cracks for a wrong one, a warm halo for the right one), a big serif clock with a filigree
// divider, one obsidian field and one compact button. Power is three bare gold icons in the corner.
// No box, no taskbar. Colours of its own (bronze, ivory, crimson). Other screens: the picture only.
// (The same look for the lock screen: modules/lock/GothicLock.qml.)
Rectangle {
    id: root

    // the login is on this screen (Main.qml sets it)
    property bool primary: true
    // one art pixel (Main.qml reads it from every look)
    readonly property int u: g.u
    color: root.cVoid

    function conf(key, fallback) {
        const v = typeof config !== "undefined" && config ? config[key] : undefined;
        return v === undefined || v === null || String(v) === "" ? fallback : String(v);
    }

    // the first installed family of the wished ones (the theme has no serif of its own to ship)
    function pickFamily(wished, fallbacks) {
        const have = Qt.fontFamilies();
        const list = (wished !== "" ? [wished] : []).concat(fallbacks);
        for (const f of list)
            if (have.indexOf(f) >= 0)
                return f;
        return fallbacks[fallbacks.length - 1];
    }

    readonly property bool compactStage: root.height < 780 || root.width < 1100
    readonly property bool pixelMode: conf("fontMode", "serif") === "pixel"
    readonly property bool wallpaperSmooth: conf("wallpaperSmooth", "false") === "true"
    readonly property bool showBrand: conf("showBrand", "false") === "true"
    readonly property string brandText: conf("brand", "MephistoOS")
    // Все 4 PNG-кольца нормализованы на концентрической сетке 512x512 (r_in=154 px, центр 256,256)
    readonly property int medallionBase: Math.max(180, Math.min(320, parseInt(conf("medallionLayerSize", "264"), 10) || 264))
    readonly property int medallionLayerSize: root.compactStage ? Math.round(medallionBase * 0.80) : medallionBase
    readonly property int avatarSize: Math.round(medallionLayerSize * 0.625)

    // Палитра v3 (DESIGN_SYSTEM_V3.md)
    readonly property color cVoid: "#090607"
    readonly property color cObsidian: "#0e0a0b"
    readonly property color cBronzeDark: "#4a372a"
    readonly property color cBronze: "#9a7c52"
    readonly property color cGold: "#d8b580"
    readonly property color cIvory: "#f2e8de"
    readonly property color cAsh: "#baa89d"
    readonly property color cCrimsonBtn: "#5a181e"
    readonly property color cCrimsonHover: "#742129"
    readonly property color cCrimsonPress: "#3d1014"
    readonly property color cEmber: "#e8832a"
    readonly property color cMoltenGold: "#f5d28e"
    readonly property color cError: "#e0382e"
    readonly property color cSuccess: "#f0c988"

    Greeter {
        id: g
        screenW: root.width
        screenH: root.height
    }

    // Шрифты (авто-fallback на шрифты MephistoOS)
    FontLoader {
        id: flHell
        source: Qt.resolvedUrl("fonts/Jacquard12Hell-Regular.ttf")
    }
    FontLoader {
        id: flCozette
        source: Qt.resolvedUrl("fonts/CozetteVectorBold.ttf")
    }
    FontLoader {
        id: flMono
        source: Qt.resolvedUrl("fonts/DepartureMono-Regular.otf")
    }

    readonly property string titleFont: root.pixelMode
        ? (flHell.status === FontLoader.Ready ? flHell.name : g.gothicFont)
        : pickFamily(conf("titleFontFamily", ""), ["Cinzel", "Noto Serif Display", "Noto Serif", "DejaVu Serif", "serif"])
    readonly property string bodyFont: root.pixelMode
        ? (flCozette.status === FontLoader.Ready ? flCozette.name : g.bodyFont)
        : pickFamily(conf("bodyFontFamily", ""), ["Cormorant Garamond", "Noto Serif", "DejaVu Serif", "serif"])
    readonly property string monoFont: flMono.status === FontLoader.Ready ? flMono.name : bodyFont
    readonly property int textRender: root.pixelMode ? Text.NativeRendering : Text.QtRendering

    property bool showPw: false
    property bool sessionOpen: false
    property int armedPowerIndex: -1
    property string armedPowerLabel: ""
    property real beamProgress: 0.0
    property real errorFlash: 0.0
    property real successBurst: 0.0

    readonly property string authState: g.live
        ? "success"
        : (g.fails > 0 && failTimer.running)
            ? "error"
            : g.busy
                ? "checking"
                : "idle"

    function disarmPower() {
        root.armedPowerIndex = -1;
        root.armedPowerLabel = "";
        armTimer.stop();
    }

    function handlePower(idx, item) {
        if (!item)
            return;
        if (item.icon === "moon") {
            disarmPower();
            item.run();
            return;
        }
        if (root.armedPowerIndex === idx) {
            disarmPower();
            item.run();
        } else {
            root.armedPowerIndex = idx;
            root.armedPowerLabel = g.t("Нажмите ещё раз: ", "Click again: ") + item.label;
            armTimer.restart();
        }
    }

    function powerSprite(iconName) {
        if (iconName === "moon")
            return Qt.resolvedUrl("assets/gothic/power_sleep.png");
        if (iconName === "reboot" || iconName === "restart" || iconName === "refresh")
            return Qt.resolvedUrl("assets/gothic/power_reboot.png");
        return Qt.resolvedUrl("assets/gothic/power_shutdown.png");
    }

    // ---- 1. Фон: чистый замок, кровавая луна и открытый лавовый мост ----
    Image {
        id: wallpaper
        property int tryIndex: 0
        readonly property var candidates: g.wallCandidates
        anchors.fill: parent
        source: candidates.length > 0 ? Qt.resolvedUrl(candidates[Math.min(tryIndex, candidates.length - 1)]) : ""
        fillMode: Image.PreserveAspectCrop
        smooth: root.wallpaperSmooth
        mipmap: root.wallpaperSmooth
        asynchronous: false
        onStatusChanged: if (status === Image.Error && tryIndex < candidates.length - 1)
            tryIndex++
    }

    // Вертикальная тёмная дымка-вуаль для читаемости центра (без blur обоев)
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: Qt.rgba(0.035, 0.02, 0.025, 0.56) }
            GradientStop { position: 0.28; color: Qt.rgba(0.04, 0.022, 0.026, 0.24) }
            GradientStop { position: 0.52; color: Qt.rgba(0.035, 0.018, 0.022, 0.36) }
            GradientStop { position: 0.78; color: Qt.rgba(0.035, 0.018, 0.022, 0.20) }
            GradientStop { position: 1.0; color: Qt.rgba(0.02, 0.012, 0.015, 0.72) }
        }
    }

    // Мягкая радиальная виньетка по углам
    Canvas {
        anchors.fill: parent
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        Component.onCompleted: requestPaint()
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const gRad = ctx.createRadialGradient(w * 0.5, h * 0.45, Math.min(w, h) * 0.20, w * 0.5, h * 0.48, Math.max(w, h) * 0.76);
            gRad.addColorStop(0.0, "rgba(9, 6, 7, 0.0)");
            gRad.addColorStop(0.58, "rgba(9, 6, 7, 0.14)");
            gRad.addColorStop(1.0, "rgba(4, 3, 4, 0.62)");
            ctx.fillStyle = gRad;
            ctx.fillRect(0, 0, w, h);
        }
    }

    // Клик по фону закрывает попап сессий, снимает арм питания и возвращает фокус
    MouseArea {
        anchors.fill: parent
        onClicked: {
            root.sessionOpen = false;
            root.disarmPower();
            if (root.primary)
                pw.forceActiveFocus();
        }
    }

    // ---- 2. Правый верхний угол: 3 чистые золотые иконки питания без квадратов ----
    Row {
        id: topPower
        visible: root.primary && g.power.length > 0
        z: 40
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: root.compactStage ? 18 : 28
        anchors.rightMargin: root.compactStage ? 20 : 32
        spacing: 10

        Repeater {
            model: g.power
            Item {
                id: pBtn
                required property int index
                required property var modelData
                readonly property bool armed: root.armedPowerIndex === index
                width: 36
                height: 36

                Rectangle {
                    anchors.centerIn: parent
                    width: 32
                    height: 32
                    radius: 16
                    color: pBtn.armed
                        ? Qt.alpha(root.cError, 0.26)
                        : pMouse.containsMouse
                            ? Qt.alpha(root.cGold, 0.14)
                            : "transparent"
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Image {
                    anchors.centerIn: parent
                    width: 24
                    height: 24
                    source: root.powerSprite(pBtn.modelData.icon)
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    opacity: pBtn.armed ? 1.0 : pMouse.containsMouse ? 1.0 : 0.80
                    scale: pMouse.pressed ? 0.92 : pMouse.containsMouse ? 1.10 : 1.0
                    Behavior on scale { NumberAnimation { duration: 130; easing.type: Easing.OutCubic } }
                    Behavior on opacity { NumberAnimation { duration: 130 } }
                }

                MouseArea {
                    id: pMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.sessionOpen = false;
                        root.handlePower(pBtn.index, pBtn.modelData);
                    }
                }
            }
        }
    }

    // Плашка подтверждения перезагрузки / выключения
    Rectangle {
        visible: root.primary && root.armedPowerIndex >= 0
        z: 50
        anchors.top: topPower.bottom
        anchors.topMargin: 8
        anchors.right: topPower.right
        width: armTxt.implicitWidth + 24
        height: 28
        radius: 2
        color: Qt.alpha(root.cObsidian, 0.88)
        border.width: 1
        border.color: Qt.alpha(root.cError, 0.72)

        Text {
            id: armTxt
            anchors.centerIn: parent
            text: root.armedPowerLabel
            color: "#ff9b96"
            font.family: root.bodyFont
            font.pixelSize: 13
            renderType: root.textRender
        }
    }

    // ---- 3. Основной центр (без коробки login.exe) ----
    Column {
        id: centerStage
        visible: root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.max(24, Math.round((root.height - height) * 0.45))
        spacing: 0

        Text {
            visible: root.showBrand
            anchors.horizontalCenter: parent.horizontalCenter
            bottomPadding: 10
            text: root.brandText.toUpperCase()
            color: Qt.alpha(root.cGold, 0.78)
            font.family: root.titleFont
            font.pixelSize: 14
            font.letterSpacing: 4
            renderType: root.textRender
        }

        // Часы
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: g.clockText(false)
            color: root.cIvory
            font.family: root.titleFont
            font.pixelSize: root.compactStage ? 64 : (root.pixelMode ? 72 : 84)
            font.letterSpacing: root.pixelMode ? 0 : 4
            style: Text.Outline
            styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.72)
            renderType: root.textRender
        }

        // Тонкий разделитель под часами
        Image {
            anchors.horizontalCenter: parent.horizontalCenter
            width: root.compactStage ? 210 : 256
            height: root.compactStage ? 21 : 26
            source: Qt.resolvedUrl("assets/gothic/divider_filigree.png")
            fillMode: Image.PreserveAspectFit
            smooth: true
            mipmap: true
            opacity: 0.78
        }

        // Дата
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            topPadding: 2
            text: g.dateText()
            color: root.cAsh
            font.family: root.bodyFont
            font.pixelSize: root.compactStage ? 16 : (root.pixelMode ? 24 : 18)
            font.letterSpacing: root.pixelMode ? 0 : 1.5
            style: Text.Outline
            styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.85)
            renderType: root.textRender
        }

        Item { width: 1; height: root.compactStage ? 8 : 14 }

        // ---- Концентрический медальон (все 4 кольца 512x512 совпадают по центру и r_in) ----
        Item {
            id: medallionWrap
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.round(root.medallionLayerSize * 1.12)
            height: Math.round(root.medallionLayerSize * 1.06)

            // Мягкая ambient-подсветка за медальоном
            Canvas {
                anchors.centerIn: parent
                width: Math.round(root.medallionLayerSize * 1.32)
                height: width
                opacity: root.authState === "checking" ? 0.56 : root.authState === "success" ? 0.72 : root.authState === "error" ? 0.56 : 0.16
                Behavior on opacity { NumberAnimation { duration: 280 } }
                onWidthChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const r = width / 2;
                    const grad = ctx.createRadialGradient(r, r, r * 0.18, r, r, r);
                    grad.addColorStop(0.0, "rgba(216, 181, 128, 0.36)");
                    grad.addColorStop(0.45, "rgba(154, 52, 26, 0.18)");
                    grad.addColorStop(1.0, "rgba(9, 6, 7, 0.0)");
                    ctx.fillStyle = grad;
                    ctx.fillRect(0, 0, width, height);
                }
            }

            // Круглый портрет строго внутри отверстия кольца (слегка заходит под внутреннюю фаску)
            Rectangle {
                anchors.centerIn: parent
                width: root.avatarSize
                height: width
                radius: width / 2
                color: "#110b0c"

                Image {
                    id: avatarSprite
                    anchors.fill: parent
                    source: Qt.resolvedUrl("assets/gothic/avatar_default.png")
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                    visible: status === Image.Ready
                }
                Text {
                    visible: avatarSprite.status !== Image.Ready
                    anchors.centerIn: parent
                    text: (g.userShown || g.login || "?").charAt(0).toUpperCase()
                    color: root.cGold
                    font.family: root.titleFont
                    font.pixelSize: Math.round(root.avatarSize * 0.42)
                    renderType: root.textRender
                }
            }

            // Слой 1: базовое бронзовое кольцо с алой розой
            Image {
                anchors.centerIn: parent
                width: root.medallionLayerSize
                height: root.medallionLayerSize
                source: Qt.resolvedUrl("assets/gothic/medallion_ring.png")
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
            }

            // Слой 2a: вращающаяся тонкая орбитальная дуга при Checking (шипы остаются ровно на кольце!)
            Canvas {
                id: orbitTicks
                anchors.centerIn: parent
                width: Math.round(root.medallionLayerSize * 0.98)
                height: width
                opacity: root.authState === "checking" ? 0.68 : 0.0
                Behavior on opacity { NumberAnimation { duration: 240 } }
                onWidthChanged: requestPaint()
                Component.onCompleted: requestPaint()
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const c = width / 2;
                    const r = width * 0.44;
                    ctx.lineWidth = 1.5;
                    ctx.strokeStyle = "rgba(245, 210, 142, 0.72)";
                    ctx.setLineDash([12, 18, 4, 18]);
                    ctx.beginPath();
                    ctx.arc(c, c, r, 0, Math.PI * 2);
                    ctx.stroke();
                    ctx.setLineDash([]);
                    ctx.fillStyle = "rgba(255, 240, 200, 0.9)";
                    for (let i = 0; i < 4; i++) {
                        const ang = i * Math.PI / 2;
                        ctx.beginPath();
                        ctx.arc(c + Math.cos(ang) * r, c + Math.sin(ang) * r, 2.2, 0, Math.PI * 2);
                        ctx.fill();
                    }
                }
                RotationAnimation on rotation {
                    from: 0
                    to: 360
                    duration: 16000
                    loops: Animation.Infinite
                    running: root.authState === "checking"
                }
            }

            // Слой 2b: огненно-золотая аура точно по шипам кольца (пульс без смещения шипов)
            Image {
                anchors.centerIn: parent
                width: root.medallionLayerSize
                height: root.medallionLayerSize
                source: Qt.resolvedUrl("assets/gothic/aura_checking.png")
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                opacity: root.authState === "checking" ? root.checkBreath : 0.0
                Behavior on opacity { NumberAnimation { duration: 220 } }
                scale: root.authState === "checking" ? (0.992 + root.checkBreath * 0.020) : 1.0
            }

            // Слой 3: кроваво-алые трещины (Ошибка)
            Image {
                anchors.centerIn: parent
                width: root.medallionLayerSize
                height: root.medallionLayerSize
                source: Qt.resolvedUrl("assets/gothic/aura_error.png")
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                opacity: root.errorFlash
                scale: 1.0 + (1.0 - root.errorFlash) * 0.035
            }

            // Слой 4: тёплый ореол шампань (Успех)
            Image {
                anchors.centerIn: parent
                width: root.medallionLayerSize
                height: root.medallionLayerSize
                source: Qt.resolvedUrl("assets/gothic/aura_success.png")
                fillMode: Image.PreserveAspectFit
                smooth: true
                mipmap: true
                opacity: root.successBurst
                scale: 0.97 + root.successBurst * 0.05
            }

            // Микроискры / золотой пепел при Checking и Success
            Repeater {
                model: 14
                Rectangle {
                    required property int index
                    readonly property bool activeSparks: root.authState === "checking" || root.authState === "success"
                    readonly property real angle: (index * 2.39996) + g.secs * (root.authState === "success" ? 0.28 : 0.48)
                    readonly property real sparkRadius: root.medallionLayerSize * (0.40 + ((index * 19) % 10) * 0.011)
                    readonly property real rise: root.authState === "success" ? ((g.secs * 48 + index * 17) % 68) : ((g.secs * 18 + index * 13) % 24)
                    visible: activeSparks
                    width: (index % 3 === 0) ? 3 : 2
                    height: width
                    radius: width / 2
                    color: root.authState === "success" ? "#fff0c8" : (index % 2 === 0 ? root.cMoltenGold : root.cEmber)
                    opacity: activeSparks ? (0.35 + 0.55 * Math.abs(Math.sin(g.secs * 3.1 + index))) * (1.0 - rise / 82.0) : 0.0
                    x: medallionWrap.width / 2 + Math.cos(angle) * sparkRadius - width / 2
                    y: medallionWrap.height / 2 + Math.sin(angle) * (sparkRadius * 0.92) - rise - height / 2
                }
            }
        }

        Item { width: 1; height: 2 }

        // ---- Блок ввода (мягкий рывок ±5 px при ошибке) ----
        Column {
            id: inputBlock
            anchors.horizontalCenter: parent.horizontalCenter
            property real shakeX: 0
            transform: Translate { x: inputBlock.shakeX }
            spacing: 0

            // Имя пользователя + стрелки переключения
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 12

                Text {
                    visible: g.userCount > 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: "‹"
                    color: prevUMouse.containsMouse ? root.cGold : Qt.alpha(root.cAsh, 0.7)
                    font.family: root.bodyFont
                    font.pixelSize: 22
                    MouseArea {
                        id: prevUMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { g.nextUser(-1); pw.forceActiveFocus(); }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: g.userShown || g.login || "user"
                    color: root.cIvory
                    font.family: root.titleFont
                    font.pixelSize: root.pixelMode ? 24 : 22
                    font.letterSpacing: root.pixelMode ? 0 : 1.5
                    style: Text.Outline
                    styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.85)
                    renderType: root.textRender
                }

                Text {
                    visible: g.userCount > 1
                    anchors.verticalCenter: parent.verticalCenter
                    text: "›"
                    color: nextUMouse.containsMouse ? root.cGold : Qt.alpha(root.cAsh, 0.7)
                    font.family: root.bodyFont
                    font.pixelSize: 22
                    MouseArea {
                        id: nextUMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: { g.nextUser(1); pw.forceActiveFocus(); }
                    }
                }
            }

            Item { width: 1; height: 14 }

            // Обсидиановая полоса пароля
            Rectangle {
                id: pwBox
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(324, root.width - 56)
                height: 42
                radius: 2
                color: Qt.alpha(root.cObsidian, 0.78)
                border.width: 1
                border.color: root.authState === "error"
                    ? root.cError
                    : root.authState === "success"
                        ? root.cSuccess
                        : root.authState === "checking"
                            ? Qt.alpha(root.cMoltenGold, 0.75)
                            : pw.activeFocus
                                ? Qt.alpha(root.cGold, 0.65)
                                : Qt.alpha(root.cBronzeDark, 0.95)
                Behavior on border.color { ColorAnimation { duration: 180 } }

                Rectangle {
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.margins: 1
                    height: 1
                    color: Qt.alpha(root.cGold, pw.activeFocus ? 0.14 : 0.05)
                }

                Image {
                    id: lockImg
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18
                    height: 18
                    source: Qt.resolvedUrl("assets/gothic/icon_keyhole.png")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    opacity: root.authState === "error" ? 1.0 : pw.activeFocus ? 0.95 : 0.68
                }

                TextInput {
                    id: pw
                    objectName: "password"
                    anchors.left: lockImg.right
                    anchors.leftMargin: 10
                    anchors.right: eyeBtn.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    color: root.cIvory
                    font.family: root.showPw ? root.monoFont : root.bodyFont
                    font.pixelSize: root.showPw ? 14 : (root.pixelMode ? 14 : 16)
                    echoMode: root.showPw ? TextInput.Normal : TextInput.Password
                    passwordCharacter: root.pixelMode ? "•" : "◆"
                    selectionColor: root.cCrimsonBtn
                    selectedTextColor: root.cIvory
                    readOnly: g.busy
                    focus: true
                    activeFocusOnTab: true
                    clip: true
                    renderType: root.textRender
                    onAccepted: {
                        root.sessionOpen = false;
                        g.submit(text);
                    }
                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) {
                            text = "";
                            root.sessionOpen = false;
                            root.disarmPower();
                            e.accepted = true;
                        } else if (e.key === Qt.Key_Up) {
                            g.nextUser(-1);
                            e.accepted = true;
                        } else if (e.key === Qt.Key_Down) {
                            g.nextUser(1);
                            e.accepted = true;
                        }
                    }
                }

                Text {
                    anchors.left: pw.left
                    anchors.verticalCenter: parent.verticalCenter
                    visible: pw.text.length === 0
                    text: g.t("Введите пароль…", "Enter password…")
                    color: Qt.alpha(root.cAsh, 0.45)
                    font.family: root.bodyFont
                    font.pixelSize: root.pixelMode ? 13 : 15
                    renderType: root.textRender
                }

                Item {
                    id: eyeBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 28
                    height: 28

                    Image {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: root.showPw
                            ? Qt.resolvedUrl("assets/gothic/icon_eye_open.png")
                            : Qt.resolvedUrl("assets/gothic/icon_eye_closed.png")
                        fillMode: Image.PreserveAspectFit
                        smooth: true
                        mipmap: true
                        opacity: eyeMouse.containsMouse ? 1.0 : 0.72
                    }

                    MouseArea {
                        id: eyeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.showPw = !root.showPw;
                            pw.forceActiveFocus();
                        }
                    }
                }
            }

            Item { width: 1; height: 14 }

            // Компактная плашка «Войти»
            Rectangle {
                id: loginBtn
                anchors.horizontalCenter: parent.horizontalCenter
                width: 152
                height: 36
                radius: 2
                opacity: g.busy ? 0.78 : 1.0
                color: goMouse.pressed
                    ? root.cCrimsonPress
                    : goMouse.containsMouse
                        ? root.cCrimsonHover
                        : root.cCrimsonBtn
                border.width: 1
                border.color: goMouse.containsMouse ? root.cGold : Qt.alpha(root.cBronze, 0.85)
                Behavior on color { ColorAnimation { duration: 140 } }
                Behavior on border.color { ColorAnimation { duration: 140 } }

                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 2
                    radius: 1
                    color: "transparent"
                    border.width: 1
                    border.color: Qt.alpha(root.cGold, goMouse.containsMouse ? 0.25 : 0.12)
                }

                Text {
                    anchors.centerIn: parent
                    text: g.busy ? g.t("Проверка…", "Checking…") : g.t("Войти", "Sign in")
                    color: goMouse.containsMouse ? "#fff2cf" : root.cIvory
                    font.family: root.titleFont
                    font.pixelSize: root.pixelMode ? 22 : 16
                    font.letterSpacing: root.pixelMode ? 0 : 1.8
                    renderType: root.textRender
                }

                MouseArea {
                    id: goMouse
                    anchors.fill: parent
                    enabled: !g.busy
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.sessionOpen = false;
                        g.submit(pw.text);
                    }
                }
            }

            Item { width: 1; height: 14 }

            // ---- Луч затмения (2 px) вместо 16-блочной шкалы ----
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 360
                height: 20

                Image {
                    anchors.centerIn: parent
                    width: 240
                    height: 20
                    source: Qt.resolvedUrl("assets/gothic/divider_filigree.png")
                    fillMode: Image.PreserveAspectFit
                    smooth: true
                    mipmap: true
                    opacity: root.authState === "idle" ? 0.68 : 0.16
                    Behavior on opacity { NumberAnimation { duration: 220 } }
                }

                Rectangle {
                    visible: root.authState === "checking" || root.beamProgress > 0.01
                    anchors.centerIn: parent
                    height: 2
                    width: Math.round(340 * root.beamProgress)
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.22; color: root.cCrimsonHover }
                        GradientStop { position: 0.5; color: root.cMoltenGold }
                        GradientStop { position: 0.78; color: root.cCrimsonHover }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.68
                        height: 6
                        opacity: 0.34
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0.0; color: "transparent" }
                            GradientStop { position: 0.5; color: root.cEmber }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                }

                Rectangle {
                    visible: root.errorFlash > 0.01
                    anchors.centerIn: parent
                    height: 2
                    width: 324
                    opacity: root.errorFlash
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.25; color: root.cError }
                        GradientStop { position: 0.5; color: "#ff9b96" }
                        GradientStop { position: 0.75; color: root.cError }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }

                Rectangle {
                    visible: root.successBurst > 0.01
                    anchors.centerIn: parent
                    height: 2
                    width: Math.round(360 * root.successBurst)
                    opacity: root.successBurst
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.0; color: "transparent" }
                        GradientStop { position: 0.5; color: "#fff2cf" }
                        GradientStop { position: 1.0; color: "transparent" }
                    }
                }
            }

            // Фиксированная строка статуса (22 px)
            Item {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 340
                height: 22

                Text {
                    anchors.centerIn: parent
                    text: {
                        if (root.authState === "checking")
                            return g.t("Проверка…", "Verifying…");
                        if (root.authState === "success")
                            return g.t("Добро пожаловать", "Welcome");
                        if (root.authState === "error")
                            return g.t("Неверный пароль", "Wrong password");
                        return "";
                    }
                    color: root.authState === "error"
                        ? "#ff7a75"
                        : root.authState === "success"
                            ? "#fff0c8"
                            : root.cGold
                    font.family: root.bodyFont
                    font.pixelSize: 14
                    font.letterSpacing: root.pixelMode ? 0 : 1.0
                    style: Text.Outline
                    styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.85)
                    renderType: root.textRender
                }
            }
        }
    }

    // ---- 4. Нижний левый угол: динамическая сессия (Umbriel) ----
    Item {
        id: sessionTrigger
        visible: root.primary
        z: 40
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.compactStage ? 20 : 32
        anchors.bottomMargin: root.compactStage ? 16 : 24
        height: 28
        width: sessionTxt.implicitWidth + 16

        Text {
            id: sessionTxt
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            text: (g.sessionShown || "default") + (g.sessionCount > 1 ? "  ▾" : "")
            color: (sessMouse.containsMouse || root.sessionOpen) ? root.cGold : Qt.alpha(root.cAsh, 0.85)
            font.family: root.bodyFont
            font.pixelSize: root.pixelMode ? 13 : 14
            font.letterSpacing: root.pixelMode ? 0 : 0.8
            style: Text.Outline
            styleColor: Qt.rgba(0.02, 0.01, 0.015, 0.88)
            renderType: root.textRender
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        MouseArea {
            id: sessMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: g.sessionCount > 1
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: {
                root.sessionOpen = !root.sessionOpen;
                root.disarmPower();
                pw.forceActiveFocus();
            }
        }
    }

    Rectangle {
        id: sessionPopup
        visible: root.primary && root.sessionOpen && g.sessionCount > 1
        z: 50
        anchors.left: sessionTrigger.left
        anchors.bottom: sessionTrigger.top
        anchors.bottomMargin: 8
        width: 224
        height: sessionCol.implicitHeight + 12
        radius: 2
        color: Qt.alpha(root.cObsidian, 0.92)
        border.width: 1
        border.color: Qt.alpha(root.cBronze, 0.8)

        Column {
            id: sessionCol
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 6
            spacing: 2

            Repeater {
                model: typeof sessionModel !== "undefined" ? sessionModel : null
                delegate: Rectangle {
                    id: sessRow
                    required property int index
                    required property string name
                    width: sessionCol.width
                    height: 28
                    radius: 2
                    color: rowMouse.containsMouse
                        ? Qt.alpha(root.cCrimsonBtn, 0.65)
                        : g.sessionIndex === index
                            ? Qt.alpha(root.cGold, 0.14)
                            : "transparent"

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        elide: Text.ElideRight
                        text: sessRow.name
                        color: (rowMouse.containsMouse || g.sessionIndex === sessRow.index) ? root.cGold : root.cIvory
                        font.family: root.bodyFont
                        font.pixelSize: 13
                        renderType: root.textRender
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            g.sessionIndex = sessRow.index;
                            root.sessionOpen = false;
                            pw.forceActiveFocus();
                        }
                    }
                }
            }
        }
    }

    // ---- 5. Нижний правый угол: Caps Lock + раскладка ----
    Row {
        visible: root.primary
        z: 40
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.rightMargin: root.compactStage ? 20 : 32
        anchors.bottomMargin: root.compactStage ? 16 : 24
        spacing: 14

        Text {
            visible: g.caps
            anchors.verticalCenter: parent.verticalCenter
            text: "CAPS LOCK"
            color: root.cMoltenGold
            font.family: root.bodyFont
            font.pixelSize: 12
            font.letterSpacing: 1.4
            style: Text.Outline
            styleColor: Qt.rgba(0.02, 0.01, 0.015, 0.88)
            renderType: root.textRender
        }

        Item {
            visible: g.layoutShort !== ""
            width: layoutTxt.implicitWidth + 10
            height: 28

            Text {
                id: layoutTxt
                anchors.centerIn: parent
                text: g.layoutShort
                color: layoutMouse.containsMouse ? root.cGold : Qt.alpha(root.cAsh, 0.85)
                font.family: root.bodyFont
                font.pixelSize: root.pixelMode ? 13 : 14
                font.letterSpacing: 1.5
                style: Text.Outline
                styleColor: Qt.rgba(0.02, 0.01, 0.015, 0.88)
                renderType: root.textRender
                Behavior on color { ColorAnimation { duration: 140 } }
            }

            MouseArea {
                id: layoutMouse
                anchors.fill: parent
                hoverEnabled: true
                enabled: typeof keyboard !== "undefined" && !!keyboard && !!keyboard.layouts && keyboard.layouts.length > 1
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: {
                    keyboard.currentLayout = (keyboard.currentLayout + 1) % keyboard.layouts.length;
                    pw.forceActiveFocus();
                }
            }
        }
    }

    // ---- Вторичный монитор ----
    Column {
        visible: !root.primary
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round((root.height - height) / 2)
        spacing: 6

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: g.clockText(false)
            color: root.cIvory
            font.family: root.titleFont
            font.pixelSize: 108
            style: Text.Outline
            styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.72)
            renderType: root.textRender
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: g.dateText()
            color: root.cAsh
            font.family: root.bodyFont
            font.pixelSize: 22
            style: Text.Outline
            styleColor: Qt.rgba(0.03, 0.015, 0.02, 0.85)
            renderType: root.textRender
        }
    }

    // ---- Таймеры и анимации 4 состояний ----
    property real checkBreath: 0.90

    Timer { id: failTimer; interval: 2200 }
    Timer { id: armTimer; interval: 3200; onTriggered: root.disarmPower() }
    Timer {
        interval: 220
        running: true
        onTriggered: { if (root.primary) pw.forceActiveFocus(); }
    }

    SequentialAnimation on checkBreath {
        running: root.authState === "checking"
        loops: Animation.Infinite
        NumberAnimation { from: 0.78; to: 1.0; duration: 850; easing.type: Easing.InOutSine }
        NumberAnimation { from: 1.0; to: 0.78; duration: 850; easing.type: Easing.InOutSine }
    }

    SequentialAnimation on beamProgress {
        running: root.authState === "checking"
        loops: Animation.Infinite
        NumberAnimation { from: 0.0; to: 1.0; duration: 750; easing.type: Easing.OutCubic }
        NumberAnimation { from: 1.0; to: 0.55; duration: 550; easing.type: Easing.InOutSine }
    }
    onAuthStateChanged: {
        if (authState !== "checking")
            root.beamProgress = 0.0;
    }

    SequentialAnimation {
        id: errorShake
        loops: 3
        NumberAnimation { target: inputBlock; property: "shakeX"; to: 5; duration: 40; easing.type: Easing.OutQuad }
        NumberAnimation { target: inputBlock; property: "shakeX"; to: -5; duration: 40; easing.type: Easing.OutQuad }
        NumberAnimation { target: inputBlock; property: "shakeX"; to: 0; duration: 40; easing.type: Easing.OutQuad }
    }

    SequentialAnimation {
        id: errorPulse
        NumberAnimation { target: root; property: "errorFlash"; to: 1.0; duration: 110; easing.type: Easing.OutCubic }
        PauseAnimation { duration: 650 }
        NumberAnimation { target: root; property: "errorFlash"; to: 0.0; duration: 1400; easing.type: Easing.OutQuad }
    }

    NumberAnimation {
        id: successBloom
        target: root
        property: "successBurst"
        from: 0.0
        to: 1.0
        duration: 380
        easing.type: Easing.OutCubic
    }

    Connections {
        target: g
        function onFailed() {
            failTimer.restart();
            errorShake.restart();
            errorPulse.restart();
            pw.text = "";
            pw.forceActiveFocus();
        }
        function onSucceeded() {
            successBloom.restart();
            exitFade.restart();
        }
    }

    Rectangle {
        anchors.fill: parent
        z: 100
        color: root.cVoid
        opacity: 0.0
        SequentialAnimation on opacity {
            id: exitFade
            running: false
            PauseAnimation { duration: 260 }
            NumberAnimation { to: 1.0; duration: 650; easing.type: Easing.InCubic }
        }
    }
}
