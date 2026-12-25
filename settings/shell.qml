//@ pragma AppId edgepad
//@ pragma ShellId edgepad-settings
// The settings window. Start it with: edgepad settings
import QtQuick
import Quickshell
import Quickshell.Io

ShellRoot {
    id: shell

    readonly property string edgepad: Quickshell.env("EDGEPAD") || Quickshell.env("HOME") + "/.local/bin/edgepad"

    Connections {
        target: Quickshell
        function onLastWindowClosed() {
            // Closing the window ends `learn`, which had stopped the running edgepad.
            if (learn.running) Quickshell.execDetached([shell.edgepad, "restart"])
            Qt.quit()
        }
    }

    // `then` gets the exit code, what it printed, and its error message.
    component Command: Process {
        id: self
        property var then
        property string input: ""
        stdinEnabled: true
        onStarted: { write(input); stdinEnabled = false }
        stdout: StdioCollector { id: out }
        stderr: StdioCollector { id: err }
        onExited: code => {
            stdinEnabled = true
            self.then(code, out.text, err.text.trim().replace(/^edgepad: /, ""))
        }
    }

    Command {
        id: describe
        property bool shapesOnly: false
        command: [shell.edgepad, "describe"]
        running: true
        then: (code, text, error) => {
            if (code !== 0) ui.report(error || "Edgepad can't read its settings.", true)
            else if (shapesOnly) ui.loadShapes(JSON.parse(text))
            else ui.load(JSON.parse(text))
        }
    }

    // How to open an app: through uwsm if it manages the session, as it then tracks each app by itself.
    property string launcher: ""
    Command {
        command: ["sh", "-c", "uwsm check is-active"]
        running: true
        then: code => { shell.launcher = code === 0 ? "uwsm app --" : "gtk-launch"; listApps.restart() }
    }

    // Changes once for every app while Quickshell reads them, so wait until it is done.
    readonly property var entries: DesktopEntries.applications.values
    onEntriesChanged: listApps.restart()
    Timer {
        id: listApps
        interval: 100
        onTriggered: {
            if (!shell.launcher) return
            const quote = s => /^[\w.-]+$/.test(s) ? s : `'${s.replace(/'/g, "'\\''")}'`
            ui.apps = [...shell.entries].map(e => ({
                label: e.name, icon: "star", image: Quickshell.iconPath(e.icon, true),
                run: `${shell.launcher} ${quote(e.id + ".desktop")}`
            })).sort((a, b) => a.label.localeCompare(b.label))
        }
    }

    Command {
        id: save
        command: [shell.edgepad, "save"]
        then: (code, text, error) => {
            if (code !== 0) return ui.report("Not saved: " + error, true)
            ui.saved(input)
            restart.running = true
        }
    }

    Command {
        id: restart
        command: [shell.edgepad, "restart"]
        then: (code, text, error) => { if (code !== 0) ui.report("Saved, but Edgepad didn't restart: " + error, true) }
    }

    Command {
        id: power
        then: (code, text, error) => {
            ui.report(code === 0 ? "" : error, code !== 0)
            status.running = true
        }
    }

    // It can also be turned on and off outside this window. Not asked while it restarts.
    Command {
        id: status
        command: [shell.edgepad, "status"]
        then: (code, text, error) => { if (code === 0 && !shell.busy) ui.on = text.trim() === "on" }
    }

    readonly property bool busy: power.running || restart.running || save.running || learn.running

    Timer {
        interval: 2000
        repeat: true
        running: !shell.busy
        onTriggered: status.running = true
    }

    Command {
        id: learn
        then: (code, text, error) => {
            const name = ui.learning
            ui.learning = ""
            restart.running = true
            if (code === 0) {
                describe.shapesOnly = true
                describe.running = true
                ui.report(`Learned "${name}". Pick it from the shapes to use it.`, false)
            } else if (!cancelled) ui.report(error, true)
        }
        property bool cancelled: false
    }

    FloatingWindow {
        title: "Edgepad"
        implicitWidth: 1240
        implicitHeight: 760
        // Hyprland lets a window with one possible size float.
        minimumSize: Qt.size(1240, 760)
        maximumSize: Qt.size(1240, 760)
        color: "#0b0d13"

        Settings {
            id: ui
            anchors.fill: parent
            onSaveRequested: toml => { save.input = toml; save.running = true }
            onRevert: { ui.report("", false); describe.shapesOnly = false; describe.running = true }
            onTryRequested: command => Quickshell.execDetached(["sh", "-c", command])
            onLearnRequested: name => {
                ui.learning = name
                learn.cancelled = false
                learn.command = [shell.edgepad, "learn", name]
                learn.running = true
            }
            onPowerRequested: on => {
                if (shell.busy) return
                ui.on = on
                power.command = [shell.edgepad, on ? "on" : "off"]
                power.running = true
            }
            onCancelLearnRequested: { learn.cancelled = true; learn.running = false }
        }
    }
}
