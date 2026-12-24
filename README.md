# edgepad

Hold Alt and the touchpad becomes a control pad. Let go and it's a normal touchpad again.
A Linux and Hyprland take on [ZincWolf Trackpad](https://zincwolf.app/trackpad), written in
[Blood](https://github.com/anomalyco/blood).

![The overlay](docs/overlay.png)

| Where | What it does at first |
|---|---|
| Right edge | Volume |
| Left edge | Screen brightness |
| Bottom edge | Skips back or forward 5 seconds |
| Top edge | Your buttons, such as previous, play/pause and next. Slide across and lift, or tap |
| Middle | Draw a shape: circle, tick or Z |

Two fingers, taps in the middle and pressing the pad still go to the desktop while Alt is held.

## Settings

![The settings window](docs/settings.png)

Open "edgepad settings" from the launcher, or run `edgepad settings`. It writes
`~/.config/edgepad/config.toml`, which you can also edit by hand, and keeps the previous version as
`config.toml.bak`.

The switch at the top of the window turns edgepad off, also at the next login, until it is turned on
again. `edgepad toggle` does the same, for a key binding.

```
edgepad settings      open the settings window
edgepad on            turn it on. Also: off, toggle and status
edgepad check         check the settings and the access to the touchpad
edgepad restart       start it, or apply settings changed by hand
edgepad learn heart   teach it a shape by drawing it three times
edgepad demo          show the overlay with a simulated finger
edgepad stop          stop it until the next login
```

The hold key is set in Hyprland, not here. The layer rule blurs what is behind the overlay:

```lua
for _, key in ipairs({ "Alt_L", "Alt_R" }) do
    hl.bind(key, hl.dsp.global("edgepad:hold"), { non_consuming = true, ignore_mods = true })
end
-- Alt was for one of these shortcuts, so edgepad ends its hold and hides.
for _, keys in ipairs({ "ALT + Tab", "ALT + SHIFT + Tab", "ALT + Space" }) do
    hl.bind(keys, hl.dsp.global("edgepad:cancel"))
end
hl.layer_rule({ name = "edgepad", match = { namespace = "^edgepad$" }, blur = true, ignore_alpha = 0.3, no_anim = true })
```

To start it at login, have Hyprland run `~/.local/bin/edgepad` when it starts.

Many apps open their menu when Alt goes down and up with nothing in between. So at the first touch of
each hold, the `on_use` setting has Hyprland tap Ctrl. For another hold key, `on_use` can be empty.

## Install

`./install.sh` builds it, copies it and the settings window to `~/.local`, and installs one udev rule.
`./install.sh update` skips the rule. The rule gives the logged-in user the touchpad and `/dev/uinput`,
so any program you run can also simulate input. edgepad never opens the keyboard: Hyprland tells it
when the hold key goes down and up. The settings window needs [Quickshell](https://quickshell.org).

## Code

| File | Contents |
|---|---|
| `engine.blood` | Finger positions to gestures. Pure, so the tests need no hardware |
| `shape.blood` | Shape recognizer |
| `pad.blood` | Reads the touchpad, and hands touches back |
| `wl.blood` | Wayland client |
| `hud.blood` | Draws the overlay |
| `config.blood` | Settings and their defaults |
| `describe.blood` | What the settings window offers: ready-made actions, icons, shapes |
| `settings/` | The settings window, in QML |
| `main.blood` | Main loop and commands |
| `sys.c` | The few system calls Blood can't make itself |

`blood test` runs the tests, and `tools/test_settings.sh` those of the settings window.

## License

[MIT](LICENSE), except `glyphs.blood`. Its letter shapes come from the font Adwaita Sans, under the
[SIL Open Font License 1.1](LICENSES/AdwaitaSans-OFL.txt).
