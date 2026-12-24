#!/bin/sh
# The part that needs root: the device rule. Undo it with: rm /etc/udev/rules.d/70-edgepad.rules
set -eu
cd "$(dirname "$0")"
install -m 644 70-edgepad.rules /etc/udev/rules.d/70-edgepad.rules
modprobe uinput
udevadm control --reload
udevadm trigger --subsystem-match=misc --sysname-match=uinput
udevadm trigger --subsystem-match=input --property-match=ID_INPUT_TOUCHPAD=1
udevadm settle
