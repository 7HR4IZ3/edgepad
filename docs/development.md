# Development

## How it works

1. Hyprland reports the hold key through its global shortcuts protocol: `edgepad:hold` when it goes down
   and up, `edgepad:cancel` when Alt was meant for something else.
2. While the key is held, Edgepad takes the touchpad for itself (`EVIOCGRAB`) and turns finger positions
   into gestures.
3. What belongs to the desktop, such as two fingers, is replayed through a virtual copy of the touchpad.
4. The overlay is drawn as SVG and shown on a layer surface that takes no input or focus.

Commands run in a shell, as you. The settings window is a separate program that talks to Edgepad through
`edgepad describe`, `save`, `learn`, `status`, `on`, `off` and `restart`.

## Code

| File | Contents |
|---|---|
| `main.blood` | Main loop and commands |
| `engine.blood` | Finger positions to gestures. Does no I/O, so the tests need no hardware |
| `shape.blood` | Shape recognizer |
| `pad.blood` | Reads the touchpad, and hands touches back |
| `wl.blood` | Wayland client |
| `hud.blood` | Draws the overlay |
| `config.blood` | Settings and their defaults |
| `describe.blood` | What the settings window offers: ready-made actions, icons, shapes |
| `glyphs.blood` | Letter shapes, made by `tools/gen_glyphs.py` |
| `sys.blood`, `sys.c` | The few system calls Blood can't make itself |
| `settings/` | The settings window, in QML |
| `ambxst-mod/` | Has Ambxst show volume and brightness through Edgepad |
| `install/` | Device rule, desktop entry and icon |

## Build and test

```sh
blood build edgepad.main -o build/edgepad
blood test                  # gestures, shapes, settings and what the overlay says
tools/test_settings.sh      # the settings window, off screen. Needs the build and Qt's qmltestrunner
./install.sh update         # builds, installs and restarts
```

`tools/test_settings.sh FOLDER` also saves pictures of the window to that folder.

To try Edgepad on another touchpad, set `EDGEPAD_DEVICE` to its device, such as `/dev/input/event7`.

## Add things

- **A ready-made action:** add a line to `actions` in `describe.blood`.
- **An icon:** add it to `Icon` and `ICONS` in `config.blood`, and draw it in `icon_body` in `hud.blood`.
- **A built-in shape:** add it to `BUILTIN` and `builtin` in `shape.blood`.
