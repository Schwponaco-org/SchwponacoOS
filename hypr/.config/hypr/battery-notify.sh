#!/bin/sh
# Warns once at 10% and once at 5% while on battery; each warning re-arms only after charging back above its level.
# Data: the kernel's battery files in /sys/class/power_supply/BAT0 (set $BATTERY if yours is BAT1 etc.).
# Shown by dunst via notify-send (libnotify).
# Also switches the power profile when the charger is plugged or unplugged: power-saver on battery,
# balanced on AC (power-profiles-daemon), within 30 seconds. Only on a change, so a profile picked by hand
# stays until then.
bat=${BATTERY:-/sys/class/power_supply/BAT0}
warned=100  # lowest level already warned about this discharge
on_battery=""  # unknown until the first check, so the right profile is set at login

while :; do
    cap=$(cat "$bat/capacity")
    [ "$cap" -gt 10 ] && warned=100
    [ "$cap" -gt 5 ] && [ "$warned" -lt 10 ] && warned=10
    status=$(cat "$bat/status")
    now=$([ "$status" = Discharging ] && echo yes || echo no)
    if [ "$now" != "$on_battery" ]; then
        on_battery=$now
        powerprofilesctl set "$([ "$now" = yes ] && echo power-saver || echo balanced)"
    fi
    if [ "$status" = Discharging ]; then
        # Keep-session mode (~/.local/bin/session-keep) is on: save the session to disk before the battery dies.
        if [ "$cap" -le 3 ] && grep -q '^/swapfile ' /proc/swaps; then
            ~/.local/bin/session-keep hibernate
        fi
        if [ "$cap" -le 5 ] && [ "$warned" -gt 5 ]; then
            notify-send -a battery -u critical -h string:x-dunst-stack-tag:battery "Battery critical" "$cap% left, plug in now"
            warned=5
        elif [ "$cap" -le 10 ] && [ "$warned" -gt 10 ]; then
            notify-send -a battery -u normal -h string:x-dunst-stack-tag:battery "Battery low" "$cap% left"
            warned=10
        fi
    fi
    sleep 30
done
