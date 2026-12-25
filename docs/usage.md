# Using Edgepad

Hold Alt, use the touchpad, and let go.

## Gestures

| Gesture | Result |
|---|---|
| Slide along the left or right edge | Up is more, down is less |
| Slide along the bottom edge | Right is forward, left is back |
| Tap or slide along the top edge | Runs the button under your finger when you lift it. Slide down off the row to cancel |
| Draw in the middle | Runs the action of the shape when you lift your finger |
| Two fingers, a tap in the middle, or pressing the pad | Goes to the desktop as usual |

Letting go of Alt before you lift your finger cancels a button or shape.

An edge can change the volume or the screen brightness, skip in what is playing, go to the previous or
next track, switch desktops, run your own commands, or do nothing.

## What you see

Under **General**, choose what to show while you hold Alt:

| View | What it shows |
|---|---|
| The whole pad | A picture of the pad with everything on it |
| The pad for buttons and shapes only | One line for the edges, and the pad while you use a button or draw |
| Just the action | One line that names what lifting your finger would do. It changes as you slide or draw |
| Nothing | No overlay. The gestures still work |

The pad appears when you touch it, or after half a second of holding Alt. You can change that time.

## Opening apps

Select a shape or button in the settings window, go to the **Apps** tab and pick an app. Then **Save**.
Drawing the shape opens the app. To give an app a shape of its own, click the **+** in the middle first.

## Your own shapes

Edgepad knows these shapes: circle, tick, Z, square, triangle, caret, V, and straight lines up, down,
left and right.

To teach it another one, select a shape in the settings window, click its picture, type a name and click
**Teach**. Then hold Alt and draw it three times. You can also do this with `edgepad learn heart`.

If you teach it a shape with the name of a built-in one, yours replaces it. Learned shapes are kept in
`~/.config/edgepad/shapes.txt`.

## Commands

| Command | What it does |
|---|---|
| `edgepad settings` | Opens the settings window |
| `edgepad on`, `off` | Turns Edgepad on or off, also for the next login |
| `edgepad toggle` | Turns it off if it is running, or else on. Useful for a key binding |
| `edgepad status` | Prints `on` or `off` |
| `edgepad restart` | Applies settings that you changed by hand |
| `edgepad stop` | Stops it until the next login or restart |
| `edgepad check` | Checks the settings, the access to the touchpad and the compositor |
| `edgepad learn NAME` | Teaches it a shape |
| `edgepad show volume 0.5` | Shows a level that something else changed. See [Volume and brightness keys](popups.md) |
| `edgepad demo` | Plays a demo of the overlay, without running anything |
| `edgepad` | Runs in the foreground, and prints any errors |

`edgepad help` also lists `describe` and `save`, which the settings window uses.
