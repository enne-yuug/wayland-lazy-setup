# machines/

Laptop panels, and below them the monitors plugged into them.

Colour profiles for built-in laptop panels, one folder per panel:

- `panel`: the model name the panel reports in its EDID (one line, as in
  `strings /sys/class/drm/*-eDP-*/edid`)
- `*.icm`: its measured ICC profile

`install.sh` (`setup_panel_profile`) reads every built-in screen's EDID. When
one matches a folder here, it installs that profile to
`/usr/local/share/color/icc/` and links `~/.local/share/icc/display.icc` to it.
After that:

- `~/.local/bin/wallpaper` shows the wallpaper and the theme colours converted
  to the profile.
- `display-gamma.service` loads its calibration curves (`vcgt`) onto the screen
  (`src/display-gamma`).
- Firefox colour-manages everything with it
  (`/usr/lib/firefox/browser/defaults/preferences/wayland-lazy-setup-icc.js`).

On any other machine nothing happens.

| folder | panel | in | profile |
|---|---|---|---|
| `boe-nv140fhm-n48` | BOE NV140FHM-N48, 14" 1080p IPS | ThinkPad T14 Gen 1 | Notebookcheck's review measurement (`NV140FHM_N48_16-10-2021.icm`) |

## Monitors

A folder with a `monitor` file instead of `panel` (the model name in its EDID)
is a monitor's. `install.sh` puts them all in
`/usr/local/share/color/icc/monitors/`. While one is plugged in,
`~/.local/bin/wallpaper` uses its profile for the wallpaper, the theme colours
and Firefox (from Firefox's next start) in place of the laptop panel's, so the
monitor looks right and the laptop a little off. A monitor without a profile
gets plain sRGB.

| folder | monitor | profile |
|---|---|---|
| `viewsonic-vx3276-qhd` | ViewSonic VX3276-QHD, 32" 1440p IPS | Not measured: made from its EDID (`scripts/edid-icc.py`), as no measured one turned up on 16 Dec 2026 |

A `mode` file (`WIDTHxHEIGHT@HZ`) next to `monitor` is the mode it should be in
from the start, the same one as in Displays. If the monitor is plugged in when
`install.sh` runs, it puts `video=PORT:MODE` in `/etc/kernel/cmdline` and
rebuilds the boot image, so the disk password screen is in that mode already
and the desktop doesn't have to change it, which blanks the monitor. Only on
machines with the disk password screen (`splash/`).

The kernel goes by port, not by monitor: another monitor on that port without
the mode may stay black until the desktop is there (the laptop's screen still
works). To undo it, delete the `mode` file and the `video=` word, then run
`sudo mkinitcpio -P`. On another port, run `install.sh` again.
