// Drives Settings.qml with a real mouse and keyboard, off screen. Run it with: tools/test_settings.sh
import QtQuick
import QtTest
import ".."

TestCase {
    id: test
    name: "Settings"
    width: 1240; height: 760
    visible: true
    when: windowShown

    property var description

    Settings { id: ui; anchors.fill: parent }
    SignalSpy { id: saves; target: ui; signalName: "saveRequested" }
    SignalSpy { id: tries; target: ui; signalName: "tryRequested" }
    SignalSpy { id: learns; target: ui; signalName: "learnRequested" }

    SignalSpy { id: powers; target: ui; signalName: "powerRequested" }

    function read(path) {
        const x = new XMLHttpRequest()
        x.open("GET", path, false)
        x.send()
        return x.responseText
    }

    function initTestCase() { description = read(Qt.resolvedUrl("describe.json")) }

    function init() {
        saves.clear(); tries.clear(); learns.clear(); powers.clear()
        ui.load(Object.assign(JSON.parse(description), { on: true }))
        ui.apps = ["Files", "Firefox", "Text Editor"].map(a => ({ label: a, icon: "star", image: "", run: `gtk-launch ${a.replace(" ", "")}.desktop` }))
        ui.select("button", 0)
        ui.report("", false)
        wait(0)
    }

    /// Finds an item and scrolls the editor to it.
    function find(name) {
        wait(20) // for the layout
        const item = findChild(ui, name)
        verify(item, "there is no " + name)
        const flick = findChild(ui, "scroll").contentItem
        for (let p = item.parent; p; p = p.parent) {
            if (p !== flick.contentItem) continue
            const y = item.mapToItem(flick.contentItem, 0, 0).y
            flick.contentY = Math.max(0, Math.min(y - 100, flick.contentHeight - flick.height))
        }
        wait(0)
        return item
    }

    function push(name) { mouseClick(find(name)); wait(0) }

    function type(name, text) {
        const field = find(name)
        mouseClick(field)
        field.selectAll()
        for (const c of text) keyClick(c)
        compare(field.text, text)
    }

    /// Drags a button by a number of places.
    function drag(name, places) {
        const item = findChild(ui, name)
        // Measured on `ui`, as the button itself moves.
        const at = item.mapToItem(ui, 30, 30), step = places * (item.width + 4) / 8
        mousePress(ui, at.x, at.y)
        for (let i = 1; i <= 8; i++) mouseMove(ui, at.x + i * step, at.y, 20)
        if (name === "button0") shot("drag")
        mouseRelease(ui, at.x + 8 * step, at.y)
        wait(250)
    }

    function shot(name) { waitForRendering(ui); grabImage(ui).save(Qt.resolvedUrl("shot-" + name + ".png").toString().replace("file://", "")) }

    function test_nothing_changed_at_first() {
        compare(ui.changed, false)
        verify(!findChild(ui, "save").visible)
        mouseMove(ui, 400, 100)
        wait(300)
        shot("button")
    }

    function test_pick_an_action() {
        push("button2")
        push("tab Media")
        push("action Next")
        compare(JSON.stringify(ui.cfg.button[2]), JSON.stringify({ label: "Next", icon: "next", run: "playerctl next" }))
        verify(findChild(ui, "action Next").chosen && !findChild(ui, "action Previous").chosen)
        compare(find("label").text, "Next")
        push("save")
        compare(saves.count, 1)
        verify(saves.signalArguments[0][0].includes('run = "playerctl next"'))
        ui.saved(saves.signalArguments[0][0])
        compare(ui.changed, false)
    }

    function test_type_a_name_and_command() {
        push("button1")
        type("label", "Say hi")
        push("tab Command")
        type("run", "notify-send \"hi\" 'a\\b'")
        push("picture")
        push("icon star")
        compare(JSON.stringify(ui.cfg.button[1]), JSON.stringify({ label: "Say hi", icon: "star", run: "notify-send \"hi\" 'a\\b'" }))
        push("try")
        compare(tries.signalArguments[0][0], "notify-send \"hi\" 'a\\b'")
        // The fields follow the selection after typing.
        push("button0")
        compare(find("label").text, ui.cfg.button[0].label)
    }

    function test_add_move_and_remove() {
        const before = ui.cfg.button.map(b => b.label)
        push("addButton")
        compare(ui.cfg.button.length, 8)
        compare(ui.index, 7)
        verify(!findChild(ui, "addButton").visible)
        shot("eight")
        drag("button7", -1)
        compare(ui.index, 6)
        compare(ui.cfg.button[7].label, before[6])
        push("remove")
        compare(ui.cfg.button.map(b => b.label).join(), before.join())
        for (let i = 0; i < 7; i++) push("remove")
        compare(ui.cfg.button.length, 0)
        compare(ui.part, "general")
        push("addButton")
        compare(ui.cfg.button.length, 1)
    }

    function test_drag_to_reorder() {
        const labels = ui.cfg.button.map(b => b.label)
        drag("button0", 2)
        compare(ui.cfg.button.map(b => b.label).slice(0, 3).join(), [labels[1], labels[2], labels[0]].join())
        compare(ui.index, 2)
        // Everything is back in line afterwards.
        for (let i = 1; i < 7; i++) compare(Math.round(findChild(ui, "button" + i).x), Math.round(findChild(ui, "button0").x + i * (findChild(ui, "button0").width + 4)))
        findChild(ui, "button2").forceActiveFocus()
        keyClick(Qt.Key_Left, Qt.ControlModifier)
        keyClick(Qt.Key_Left, Qt.ControlModifier)
        compare(ui.cfg.button.map(b => b.label).join(), labels.join())
    }

    function test_edges() {
        push("bottom")
        push("slider tracks")
        compare(JSON.stringify(ui.cfg.bottom), JSON.stringify({ slider: "tracks", step_mm: 25 }))
        push("left")
        push("slider custom")
        type("down", "echo down")
        type("up", "echo up")
        compare(ui.cfg.left.up, "echo up")
        shot("edge")
        push("right")
        push("slider volume")
        compare(JSON.stringify(ui.cfg.right), JSON.stringify({ slider: "volume" }))
    }

    function test_shapes() {
        push("shape1")
        push("picture")
        push("pick square")
        shot("pick")
        push("tab Media")
        push("action Play/Pause")
        compare(JSON.stringify(ui.cfg.shape[1]), JSON.stringify({ shape: "square", label: "Play/Pause", run: "playerctl play-pause" }))
        verify(!findChild(ui, "pick circle").enabled)
        shot("shape")
        push("addShape")
        compare(ui.cfg.shape.length, 4)
        push("picture")
        type("newShape", "heart")
        push("teach")
        compare(learns.signalArguments[0][0], "heart")
        ui.learning = "heart"
        wait(250)
        shot("learn")
        ui.learning = ""
    }

    function test_open_an_app() {
        push("shape1")
        push("tab Apps")
        type("findApp", "fi")
        verify(findChild(ui, "app Files") && !findChild(ui, "app Text Editor"))
        push("app Firefox")
        compare(JSON.stringify(ui.cfg.shape[1]), JSON.stringify({ shape: "tick", label: "Firefox", run: "gtk-launch Firefox.desktop" }))
        verify(findChild(ui, "app Firefox").chosen && !findChild(ui, "app Files").chosen)
        mouseMove(ui, 400, 20)
        wait(300)
        shot("app")
        // Coming back shows the tab with the chosen app, and all apps.
        push("shape0")
        verify(!findChild(ui, "app Firefox"))
        push("shape1")
        verify(find("app Firefox").chosen && findChild(ui, "app Text Editor"))
        // A button gets a picture as well.
        push("button0")
        push("tab Apps")
        push("app Files")
        compare(JSON.stringify(ui.cfg.button[0]), JSON.stringify({ label: "Files", icon: "star", run: "gtk-launch Files.desktop" }))
    }

    function test_turn_off_and_on() {
        ui.on = true
        push("power")
        compare(powers.signalArguments[0][0], false)
        ui.on = false
        compare(ui.changed, false)
        wait(250)
        shot("off")
        push("power")
        compare(powers.signalArguments[1][0], true)
        ui.saved(ui.savedToml)
        compare(ui.message, "Saved, for when Edgepad is on.")
    }

    function test_general() {
        push("general")
        push("hud minimal")
        shot("views")
        push("hud action")
        push("accent #95d5a7")
        compare(ui.cfg.accent, "#95d5a7")
        compare(ui.cfg.hud, "action")
        const bar = find("bar show_after_ms")
        mouseClick(bar, bar.width / 2, bar.height / 2)
        compare(ui.cfg.show_after_ms, 500)
        compare(findChild(ui, "value show_after_ms").text, "500 ms")
        verify(findChild(ui, "hud action").chosen && !findChild(ui, "hud minimal").chosen)
        wait(250)
        shot("general")
    }

    function test_new_shapes_keep_unsaved_changes() {
        ui.set("label", "Mine")
        const d = JSON.parse(description)
        d.shapes.push({ name: "heart", learned: true, points: [[0, 0], [1, 1]] })
        ui.loadShapes(d)
        compare(ui.cfg.button[0].label, "Mine")
        verify(ui.freeShape())
        compare(ui.info.shapes.length, d.shapes.length)
    }

    // The runner script feeds this to `edgepad save`.
    function test_zz_everything_changed_can_be_saved() {
        push("button1")
        push("tab Command")
        type("run", "notify-send \"hi\" 'a\\b'")
        push("left"); push("slider custom"); type("down", "echo down"); type("up", "echo up")
        push("bottom"); push("slider tracks")
        push("shape0"); push("picture"); push("pick v")
        push("general"); push("hud off"); push("accent #95d5a7")
        push("save")
        console.log("TOML:" + encodeURIComponent(saves.signalArguments[0][0]))
    }
}
