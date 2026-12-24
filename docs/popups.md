# Volume and brightness keys

Edgepad can show every change of the volume, microphone and brightness, not only those that you make on
the touchpad.

## Ambxst

The mod in [`ambxst-mod/`](../ambxst-mod) passes these changes to Edgepad. Ambxst's own popup stays hidden
while Edgepad is running, and comes back when Edgepad is off or set to show nothing.

Run this in the Edgepad folder:

```sh
ambxst mods install ./ambxst-mod
ambxst mods enable edgepad.osd
ambxst reload
```

To undo it:

```sh
ambxst mods disable edgepad.osd
ambxst reload
```

The mod is tested with Ambxst 1.4.2.

## Other desktops

Have whatever changes the level call `edgepad show` with the new one, from 0 to 1:

```sh
edgepad show volume 0.52
edgepad show volume 0.52 muted
edgepad show brightness 0.35
edgepad show mic 0.8
```

It doesn't change anything itself. It fails when Edgepad isn't running or is set to show nothing, so a
script can fall back to another popup:

```sh
edgepad show volume 0.52 || notify-send "Volume 52%"
```
