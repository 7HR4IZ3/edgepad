# Troubleshooting

Start with `edgepad status` and `edgepad check`. If Edgepad doesn't start, run `edgepad` in a terminal to
see why.

| Problem | What to do |
|---|---|
| Nothing happens when I hold Alt | Run `edgepad on`. If it is on, check the [hold key in your Hyprland config](hyprland.md), and `hyprctl configerrors` |
| "no permission to use ..." | Run `./install.sh` again without `update`, so that it installs the device rule |
| "found no multitouch touchpad" | Edgepad needs a touchpad that reports several fingers |
| The settings window doesn't open | Install [Quickshell](https://quickshell.org) and run `./install.sh update` |
| A button does nothing | Select it in the settings window and click **Try it**. The command may belong to a program you don't have |
| The overlay appears for another Alt shortcut | [Bind `edgepad:cancel` to it](hyprland.md#other-shortcuts-with-alt) |
| An app opens its menu when I let go of Alt | Check that `on_use` in the [settings file](configuration.md#general) isn't empty |
| A shape isn't recognized | Draw it larger, or [teach Edgepad your version](usage.md#your-own-shapes) under the same name |
| My touchpad stays taken | Let go of Alt. Edgepad gives the touchpad back after 20 seconds without a touch, or at once with `edgepad stop` |

## Uninstall

```sh
edgepad stop
rm ~/.local/bin/edgepad
rm -r ~/.local/share/edgepad
rm ~/.local/share/applications/edgepad.desktop
rm ~/.local/share/icons/hicolor/scalable/apps/edgepad.svg
sudo rm /etc/udev/rules.d/70-edgepad.rules
```

Then remove the lines from your Hyprland config, and the [Ambxst mod](popups.md#ambxst) if you installed it.
Your settings and learned shapes are in `~/.config/edgepad`.
