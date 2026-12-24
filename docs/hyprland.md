# Hyprland setup

Add this to your Hyprland Lua config:

```lua
-- Holding either Alt turns the touchpad into a control pad.
for _, key in ipairs({ "Alt_L", "Alt_R" }) do
    hl.bind(key, hl.dsp.global("edgepad:hold"), { non_consuming = true, ignore_mods = true })
end

-- Alt was for one of these shortcuts, so Edgepad stands down until the next press of Alt.
for _, keys in ipairs({ "ALT + Tab", "ALT + SHIFT + Tab", "ALT + Space" }) do
    hl.bind(keys, hl.dsp.global("edgepad:cancel"))
end

-- Blurs what is behind the overlay. Edgepad animates it itself.
hl.layer_rule({ name = "edgepad", match = { namespace = "^edgepad$" }, blur = true, ignore_alpha = 0.3, no_anim = true })
```

To start Edgepad at login:

```lua
hl.on("hyprland.start", function ()
    hl.exec_cmd(os.getenv("HOME") .. "/.local/bin/edgepad")
end)
```

`edgepad off` also holds for the next login, so you can leave that line in place.

## Other shortcuts with Alt

Your own shortcuts keep working. Bind `edgepad:cancel` to the ones that make the overlay appear, as above
for Alt+Tab. Hyprland then runs both.

## Another hold key

Put the key in place of `Alt_L` and `Alt_R`, such as `Super_L`. The [`on_use` setting](configuration.md#general)
is only there for Alt, so set it to `""`.

## A key to turn Edgepad on and off

```lua
hl.bind("SUPER + F10", hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/edgepad toggle"))
```
