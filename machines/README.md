# machines/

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
