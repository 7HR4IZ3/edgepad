<p align="center"><img src="install/edgepad.svg" width="96" alt=""></p>
<h1 align="center">Edgepad</h1>
<p align="center">Hold Alt and your touchpad becomes a control pad. Let go and it's a touchpad again.</p>

![The overlay in use: volume, buttons, skipping and drawing a shape](docs/overlay.png)

Edgepad is for [Hyprland](https://hypr.land) on Linux. It is written in
[Blood](https://github.com/anomalyco/blood) and inspired by
[ZincWolf Trackpad](https://zincwolf.app/trackpad).

## What it does

While you hold Alt:

| Where | At first it does this |
|---|---|
| Right edge | Changes the volume |
| Left edge | Changes the screen brightness |
| Bottom edge | Skips back or forward 5 seconds |
| Top edge | Runs one of up to eight buttons. Slide across and lift, or tap |
| Middle | Runs an action when you draw a shape: circle, tick or Z |

- **All of it can be changed** in the settings window, including your own commands and shapes.
- **Shapes and buttons can open your apps.** Pick any installed app from a list.
- **Your touchpad keeps working.** Two fingers, taps in the middle and pressing the pad still go to the
  desktop.
- **You choose how much you see:** the whole pad, or just the action in one line.
- **It can show your volume and brightness keys too**, in place of your desktop's own popup.
- **It never reads the keyboard.** Hyprland tells it when the hold key goes down and up.

!["Just the action": volume, a button, a stroke in progress and a recognized circle](docs/action.png)

## Install

You need:

- Hyprland with a Lua config. Edgepad is tested with 0.57.
- Blood. Follow [its instructions](https://github.com/anomalyco/blood#readme); it fetches the version
  that Edgepad needs.
- [Quickshell](https://quickshell.org), for the settings window.
- `gtk-launch` (GTK 3), to open apps you pick, unless uwsm manages your session.
- `wpctl` (WirePlumber), `brightnessctl` and `playerctl`, for volume, brightness and media.

Then:

```sh
git clone https://github.com/7HR4IZ3/edgepad.git
cd edgepad
./install.sh
```

This builds Edgepad, installs it to `~/.local` and starts it. It asks for your password to install
[one device rule](install/70-edgepad.rules), which lets you use the touchpad and `/dev/uinput`
without root. Any program that you run can then simulate input too.

Last, [add the hold key to your Hyprland config](docs/hyprland.md). Without it, nothing happens when you
hold Alt.

To update, run `git pull` and `./install.sh update`, which doesn't need your password.

## Use

Open **Edgepad** from your launcher, or run `edgepad settings`.

![The settings window](docs/settings.png)

The switch at the top turns Edgepad off until you turn it on again, also after the next login.

## Documentation

- [Using Edgepad](docs/usage.md): gestures, views, your own shapes and all commands
- [Settings file](docs/configuration.md): every setting in `config.toml`
- [Hyprland setup](docs/hyprland.md): the hold key, starting at login and other shortcuts with Alt
- [Volume and brightness keys](docs/popups.md): Ambxst and other desktops
- [Troubleshooting](docs/troubleshooting.md), and how to uninstall
- [Development](docs/development.md): how it works, the code and the tests

## Good to know

- Edgepad works only on Hyprland.
- Some ready-made actions belong to one setup: Notes, Screenshot, Launcher, Clipboard and Lock use
  [Ambxst](https://github.com/Axenide/Ambxst), All windows uses a separate Quickshell overview, Terminal
  opens Ghostty and Browser opens Zen. On another setup, replace them with your own commands.
- The overlay can write only plain English letters, digits and signs. Other characters show as `?`.

## License

[MIT](LICENSE), except `glyphs.blood`. Its letter shapes come from the font Adwaita Sans, under the
[SIL Open Font License 1.1](LICENSES/AdwaitaSans-OFL.txt).
