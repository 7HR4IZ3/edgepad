// The settings window's contents. It only edits `cfg`, which has the layout of config.toml, and asks
// shell.qml to do the rest through its signals. So the tests can run it without edgepad.
import QtQuick
import QtQuick.Layouts
import QtQuick.Controls.Basic

Rectangle {
    id: root

    signal saveRequested(string toml)
    signal tryRequested(string command)
    signal learnRequested(string name)
    signal cancelLearnRequested()
    signal powerRequested(bool on)

    // What `edgepad describe` printed.
    property var info: ({ actions: [], sliders: [], icons: [], shapes: [] })
    // The installed apps: { label, icon, image, run }.
    property var apps: []
    property var cfg: null
    // Whether edgepad is running.
    property bool on: true
    property string savedToml: ""
    // Which part is being edited: "left", "right", "bottom", "button", "shape" or "general".
    property string part: "button"
    property int index: 0
    property string learning: ""
    property string message: ""
    property bool failed: false

    readonly property bool changed: cfg !== null && toToml(cfg) !== savedToml
    readonly property var item: !cfg ? null : part === "button" ? cfg.button[index] ?? null
        : part === "shape" ? cfg.shape[index] ?? null : part === "general" ? cfg : cfg[part]
    readonly property int maxButtons: 8

    // The overlay's look: one dark surface, white in a few strengths, and one accent.
    readonly property color accent: !cfg || cfg.accent === "auto" ? info.theme_accent ?? "#adc6ff" : cfg.accent
    readonly property color ink: accent.r * 0.299 + accent.g * 0.587 + accent.b * 0.114 > 0.55 ? "#0b0c10" : "#ffffff"
    readonly property color surface: "#15171d"
    readonly property color dim: "#9a9ca6"
    function white(strength) { return Qt.rgba(1, 1, 1, strength) }

    signal revert()

    color: "#0b0c10"

    function load(description) {
        info = description
        on = description.on
        const c = description.config
        c.button = c.button || []
        c.shape = c.shape || []
        cfg = c
        savedToml = toToml(c)
        if (!item) select("general", 0)
    }

    /// Takes over newly learned shapes without losing unsaved changes.
    function loadShapes(description) {
        const next = Object.assign({}, info)
        next.shapes = description.shapes
        info = next
    }

    function select(newPart, newIndex) {
        part = newPart
        index = newIndex
        scroll.contentItem.contentY = 0
    }

    /// Call after changing something inside `cfg`, which QML can't see by itself.
    function touch() { message = ""; failed = false; cfgChanged() }

    /// Changes what is being edited. It becomes a new object, as `item` doesn't notice otherwise.
    function change(values) {
        const next = Object.assign({}, item, values)
        if (part === "general") cfg = next
        else if (part === "button" || part === "shape") cfg[part][index] = next
        else cfg[part] = next
        touch()
    }

    function set(key, value) { change({ [key]: value }) }

    function report(text, bad) { message = text; failed = bad }

    function saved(toml) { savedToml = toml; report(on ? "Saved. Edgepad is using these settings." : "Saved, for when Edgepad is on.", false) }

    function toToml(c) {
        // A JSON string is also a valid TOML string.
        const q = JSON.stringify
        const lines = [`hud = ${q(c.hud)}`, `accent = ${q(c.accent)}`, `on_use = ${q(c.on_use)}`]
        for (const key of ["margin", "show_after_ms", "edge_mm", "travel_mm"]) lines.push(`${key} = ${c[key]}`)
        const table = (header, t) => {
            lines.push(header)
            for (const key in t) lines.push(`${key} = ${q(t[key])}`)
        }
        for (const key of ["left", "right", "bottom"]) table(`[${key}]`, c[key])
        for (const b of c.button) table("[[button]]", b)
        for (const s of c.shape) table("[[shape]]", s)
        return lines.join("\n") + "\n"
    }

    function sliderInfo(name) { return info.sliders.find(s => s.name === name) }

    function setSlider(name) {
        const s = sliderInfo(name)
        const next = { slider: name }
        if (s.steps) next.step_mm = s.step_mm
        if (name === "custom") Object.assign(next, { down: "", up: "", down_label: "Back", up_label: "Forward" })
        cfg[part] = next
        touch()
    }

    function useAction(a) {
        const values = { label: a.label, run: a.run }
        if (part === "button") values.icon = a.icon
        change(values)
    }

    function addButton() {
        const a = info.actions.find(a => !cfg.button.some(b => b.run === a.run)) ?? info.actions[0]
        cfg.button.push({ label: a.label, icon: a.icon, run: a.run })
        select("button", cfg.button.length - 1)
        touch()
    }

    function freeShape() { return info.shapes.find(s => !cfg.shape.some(g => g.shape === s.name)) }

    function addShape(name) {
        const a = info.actions[0]
        cfg.shape.push({ shape: name, label: a.label, run: a.run })
        select("shape", cfg.shape.length - 1)
        touch()
    }

    function remove() {
        const list = cfg[part]
        list.splice(index, 1)
        if (list.length === 0) select("general", 0)
        else index = Math.min(index, list.length - 1)
        touch()
    }

    function move(from, to) {
        const list = cfg.button
        if (from === to || to < 0 || to >= list.length) return
        list.splice(to, 0, list.splice(from, 1)[0])
        select("button", to)
        touch()
    }

    /// The icon that stands for a slider.
    function sliderIcon(name) {
        return ({ volume: "volume", brightness: "sun", seek: "forward", tracks: "next", workspaces: "desktop", custom: "terminal", off: "close" })[name] ?? "star"
    }

    function iconSvg(name, paint) {
        const color = hex(paint)
        const body = (info.icons.find(i => i.name === name)?.svg ?? "").replace(/#fff/g, color)
        return svg(`fill="none" stroke="${color}" stroke-width="2"`, "0 0 24 24", body)
    }

    function shapeSvg(name, paint) {
        const color = hex(paint)
        const points = info.shapes.find(s => s.name === name)?.points ?? []
        if (!points.length) return ""
        const xs = points.map(p => p[0]), ys = points.map(p => p[1])
        const cx = (Math.min(...xs) + Math.max(...xs)) / 2, cy = (Math.min(...ys) + Math.max(...ys)) / 2
        const line = points.map(p => p.map(n => n.toFixed(3)).join(",")).join(" ")
        return svg(`fill="none" stroke="${color}" stroke-width="0.08"`, `${cx - 0.65} ${cy - 0.65} 1.3 1.3`,
            `<polyline points="${line}"/>`)
    }

    /// SVG doesn't know QML's #aarrggbb.
    function hex(color) { return "#" + Qt.color(color).toString().slice(-6) }

    function svg(paint, box, body) {
        return "data:image/svg+xml;utf8," + encodeURIComponent(
            `<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="${box}" ${paint} stroke-linecap="round" stroke-linejoin="round">${body}</svg>`)
    }

    // ---- Building blocks ----

    component Words: Text {
        color: "#ffffff"
        font { family: "Adwaita Sans"; pixelSize: 15 }
        textFormat: Text.PlainText
        elide: Text.ElideRight
    }

    component Title: Words { font { pixelSize: 24; weight: Font.DemiBold } }
    component Caption: Words { color: root.dim; font.pixelSize: 13 }

    component Picture: Image {
        sourceSize: Qt.size(width * 2, height * 2)
        fillMode: Image.PreserveAspectFit
    }

    // Anything that can be clicked, or pressed with Space or Enter.
    component Pushable: Rectangle {
        id: push
        property string name
        property bool chosen: false
        property color base: "transparent"
        property alias hovered: area.containsMouse
        property alias area: area
        readonly property color ink: chosen ? root.ink : "#ffffff"
        signal clicked()
        radius: 14
        color: chosen ? root.accent : hovered ? Qt.tint(base, root.white(0.08)) : base
        border { width: activeFocus ? 2 : 0; color: chosen ? "#ffffff" : root.accent }
        opacity: enabled ? 1 : 0.3
        scale: area.pressed && !area.drag.active ? 0.97 : 1
        activeFocusOnTab: true
        Accessible.role: Accessible.Button
        Accessible.name: name
        Accessible.onPressAction: clicked()
        Keys.onSpacePressed: clicked()
        Keys.onReturnPressed: clicked()
        Behavior on color { ColorAnimation { duration: 120 } }
        Behavior on opacity { NumberAnimation { duration: 120 } }
        Behavior on scale { NumberAnimation { duration: 90 } }
        MouseArea {
            id: area
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: push.clicked()
        }
    }

    component TextButton: Pushable {
        id: textButton
        property color tone: ink
        implicitWidth: caption.implicitWidth + 36
        implicitHeight: 40
        radius: 20
        Words { id: caption; anchors.centerIn: parent; text: textButton.name; color: textButton.tone; font.weight: Font.Medium }
    }

    component Switch: Pushable {
        id: toggle
        property bool on
        implicitWidth: 104; implicitHeight: 40
        radius: 20
        base: root.white(0.06)
        Accessible.role: Accessible.CheckBox
        Accessible.checkable: true
        Accessible.checked: on
        Words { x: 16; anchors.verticalCenter: parent.verticalCenter; text: toggle.on ? "On" : "Off"; color: toggle.on ? "#ffffff" : root.dim; font.weight: Font.Medium }
        Rectangle {
            anchors { right: parent.right; rightMargin: 9; verticalCenter: parent.verticalCenter }
            width: 42; height: 24; radius: 12
            color: toggle.on ? root.accent : root.white(0.16)
            Behavior on color { ColorAnimation { duration: 140 } }
            Rectangle {
                x: toggle.on ? 21 : 3; y: 3
                width: 18; height: 18; radius: 9
                color: toggle.on ? root.ink : "#ffffff"
                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
            }
        }
    }

    // One line in a list of choices.
    component Option: Pushable {
        id: option
        property string icon
        Layout.fillWidth: true
        implicitHeight: icon ? 48 : 42
        Picture { visible: option.icon; x: 16; anchors.verticalCenter: parent.verticalCenter; width: 20; height: 20; source: option.icon ? root.iconSvg(option.icon, option.ink) : "" }
        Words { x: option.icon ? 52 : 16; anchors.verticalCenter: parent.verticalCenter; text: option.name; color: option.ink; font.weight: Font.Medium }
    }

    // An icon over a name.
    component Tile: Pushable {
        id: tile
        property string icon
        property string shape
        // A picture to show instead of an icon.
        property string image
        property string label: name
        height: 78
        base: root.white(0.05)
        Picture {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 15
            width: 24; height: 24
            asynchronous: tile.image !== ""
            source: tile.image ? tile.image : tile.shape ? root.shapeSvg(tile.shape, tile.ink) : root.iconSvg(tile.icon, tile.ink)
        }
        Words {
            anchors.horizontalCenter: parent.horizontalCenter
            width: parent.width - 8
            y: 50
            horizontalAlignment: Text.AlignHCenter
            text: tile.label
            color: tile.chosen ? root.ink : "#d5d6dc"
            font.pixelSize: 12
        }
    }

    // One choice out of a few, side by side. `options` are pairs of a value and a name.
    component Segments: Rectangle {
        id: segments
        property var options: []
        property string value
        property string prefix
        signal picked(string value)
        Layout.fillWidth: true
        implicitHeight: 42
        radius: 21
        color: root.white(0.05)
        RowLayout {
            anchors { fill: parent; margins: 4 }
            spacing: 0
            Repeater {
                model: segments.options
                Pushable {
                    required property var modelData
                    objectName: `${segments.prefix} ${modelData[0]}`
                    name: modelData[1]
                    // Longer names get more room.
                    implicitWidth: caption.implicitWidth
                    implicitHeight: 34
                    Layout.fillWidth: true
                    radius: 17
                    chosen: segments.value === modelData[0]
                    onClicked: segments.picked(modelData[0])
                    Words { id: caption; anchors.centerIn: parent; text: parent.name; color: parent.ink; font { pixelSize: 13; weight: Font.Medium } }
                }
            }
        }
    }

    component Field: TextField {
        id: field
        property string value
        property string name
        signal edited(string text)
        // Not a binding on `text`, which the first typed letter would break.
        onValueChanged: if (text !== value) text = value
        Component.onCompleted: text = value
        onTextEdited: edited(text)
        Layout.fillWidth: true
        implicitHeight: 44
        leftPadding: 16
        rightPadding: 16
        color: "#ffffff"
        font { family: "Adwaita Sans"; pixelSize: 15 }
        placeholderTextColor: "#6c6e78"
        selectByMouse: true
        selectionColor: Qt.alpha(root.accent, 0.45)
        Accessible.name: name
        background: Rectangle {
            radius: 14
            color: root.white(field.activeFocus ? 0.09 : 0.05)
            border { width: field.activeFocus ? 2 : 0; color: root.accent }
        }
    }

    component NumberRow: ColumnLayout {
        id: line
        property string name
        property string unit
        property string key
        property alias from: bar.from
        property alias to: bar.to
        property alias stepSize: bar.stepSize
        spacing: 0
        Layout.fillWidth: true
        Layout.topMargin: 8
        RowLayout {
            Words { text: line.name; Layout.fillWidth: true }
            Words { objectName: "value " + line.key; text: `${root.item?.[line.key] ?? 0} ${line.unit}`; color: root.dim }
        }
        Slider {
            id: bar
            objectName: "bar " + line.key
            Layout.fillWidth: true
            implicitHeight: 36
            Accessible.name: line.name
            value: root.item?.[line.key] ?? from
            onMoved: root.set(line.key, value)
            background: Rectangle {
                y: (bar.height - height) / 2
                width: bar.width; height: 8; radius: 4
                color: root.white(0.1)
                Rectangle { width: bar.handle.x + bar.handle.width / 2; height: parent.height; radius: 4; color: root.accent }
            }
            handle: Rectangle {
                x: bar.visualPosition * (bar.width - width)
                y: (bar.height - height) / 2
                width: 22; height: 22; radius: 11
                color: "#ffffff"
                border { width: bar.activeFocus ? 3 : 0; color: root.accent }
            }
        }
    }

    // ---- The pad, which looks like the overlay ----

    component End: Picture {
        property string icon
        property color ink: "#ffffff"
        width: 22; height: 22
        source: icon ? root.iconSvg(icon, ink) : ""
    }

    // One edge. `key` is its table in the settings.
    component Edge: Pushable {
        id: edge
        property string key
        property bool flat: false
        readonly property string slider: root.cfg?.[key].slider ?? "off"
        readonly property bool isLevel: slider === "volume" || slider === "brightness"
        readonly property var info: root.sliderInfo(slider)
        readonly property real thick: Math.min(width, height)
        name: `${key} edge: ${info?.label ?? ""}`
        chosen: root.part === key
        radius: thick / 2
        color: chosen ? Qt.alpha(root.accent, 0.26) : root.white(hovered ? 0.13 : slider === "off" ? 0.03 : 0.07)
        border { width: activeFocus ? 2 : 0; color: "#ffffff" }
        onClicked: root.select(key, 0)
        Rectangle {
            visible: edge.isLevel
            anchors { left: parent.left; bottom: parent.bottom }
            width: edge.flat ? parent.width * 0.6 : parent.width
            height: edge.flat ? parent.height : parent.height * 0.6
            radius: parent.radius
            color: edge.chosen ? root.accent : root.white(0.2)
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        Repeater {
            model: edge.isLevel || edge.slider === "off" ? 0 : Math.floor((Math.max(edge.width, edge.height) - 100) / 10)
            Rectangle {
                required property int index
                readonly property real at: 50 + index * 10
                readonly property real size: index % 5 === 2 ? 15 : 8
                x: edge.flat ? at : (edge.width - width) / 2
                y: edge.flat ? (edge.height - height) / 2 : at
                width: edge.flat ? 2 : size
                height: edge.flat ? size : 2
                radius: 1
                color: edge.chosen ? root.accent : root.white(0.32)
            }
        }
        // A level has one icon, in its fill. A ruler has one at each end.
        End {
            ink: edge.chosen && edge.isLevel ? root.ink : "#ffffff"
            icon: edge.isLevel ? root.sliderIcon(edge.slider) : ({ seek: "back", tracks: "previous", workspaces: "left", custom: "left" })[edge.slider] ?? ""
            x: edge.flat ? 14 : (edge.width - width) / 2
            y: edge.flat ? (edge.height - height) / 2 : edge.height - height - 12
        }
        End {
            icon: ({ seek: "forward", tracks: "next", workspaces: "right", custom: "right" })[edge.slider] ?? ""
            x: edge.flat ? edge.width - width - 14 : (edge.width - width) / 2
            y: edge.flat ? (edge.height - height) / 2 : 12
        }
    }

    component Pad: Rectangle {
        id: pad
        readonly property int count: root.cfg?.button.length ?? 0
        readonly property bool full: count >= root.maxButtons
        // The button being dragged and the place it would drop into.
        property int dragged: -1
        property int target: -1
        radius: 36
        color: root.surface
        border.color: root.white(0.08)

        Item {
            id: strip
            x: 8; y: 8
            width: pad.width - 16; height: 72
            readonly property real each: width / Math.max(1, pad.count + (pad.full ? 0 : 1))

            Rectangle {
                visible: root.part === "button" && pad.dragged < 0 && pad.count > 0
                x: root.index * strip.each + 2
                width: strip.each - 4; height: strip.height
                radius: 28
                color: root.accent
                Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
            }
            Repeater {
                id: buttons
                model: pad.count
                Pushable {
                    id: button
                    required property int index
                    readonly property var entry: root.cfg?.button[index] ?? { label: "", icon: "", run: "" }
                    readonly property bool lifted: pad.dragged === index
                    // The others make room while one is dragged.
                    readonly property int slot: pad.dragged < 0 || lifted ? index
                        : index > pad.dragged && index <= pad.target ? index - 1
                        : index < pad.dragged && index >= pad.target ? index + 1 : index
                    objectName: "button" + index
                    name: `Button ${index + 1}: ${entry.label}`
                    chosen: root.part === "button" && root.index === index
                    x: slot * strip.each + 2
                    z: lifted ? 1 : 0
                    width: strip.each - 4; height: strip.height
                    radius: 28
                    color: lifted ? root.accent : hovered && !chosen ? root.white(0.07) : "transparent"
                    border.color: "#ffffff"
                    onClicked: root.select("button", index)
                    Keys.onPressed: event => {
                        if (!(event.modifiers & Qt.ControlModifier)) return
                        const by = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0
                        if (!by) return
                        event.accepted = true
                        root.move(index, index + by)
                        buttons.itemAt(root.index)?.forceActiveFocus()
                    }
                    Behavior on x { enabled: pad.dragged >= 0 && !button.lifted; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                    area {
                        drag { target: button; axis: Drag.XAxis; minimumX: 0; maximumX: strip.each * (pad.count - 1) + 2; threshold: 8 }
                        onPositionChanged: {
                            if (!area.drag.active) return
                            if (pad.dragged < 0) { root.select("button", index); pad.dragged = index }
                            pad.target = Math.round((button.x - 2) / strip.each)
                        }
                        onReleased: {
                            if (!button.lifted) return
                            const to = pad.target
                            pad.dragged = -1
                            root.move(index, to)
                            // Dragging replaced the binding.
                            button.x = Qt.binding(() => button.slot * strip.each + 2)
                        }
                    }
                    Picture { source: root.iconSvg(button.entry.icon, button.chosen || button.lifted ? root.ink : "#ffffff"); width: 26; height: 26; y: 13; anchors.horizontalCenter: parent.horizontalCenter }
                    Words {
                        width: parent.width - 10
                        y: 46
                        anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: button.entry.label
                        color: button.chosen || button.lifted ? root.ink : "#b9bac2"
                        font { pixelSize: 13; weight: Font.Medium }
                    }
                }
            }
            Pushable {
                objectName: "addButton"
                visible: root.cfg !== null && !pad.full
                x: pad.count * strip.each + 2
                width: strip.each - 4; height: strip.height
                radius: 28
                name: "Add a button"
                onClicked: root.addButton()
                Words { anchors.centerIn: parent; text: "+"; font { pixelSize: 26; weight: Font.Light } color: root.dim }
            }
        }

        Edge {
            id: left
            objectName: "left"
            key: "left"
            x: 16; y: 92
            width: 44; height: pad.height - y - 16
        }
        Edge {
            objectName: "right"
            key: "right"
            x: pad.width - width - 16; y: left.y
            width: left.width; height: left.height
        }
        Edge {
            id: bottom
            objectName: "bottom"
            key: "bottom"
            flat: true
            x: 74; y: pad.height - height - 16
            width: pad.width - 148; height: 44
        }

        Flow {
            id: shapes
            readonly property int count: root.cfg?.shape.length ?? 0
            readonly property bool more: root.cfg !== null && root.freeShape() !== undefined
            readonly property int columns: Math.min(4, count + (more ? 1 : 0))
            width: columns * 116 + (columns - 1) * spacing
            spacing: 8
            anchors.horizontalCenter: parent.horizontalCenter
            y: left.y + (bottom.y - left.y - height) / 2
            Repeater {
                model: shapes.count
                Pushable {
                    id: shape
                    required property int index
                    readonly property var gesture: root.cfg?.shape[index] ?? { shape: "", label: "" }
                    objectName: "shape" + index
                    width: 116; height: shapes.count > 7 ? 74 : 104
                    radius: 24
                    name: `Shape ${gesture.shape}: ${gesture.label}`
                    chosen: root.part === "shape" && root.index === index
                    onClicked: root.select("shape", index)
                    Picture { source: root.shapeSvg(shape.gesture.shape, shape.chosen ? root.ink : "#c9cad1"); width: parent.height * 0.42; height: width; y: parent.height * 0.14; anchors.horizontalCenter: parent.horizontalCenter }
                    Words {
                        width: parent.width - 12
                        y: parent.height - 32
                        anchors.horizontalCenter: parent.horizontalCenter
                        horizontalAlignment: Text.AlignHCenter
                        text: shape.gesture.label
                        color: shape.chosen ? root.ink : root.dim
                        font.pixelSize: 13
                    }
                }
            }
            Pushable {
                objectName: "addShape"
                visible: shapes.more
                width: 116; height: shapes.count > 7 ? 74 : 104
                radius: 24
                name: "Add a shape"
                onClicked: root.addShape(root.freeShape().name)
                Words { anchors.centerIn: parent; text: "+"; font { pixelSize: 26; weight: Font.Light } color: root.dim }
            }
        }
    }

    // ---- The inspector on the right ----

    // Picks what a button or shape does.
    component ActionPicker: ColumnLayout {
        id: picker
        readonly property string currentTab: root.info.actions.find(a => a.run === root.item?.run)?.group
            ?? (root.apps.some(a => a.run === root.item?.run) ? "Apps" : "Command")
        // Stays on a tab that was picked by hand until another part is selected.
        property string tab: currentTab
        spacing: 14
        Connections {
            target: root
            function onIndexChanged() { picker.tab = Qt.binding(() => picker.currentTab); search.clear() }
        }
        Segments {
            prefix: "tab"
            options: [...new Set(root.info.actions.map(a => a.group)), "Apps", "Command"].map(g => [g, g])
            value: picker.tab
            onPicked: value => picker.tab = value
        }
        Grid {
            visible: picker.tab !== "Command" && picker.tab !== "Apps"
            Layout.fillWidth: true
            columns: 3
            spacing: 8
            Repeater {
                model: root.info.actions.filter(a => a.group === picker.tab)
                Tile {
                    required property var modelData
                    objectName: "action " + modelData.label
                    width: (picker.width - 16) / 3
                    name: modelData.label
                    icon: modelData.icon
                    chosen: root.item?.run === modelData.run
                    onClicked: { picker.tab = modelData.group; root.useAction(modelData) }
                }
            }
        }
        ColumnLayout {
            id: appList
            readonly property var found: picker.tab !== "Apps" ? []
                : root.apps.filter(a => a.label.toLowerCase().includes(search.text.trim().toLowerCase()))
            visible: picker.tab === "Apps"
            spacing: 14
            Field { id: search; objectName: "findApp"; name: "Find an app"; placeholderText: "Find an app" }
            Caption { visible: appList.found.length === 0; text: "No app found" }
            Grid {
                Layout.fillWidth: true
                columns: 3
                spacing: 8
                Repeater {
                    model: appList.found
                    Tile {
                        required property var modelData
                        objectName: "app " + modelData.label
                        width: (picker.width - 16) / 3
                        name: modelData.label
                        icon: modelData.icon
                        image: modelData.image
                        chosen: root.item?.run === modelData.run
                        onClicked: { picker.tab = "Apps"; root.useAction(modelData) }
                    }
                }
            }
        }
        ColumnLayout {
            visible: picker.tab === "Command"
            spacing: 10
            Caption { text: "Runs in a shell, as you" }
            Field { objectName: "run"; name: "Command"; placeholderText: "notify-send hello"; font.family: "Adwaita Mono"; font.pixelSize: 14; value: root.item?.run ?? ""; onEdited: text => root.set("run", text) }
        }
    }

    // The picture and name of what is being edited. Clicking the picture calls for another one.
    component Hero: RowLayout {
        id: hero
        property string icon
        property string shape
        property bool open: false
        spacing: 14
        Connections {
            target: root
            function onIndexChanged() { hero.open = false }
        }
        Pushable {
            objectName: "picture"
            name: "Change the picture"
            implicitWidth: 68; implicitHeight: 68
            radius: 22
            chosen: true
            onClicked: hero.open = !hero.open
            Picture { anchors.centerIn: parent; width: 34; height: 34; source: hero.shape ? root.shapeSvg(hero.shape, root.ink) : root.iconSvg(hero.icon, root.ink) }
        }
        ColumnLayout {
            spacing: 4
            Caption { text: root.part === "shape" ? "Shape" : `Button ${root.index + 1}` }
            Field { objectName: "label"; name: "Name"; placeholderText: "Name"; font.pixelSize: 18; value: root.item?.label ?? ""; onEdited: text => root.set("label", text) }
        }
    }

    component Footer: RowLayout {
        Layout.topMargin: 6
        TextButton { objectName: "remove"; name: "Remove"; base: root.white(0.05); tone: "#ffb4ab"; onClicked: root.remove() }
        Item { Layout.fillWidth: true }
        TextButton { objectName: "try"; name: "Try it"; base: root.white(0.05); enabled: !!root.item?.run; onClicked: root.tryRequested(root.item.run) }
    }

    component ButtonEditor: ColumnLayout {
        id: buttonForm
        spacing: 18
        Hero { id: buttonHero; icon: root.item?.icon ?? "" }
        Grid {
            visible: buttonHero.open
            columns: 8
            spacing: 6
            Repeater {
                model: root.info.icons
                Pushable {
                    required property var modelData
                    objectName: "icon " + modelData.name
                    name: "Icon " + modelData.name
                    width: (buttonForm.width - 42) / 8; height: width
                    base: root.white(0.05)
                    chosen: root.item?.icon === modelData.name
                    onClicked: root.set("icon", modelData.name)
                    Picture { anchors.centerIn: parent; width: 20; height: 20; source: root.iconSvg(modelData.name, parent.ink) }
                }
            }
        }
        ActionPicker { Layout.fillWidth: true }
        Footer {}
    }

    component ShapeEditor: ColumnLayout {
        id: shapeForm
        spacing: 18
        Hero { id: shapeHero; shape: root.item?.shape ?? "" }
        ColumnLayout {
            visible: shapeHero.open
            spacing: 12
            Grid {
                columns: 5
                spacing: 6
                Repeater {
                    model: root.info.shapes
                    Tile {
                        required property var modelData
                        objectName: "pick " + modelData.name
                        name: "Shape " + modelData.name
                        label: modelData.name
                        shape: modelData.name
                        width: (shapeForm.width - 24) / 5
                        chosen: root.item?.shape === modelData.name
                        // A shape can only do one thing.
                        enabled: chosen || !root.cfg?.shape.some(g => g.shape === modelData.name)
                        onClicked: root.set("shape", modelData.name)
                    }
                }
            }
            Caption { text: "Or teach Edgepad your own. Its name is one word" }
            RowLayout {
                Field { id: newShape; objectName: "newShape"; name: "New shape"; placeholderText: "heart"; onAccepted: if (teach.enabled) teach.clicked() }
                TextButton {
                    id: teach
                    objectName: "teach"
                    name: "Teach"
                    base: root.white(0.1)
                    enabled: /^\S+$/.test(newShape.text)
                    onClicked: { root.learnRequested(newShape.text); newShape.clear() }
                }
            }
        }
        ActionPicker { Layout.fillWidth: true }
        Footer {}
    }

    component EdgeEditor: ColumnLayout {
        id: edgeForm
        readonly property bool steps: root.item?.step_mm !== undefined
        readonly property bool custom: root.item?.slider === "custom"
        readonly property var ends: root.part === "bottom" ? ["left", "right"] : ["down", "up"]
        spacing: 6
        Title { text: ({ left: "Left edge", right: "Right edge", bottom: "Bottom edge" })[root.part] ?? ""; Layout.bottomMargin: 10 }
        Repeater {
            model: root.info.sliders
            Option {
                required property var modelData
                objectName: "slider " + modelData.name
                name: modelData.label
                icon: root.sliderIcon(modelData.name)
                chosen: root.item?.slider === modelData.name
                onClicked: if (!chosen) root.setSlider(modelData.name)
            }
        }
        NumberRow { visible: edgeForm.steps; name: "Finger movement for one step"; unit: "mm"; key: "step_mm"; from: 2; to: 40; stepSize: 1 }
        Repeater {
            model: edgeForm.custom ? ["down", "up"] : []
            ColumnLayout {
                id: end
                required property string modelData
                required property int index
                Layout.topMargin: 10
                spacing: 8
                Caption { text: `Sliding ${edgeForm.ends[end.index]}: name and command` }
                Field { objectName: end.modelData + "_label"; name: "Name"; value: root.item?.[end.modelData + "_label"] ?? ""; onEdited: text => root.set(end.modelData + "_label", text) }
                Field { objectName: end.modelData; name: "Command"; placeholderText: "Command"; font.family: "Adwaita Mono"; font.pixelSize: 14; value: root.item?.[end.modelData] ?? ""; onEdited: text => root.set(end.modelData, text) }
            }
        }
    }

    component GeneralEditor: ColumnLayout {
        spacing: 12
        Title { text: "General" }
        Caption { text: "While Alt is held, show"; Layout.topMargin: 6 }
        ColumnLayout {
            spacing: 6
            Repeater {
                model: [["pad", "The whole pad"], ["minimal", "The pad for buttons and shapes only"], ["action", "Just the action"], ["off", "Nothing"]]
                Option {
                    required property var modelData
                    objectName: "hud " + modelData[0]
                    name: modelData[1]
                    chosen: root.cfg?.hud === modelData[0]
                    onClicked: root.set("hud", modelData[0])
                }
            }
        }
        Caption { text: "Colour"; Layout.topMargin: 8 }
        Row {
            spacing: 10
            Repeater {
                model: ["auto", "#ffffff", "#ffb59d", "#f2c14e", "#95d5a7", "#82d3e2", "#e4b7f3"]
                Pushable {
                    id: swatch
                    required property string modelData
                    readonly property bool auto: modelData === "auto"
                    readonly property bool current: root.cfg?.accent === modelData
                    objectName: "accent " + modelData
                    name: auto ? "Follow the wallpaper" : modelData
                    width: auto ? 86 : 38; height: 38
                    radius: 19
                    color: auto ? root.info.theme_accent ?? "#adc6ff" : modelData
                    border { width: current || activeFocus ? 3 : 0; color: root.surface }
                    onClicked: root.set("accent", modelData)
                    Words { visible: swatch.auto; anchors.centerIn: parent; text: "Auto"; color: "#0b0c10"; font { pixelSize: 13; weight: Font.DemiBold } }
                    Rectangle { visible: swatch.current; anchors { fill: parent; margins: -3 } radius: 22; color: "transparent"; border { width: 2; color: "#ffffff" } }
                }
            }
        }
        NumberRow { name: "Wait before showing"; unit: "ms"; key: "show_after_ms"; from: 0; to: 1000; stepSize: 50 }
        NumberRow { name: "Height above the screen's edge"; unit: "px"; key: "margin"; from: 0; to: 1000; stepSize: 10 }
        NumberRow { name: "Width of the edges"; unit: "mm"; key: "edge_mm"; from: 5; to: 20; stepSize: 0.5 }
        NumberRow { name: "Finger movement from 0 to 100%"; unit: "mm"; key: "travel_mm"; from: 20; to: 120; stepSize: 5 }
    }

    RowLayout {
        anchors { fill: parent; margins: 28 }
        spacing: 28

        ColumnLayout {
            Layout.preferredWidth: 720
            Layout.fillWidth: false
            Layout.fillHeight: true
            spacing: 0
            RowLayout {
                spacing: 10
                Title { text: "Edgepad"; font.pixelSize: 26; Layout.fillWidth: true }
                Switch { objectName: "power"; name: "Edgepad"; visible: root.cfg !== null; on: root.on; onClicked: root.powerRequested(!root.on) }
                TextButton { objectName: "general"; name: "General"; base: root.white(0.06); chosen: root.part === "general"; onClicked: root.select("general", 0) }
            }
            Item { Layout.fillHeight: true }
            Pad {
                Layout.preferredWidth: 720; Layout.preferredHeight: 440
                opacity: root.on ? 1 : 0.45
                Behavior on opacity { NumberAnimation { duration: 160 } }
            }
            Caption {
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 18
                text: root.on ? "Click any part to change it. Drag the buttons to reorder them." : "Edgepad is off, so Alt and the touchpad work as usual."
            }
            Item { Layout.fillHeight: true }
            // Only here when there is something to save or say.
            RowLayout {
                Layout.preferredHeight: 44
                spacing: 8
                opacity: root.changed || root.message ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 160 } }
                Words {
                    objectName: "message"
                    Layout.fillWidth: true
                    text: root.message || (root.changed ? "Unsaved changes" : "")
                    color: root.failed ? "#ffb4ab" : root.dim
                }
                TextButton { objectName: "revert"; name: "Undo"; visible: root.changed; onClicked: root.revert() }
                TextButton { objectName: "save"; name: "Save"; visible: root.changed; chosen: true; onClicked: root.saveRequested(root.toToml(root.cfg)) }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.fillHeight: true
            radius: 36
            color: root.surface
            border.color: root.white(0.08)
            ScrollView {
                id: scroll
                objectName: "scroll"
                anchors { fill: parent; margins: 24; rightMargin: 10 }
                contentWidth: availableWidth
                rightPadding: 14
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                Loader {
                    width: scroll.availableWidth
                    active: root.cfg !== null
                    sourceComponent: ({ button: buttonEditor, shape: shapeEditor, general: generalEditor })[root.part] ?? edgeEditor
                }
            }
        }
    }

    Component { id: buttonEditor; ButtonEditor {} }
    Component { id: shapeEditor; ShapeEditor {} }
    Component { id: generalEditor; GeneralEditor {} }
    Component { id: edgeEditor; EdgeEditor {} }

    Rectangle {
        anchors.fill: parent
        visible: opacity > 0
        opacity: root.learning ? 1 : 0
        color: "#f20b0c10"
        Behavior on opacity { NumberAnimation { duration: 160 } }
        MouseArea { enabled: root.learning !== ""; anchors.fill: parent; hoverEnabled: true }
        ColumnLayout {
            anchors.centerIn: parent
            spacing: 14
            Title { text: `Draw "${root.learning}" three times`; font.pixelSize: 30; Layout.alignment: Qt.AlignHCenter }
            Words { text: "Hold Alt and draw in the middle of the touchpad."; color: root.dim; font.pixelSize: 17; Layout.alignment: Qt.AlignHCenter }
            TextButton { objectName: "cancelLearn"; name: "Cancel"; base: root.white(0.1); Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 14; onClicked: root.cancelLearnRequested() }
        }
    }
}
