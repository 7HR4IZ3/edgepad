# Settings file

The settings window writes `~/.config/edgepad/config.toml`. You can also edit it by hand:

```sh
edgepad check     # finds mistakes
edgepad restart   # applies the changes
```

Saving in the window rewrites the file, without comments of your own, and keeps the previous version as
`config.toml.bak`. Anything you leave out keeps its default. Buttons and shapes have none, so a file
without them has no buttons or shapes. To start over, delete the file and run `edgepad restart`.

## General

| Setting | Default | Meaning |
|---|---|---|
| `hud` | `"pad"` | What to show: `"pad"`, `"minimal"` (the pad for buttons and shapes only), `"action"` (just the action) or `"off"` |
| `accent` | `"auto"` | The colour of what is in use, such as `"#adc6ff"`. `"auto"` follows Ambxst's theme, or is light blue without Ambxst |
| `margin` | `170` | Distance from the bottom of the screen, 0 to 1000 |
| `show_after_ms` | `500` | How long to hold Alt before the pad shows, 0 to 5000. A touch shows it at once |
| `edge_mm` | `13` | Width of the edges in millimetres, 5 to 30 |
| `travel_mm` | `50` | Finger movement from 0 to 100% in millimetres, 10 to 300 |
| `on_use` | see below | A command to run at the first touch of each hold |

Many apps open their menu when Alt goes down and up with nothing in between. The `on_use` of a new
settings file prevents that by having Hyprland tap Ctrl. If you use another hold key, set it to `""`.

## Edges

There is one table each for `left`, `right` and `bottom`:

```toml
[left]
slider = "brightness"

[right]
slider = "volume"

[bottom]
slider = "custom"
step_mm = 12
down = "notify-send left"
up = "notify-send right"
down_label = "Left"
up_label = "Right"
```

| `slider` | What it does | Default `step_mm` |
|---|---|---|
| `"volume"` | Volume | |
| `"brightness"` | Screen brightness | |
| `"seek"` | Skips 5 seconds back or forward | 9 |
| `"tracks"` | Previous or next track | 25 |
| `"workspaces"` | Previous or next desktop | 18 |
| `"custom"` | Runs `down` or `up`. Both are required | 9 |
| `"off"` | Nothing. The middle gets the space | |

`step_mm` is the finger movement for one step, 2 to 100.

## Buttons

Up to eight, from left to right:

```toml
[[button]]
label = "Play/Pause"
icon = "play"
run = "playerctl play-pause"
```

`run` is a shell command. `icon` is one of: `volume`, `mute`, `sun`, `back`, `forward`, `play`, `note`,
`camera`, `desktop`, `windows`, `star`, `left`, `right`, `terminal`, `folder`, `lock`, `previous`,
`next`, `stop`, `mic`, `search`, `close`, `expand`, `globe`. Without one, it is `star`.

## Shapes

```toml
[[shape]]
shape = "circle"
label = "All windows"
run = "my-window-switcher"
```

`shape` is a shape that you taught Edgepad, or a built-in one: `circle`, `tick`, `z`, `square`,
`triangle`, `caret`, `v`, `up`, `down`, `left`, `right`. Without a `label`, the overlay shows the
shape's name.

To open an app, let `run` start its desktop entry, which is what the **Apps** tab in the settings window
fills in: `uwsm app -- firefox.desktop` if uwsm manages your session, or else `gtk-launch firefox.desktop`.
