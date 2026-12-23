# wayland-lazy-setup

My "lazy" Wayland desktop for Arch Linux: **dwl**, **foot**, **rofi** and
**Firefox**, plus zsh and my nvim config, set up to feel like my Mac (dwmac,
Ghostty, sketchybar, JankyBorders). Unlike its X11 twin, x11-lazy-setup, it
has the Mac's looks too: the bar and
the terminal are translucent with the wallpaper blurred behind them, and
windows have rounded corners and shadows. One script installs it on a running
machine or into an image root.

![The desktop on both monitors: nvim, Firefox, and Claude Code in a terminal calling me a dumbass](docs/screenshot.png)

*Moments after I had to ask Claude how to take a screenshot in my own setup.*

*Claude was being generous in the screenshot, this setup is almost entirely vibecoded so use at your own peril*

## Install

On an Arch machine, as the user who will use the desktop:

```sh
git clone <this repo> ~/proj/wayland-lazy-setup
cd ~/proj/wayland-lazy-setup
./install.sh            # shows what it will do, then asks; sudo for system steps
```

Then reboot. On an encrypted disk the disk password screen comes first; then
the desktop starts by itself, as the disk password was the login. Without one
it starts locked, and the lock screen is the login screen. It's the **dwl** session:
`~/.local/bin/dwl-session` → `dwl -s dwl-startup`, with `dwl-status`
feeding the bar. The desktop has the same wallpaper as the screen before it.

### Reinstalling a laptop

1. Boot the Arch ISO and run `archinstall`. Under **Disk encryption**, set the
   type to LUKS, set the password, **and select the root partition**. On the
   summary screen before it starts, check that encryption is listed for root.
   Give it a user in `wheel`, NetworkManager, and systemd-boot.
2. After the first boot (log in on the console), connect to the network
   (`nmtui`), then:
   ```sh
   sudo pacman -S --needed git
   git clone <this repo> ~/proj/wayland-lazy-setup
   ~/proj/wayland-lazy-setup/install.sh
   ```
3. Reboot. The boot should ask for the disk password (on a screen that looks
   like the lock screen), and `lsblk -f` should
   show `crypto_LUKS` on the root partition.
4. If it has a fingerprint reader, run `fprintd-enroll` to unlock the screen
   and use `sudo` with a finger.

### What it does

The script is safe to re-run. Every step checks first and skips what's done:

| Step | What it does |
|---|---|
| packages | `pacman -Syu --needed` from `packages.txt` + `build-packages.txt` + `disk-packages.txt` (the login screen, the ISO-building tools and a couple of old ones, not on the live ISO); then `pinned-packages.txt` held back at its versions (from the Arch Linux Archive, and `IgnorePkg` in `/etc/pacman.conf`): none at the moment |
| aur | `aur-packages.txt` (claude-code, claude-desktop, python-pywalfox) through `yay`, as you. If yay isn't installed, it's built from the AUR first. Not with `--live` or `--root`: run `./install.sh` on the installed system for these. |
| build | dwl from the pinned upstream commit in `src/<name>/PIN`, with `src/<name>/patches/*.diff` (in order) and, for dwl, `src/dwl/config.h`, installed to `/usr/local`. It rebuilds only when PIN, patches or config.h change. `display-gamma` (`src/display-gamma`, ours) into `/usr/local/bin`. powerlevel10k (AUR-only) is installed from a pinned commit to `/usr/local/share/zsh-theme-powerlevel10k`. |
| config | Symlinks `home/` into your home: each file at the top level, each entry of `.config/`, each file of `.local/bin/` and `.local/share/applications/`. Anything already there is moved aside as `*.bak-<date>`, except broken symlinks (say into the repo's old location, after it was moved), which are just removed. Copies the default wallpapers (`wallpapers/`) into `~/wallpapers` if it has no images. Then installs `system/` into `/`, sets up the login screen (`greeter/`, below), sets up the screen's colour profile if its panel has one in `machines/` (below), makes zsh your login shell, and enables NetworkManager, unless something else (systemd-networkd, iwd, …) already runs the network. It also enables Bluetooth, ModemManager, the weekly SSD TRIM (`fstrim.timer`) and network time (`systemd-timesyncd`). Where systemd-boot is the boot loader it sets `timeout 0` in its `loader.conf`, so the machine boots straight into the default entry with no menu (hold Space while it starts to get the menu). |
| user-tools | nvim plugins (at the `lazy-lock.json` commits), treesitter parsers, Mason LSPs/tools and blink.cmp's matcher, via `scripts/nvim-bootstrap.lua`; `jupytext` (uv tool); gitstatusd for the prompt. |

Because the configs are symlinked, editing `~/.config/nvim` or `~/.zshrc` edits
this repo.

### Options

```
-y, --yes          don't ask; pacman runs with --noconfirm
-n, --dry-run      print every command instead of running it
    --root DIR     install into a target root instead (see below); needs --user
    --user NAME    whose home to set up (default: you)
    --copy         copy configs instead of symlinking
    --live         for the live ISO: leave out disk-packages.txt and the login screen
    --no-packages / --no-aur / --no-build / --no-config / --no-user-tools
                   skip a step
```

### Into an image root (`--root`)

For building images (see Live ISO below). Run it as root on an Arch host that has
`arch-install-scripts`:

```sh
# an empty root needs a base system and the user first:
pacstrap -c -G -M /path/to/airootfs base
useradd -R /path/to/airootfs -m -u 1000 -G wheel -s /usr/bin/zsh live
./install.sh --root /path/to/airootfs --user live --yes
```

What changes in this mode:

- Packages go into the root with `pacstrap`. Build dependencies are installed on the host.
- dwl is built on the host and installed with `DESTDIR`.
- Configs are **copied**, not linked, and owned by the user's uid and gid from the root's `/etc/passwd`.
- The login shell is set with `usermod -R`, and NetworkManager is enabled with `systemctl --root`.
- The user-tools step runs inside `arch-chroot` as that user, so the image's nvim works offline.

`image/build.sh` uses this mode to build the live ISO. Another image builder
could do the same, and pass `--no-packages` if it installs `packages.txt` itself.

## Live ISO

On an Arch x86_64 machine with `archiso` and `arch-install-scripts`:

```sh
sudo ./image/build.sh                              # ISO in out/
sudo ./image/build.sh -o /run/media/$USER/Ventoy   # or straight onto the stick
run_archiso -b -i out/wayland-lazy-setup-*.iso     # try it in QEMU (BIOS; -u for UEFI)
```

The ISO boots by BIOS or UEFI, from Ventoy too, and logs in on tty1 as `live`
straight into dwl. `live` has no password and passwordless sudo. Everything
`install.sh` sets up is there, including nvim's plugins and language servers,
so it works offline. NetworkManager runs the network (`nmtui`).

In a VM without 3D acceleration (no `/dev/dri/renderD*`), `~/.zprofile` lets
dwl render in software (llvmpipe). It's slow, but everything still shows,
blur included.

The laptop tests (test tools, `presale-auto` / `presale-guided` and the
Laptop Test Report) live in their own image now, `~/proj/hardware-test-image`.
This ISO is for the last step, trying a laptop on day-to-day tasks with my
setup.

The ISO has the same desktop as an installed system, Thunar and the settings
tools included; `build.sh` passes `--live`, which only leaves out the login screen.

How it's built:
- It starts from archiso's `releng` profile, for the boot loaders, firmware and live tools.
- It turns the boot menus off (systemd-boot, syslinux and GRUB), so the ISO boots straight into the live system.
- It swaps releng's systemd-networkd/iwd for NetworkManager and the root autologin for `live`.
- It fills the root with `install.sh --root --live` before `mkarchiso` packs it.
- It adds `image/live-packages.txt` to the profile's package list.

The build takes several GB of scratch space in `/var/tmp` and wipes it before
and after. ISOs are build output: `out/` and `*.iso` are git-ignored.

## What it looks like next to the Mac

| Mac | Here | Notes |
|---|---|---|
| dwmac (`~/.config/dwmac/dwmac.toml`) | dwl (main) + `src/dwl/patches` | Same keys with Super for Cmd, except that Super+J/K wrap around. Same layout: master 70%, new windows at the bottom of the stack, 15px gaps, the pointer follows focus. |
| sketchybar | dwl's own bar + `~/.local/bin/dwl-status` | 40px (sketchybar's 32 and room for taller pills), Monokai at 85% over the blurred wallpaper (sketchybar's `blur_radius`), square corners. Left: only occupied workspaces, the focused one a Monokai green (`#A6E22E`) pill, 30px high and centred on the bar (`bar_pill_*` in `config.h`; `18-pill.diff`), at 90% so the dark bar doesn't dull it, and pressed into the bar: its upper edge casts a soft shadow down into it, its round ends a fainter one, and its bottom fades a little back into the bar's colour (`bar_inset*` in `config.h`; `16-inset.diff`), with the number dark; the other workspaces lie in dark wells of the same shape, like the status (`32-recess.diff`); a workspace asking for attention (say the browser's, after a link is opened from another app) is a red pill instead (`urgentcolor`, Monokai `#F92672`; `15-urgent.diff`) until you go to it. A subtle bevel (light top edge and sheen, darker bottom) and a soft shadow on the gap below give it some depth (`bar_bevel`, `bar_shadow_*` in `config.h`). Right: one long dark well, as on an iPod's display, pressed in with a deeper shadow and the bar's edge below it catching the light (`bar_well*`, `31-well.diff`, `32-recess.diff`), with icons from the same set as the house (`src/dwl/icons`): the wifi's strength or a wired plug (yellow "Connecting", red "Offline"; from NetworkManager), a speaker for the volume (red and crossed out when muted), a battery filled to its charge with the percentage (green, red at ≤20%, a bolt on AC power), then the date and time. Volume and network update the moment they change. Text in the pills and the wells, so all of the bar's, is smoothed in greys. |
| JankyBorders + macOS windows | dwl with scenefx | 2px borders, Monokai green `#A6E22E` on the focused window and a translucent dark one on the rest; a window alone on screen gets the dark one (`11-lone-window.diff`). 10px rounded corners and shadows lit from above: the focused window sits higher, with a wider, darker shadow than the rest (`12-depth.diff`). |
| Ghostty | foot | IntoneMono Nerd Font (Intel One Mono; the Mac has GoMono), the Monokai palette on the bar's background colour (from the wallpaper, so they match), orange cursor, 20/10px padding, 85% opacity like the bar (cells with their own background too, so nvim's floats and sidebars are see-through), the wallpaper blurred behind it, 10000 lines of scrollback (Shift+PgUp/PgDn, mouse wheel), Ctrl+=/−/0 zoom, Shift+Enter sends `ESC CR` like your Ghostty keybind, `COLORTERM=truecolor`. |
| Firefox | Firefox | Super+B opens a new window on this workspace, like Cmd+B in dwmac. Links and "show in folder" go to Firefox and the file manager (`system/etc/xdg/mimeapps.list`). |
| Finder | Thunar | Super+E, like Cmd+E in dwmac. Tabs and split view (F3). Follows the wallpaper's colours (see Wallpaper), translucent with blur like foot. Light (GTK3), instead of Dolphin and its KDE libraries. |
| Preview | ristretto | Double-click a photo in Thunar. GTK3 from Xfce like Thunar, so it uses the same `gtk.css` colours. iPhone photos (`.heic`) open and get thumbnails through `libheif`. |
| Spotlight | rofi (`~/.config/rofi/config.rasi`) | Super+Space. A centred box with app icons (Papirus-Dark), fuzzy search, coloured from the current wallpaper (Monokai until then), 85% opaque with the wallpaper blurred behind it and 10px corners. Layout from adi1090x's type-1/style-3, sized as a share of the screen (20.8% × 28.1%: 400×303 at 1080p). While it's open the whole screen behind it, bar included, is blurred and dimmed (`10-backdrop.diff`), and it has the focused window's green border while the window behind gives its own up (`13-launcher-focus.diff`). |
| zsh + zplug | zsh + pacman plugins | The same `.zshrc`: powerlevel10k with your `.p10k.zsh`, autosuggestions, syntax highlighting, vi mode with `jk`, cursor shapes. |
| `~/.config/nvim` | `home/.config/nvim` | Copied verbatim, plus two Linux-only tweaks (below) and `lua/plugins/markdown.lua`, which renders Markdown in the buffer (`<leader>um` switches it off and on). Plugins are pinned by `lazy-lock.json`; the Python REPL stack and LSPs are pre-installed. |
| keyboard layout | the machine's own, via `~/.local/bin/dwl-session` | dwl takes the X11 layout set with `localectl set-x11-keymap` (`/etc/vconsole.conf`), `gb` if none is set. Left Alt and the Windows key are swapped (see Keys). |
| desktop picture | `swaybg` via `~/.local/bin/wallpaper` | Paintings, all in the public domain (Kandinsky, Marc, Rousseau, Munch, Matisse and others), in `wallpapers/` with `credits.tsv` (file, title, artist, year), copied to `~/wallpapers`. "Wallpaper art" in rofi (`~/.local/bin/artwork`) lists them with thumbnails, the one on screen first and green; Enter switches to the selected one, colours included, and keeps it; Alt+C copies "Title – Artist, year". At each login, the one the login screen showed (a random one) until you pick one (see Wallpaper below), scaled to fill each monitor. It shows on empty workspaces and in the gaps, and blurred behind the bar and the terminal. To add more, drop images in `~/wallpapers`. |
| disk password (FileVault) | plymouth with our own theme (`splash/`, put in place by `install.sh`) | Looks like the lock screen, clock included, in place of the text prompt. It's also the login: the picture stays up while the desktop starts behind it, then slides up off it like the lock screen does (`25-boot-cover.diff`, `wayland-lazy-setup-handover`). Only on LUKS as archinstall sets it up (mkinitcpio's `encrypt` hook, a unified kernel image, systemd-boot). The wallpaper changes at every boot, or is the one chosen with `wallpaper IMAGE`: the disk is still locked then, so `wayland-lazy-setup-splash` leaves the next one, blurred, on the (unencrypted) boot partition, next to the kernel image, 45 seconds after each boot. The desktop then uses the same one. **If it ever fails:** hold Space while the laptop starts and pick the entry ending in "fallback", which asks in plain text. `install.sh` rebuilds the boot images only when something here changed, and puts the old ones back if that fails. |
| login window | At boot there's none: greetd starts the desktop as you after the disk password. If the disk has none (or a key file opens it), the desktop starts locked (`dwl -l`) and the lock screen asks. After logging out: greetd + nwg-hello in labwc (`disk-packages.txt`; `greeter/`, put in place by `install.sh`) | Looks like the lock screen: the date and time, a raised disc with a person in it, your user name (a list when there's more than one user) and a password field, over a random wallpaper, blurred and darkened, in the bar's colour for that wallpaper. Sleep, Reboot and Power off along the bottom. Enter logs in to dwl, and the desktop keeps that wallpaper: `/usr/local/bin/wayland-lazy-setup-greeter` leaves a symlink to it in `/var/cache/wayland-lazy-setup-greeter/wallpaper`, which `wallpaper` uses at login unless you've chosen one with `wallpaper IMAGE`. Its images are your `~/wallpapers`, which the greeter can't read, so `~/.local/bin/cache-wallpapers` copies them to `/usr/local/share/backgrounds/wayland-lazy-setup` (yours, made by `install.sh`) with each one's blurred background and bar colour made ahead: nothing is blurred at boot, and the lock screen uses the same blurred files. It runs by itself whenever something in `~/wallpapers` changes (`cache-wallpapers.path`, a user unit in `/etc/systemd/user` that `install.sh` enables for everyone) and at each login, and only blurs images that are new or changed (another size or time); removed ones leave the cache. nwg-hello is GTK3, laid out (`layout.ui`) and styled (`style.css`) like the lock screen; labwc is a small wlroots compositor with no key bindings here, so the login screen can't start anything else. Not on the live ISO, which logs in by itself. |
| System Settings | `~/.local/bin/settings` | "Settings" in rofi, with a gear; typing wifi, bluetooth, sound and so on finds it too. A rofi menu of small separate tools instead of a desktop's settings app: Wi-Fi (`~/.local/bin/wifi`, a rofi picker on nmcli: networks by signal, lock on secured ones, asks for new passwords, turn Wi-Fi on/off), Bluetooth (blueman), Sound (pavucontrol), Displays (`~/.local/bin/displays`: drag the monitors into place in wdisplays, pick resolution and refresh rate; kanshi puts them back when they're plugged in), Network: wired, VPN, hidden and enterprise Wi-Fi (nm-connection-editor), Mobile network (nm-connection-editor's mobile broadband set-up). The rofi parts look like the launcher; the GTK tools are translucent with blur in the wallpaper's colours like the terminal. `dwl-startup` runs blueman-applet (Bluetooth pairing prompts) and a polkit agent (admin password prompts); `install.sh` enables Bluetooth and ModemManager. `settings wifi` (or bluetooth, sound, displays, network, mobile) opens one directly. |
| lock screen | hyprlock via `~/.local/bin/lock`, laid out by `~/.config/hyprlock` | Closing the lid locks the screen before the laptop sleeps (swayidle, started by `dwl-startup`). With a monitor plugged in, closing it locks but doesn't sleep (`system/etc/systemd/logind.conf.d`): to work with the lid shut, unlock on the other keyboard. 10 minutes without a key or the mouse lock too, unless a video is playing, and so does Super+Ctrl+Q. If hyprlock can't lock, swaylock does, plainly. Your programs keep running behind it; touch the fingerprint reader or type your password, whichever you like, to get back to them. It shows the date and time over the current wallpaper (blurred and darkened), a padlock in a raised disc with "Locked", and a password field, in the bar's colours. The disc and the field's shape are `panel.svg`, which `lock` colours and turns into a PNG once per wallpaper. Unlocked, it slides up off the screen with its blurred wallpaper, over the desktop already there (`24-lock-slide.diff`, `lock_slide_ms` in `config.h`). If hyprlock crashes, the screen stays locked and `lock` starts it again. If it ever gets stuck, Ctrl+Alt+F2 gives a console: log in there, run `pkill -USR1 hyprlock`, and go back with Ctrl+Alt+F1. On the live ISO (no password) Enter unlocks. To add a finger, run `fprintd-enroll` once (`fprintd-enroll -f left-index-finger` for another, `fprintd-verify` to test); without one only the password works. `sudo` takes a finger too (`install.sh` adds `pam_fprintd` to `/etc/pam.d/sudo`): it waits for one first, and asks for the password after 3 failed scans or 15 seconds. |
| natural scrolling | `src/dwl/patches/07-input.diff` + `config.h` | Touchpads scroll naturally; tap-to-click is on. Mice use a flat acceleration profile; TrackPoints keep the adaptive one. Pointer speed is a little above libinput's default for mice and the TrackPoint (`accel_speed` 0.3) The T14's touchpad moves the pointer on macOS's own trackpad curve instead, through libinput's custom profile (`mac_touchpads` in `config.h`, `22-mac-accel.diff`), 37% faster throughout: slow, small movements go a short way and fast ones a long way. Other touchpads use libinput's curve at `accel_speed_touchpad` 0.8 (`20-touchpad-speed.diff`). Touchpad scrolling goes a quarter as far as libinput's (`scroll_factor` 0.25, `17-scroll.diff`), a mouse's wheel the usual distance (`scroll_factor_wheel` 1.0, `26-wheel-scroll.diff`), and two fingers scroll however they are placed, side by side or one above the other (`21-pinch-scroll.diff`). foot gets its own, faster scroll speed (`app_scroll` 1.0, `23-app-scroll.diff`), as a quarter suited Firefox but left the programs in foot crawling. |
| notifications | mako (`~/.config/mako`, started by `dwl-startup`) | Top right, below the bar, in the bar's colours and so the wallpaper's, without a border like the launcher (critical ones have a red one). They go after 5 seconds, or when clicked; critical ones (a low battery) stay until clicked. Without a notification daemon, blueman and others opened a dialog window instead, which stayed until closed by hand. |
| firewall | nftables (`system/etc/wayland-lazy-setup/firewall.nft`) | Nothing on the network can connect to the machine, except LocalSend. One Android phone's mDNS can be let in too, see [Android phone over Wi-Fi](#android-phone-over-wi-fi). To let something else in (a dev server a phone should reach), add its port there and run `install.sh`. Left off if ufw, firewalld or nftables' own service is on. |
| USB sticks | udiskie (`~/.config/udiskie`, started by `dwl-startup`) | A USB stick or SD card mounts itself under `/run/media/$USER` when plugged in, with a notification; one plugged in while the screen is locked waits until it's unlocked. Eject it in Thunar's sidebar before pulling it out; one pulled out without that is unmounted anyway. The Ventoy boot stick's own `VTOYEFI` partition is left alone. |
| floating windows | `src/dwl/patches/19-center.diff` | Dialogs and other floating windows open in the middle of the screen, below the bar, not in its top left corner. |

The blur is cheap: the bar and tiled windows reuse one cached blur of the
wallpaper. Only floating windows, and the screen behind an open rofi, blur
live what's behind them. On a very old
GPU, set `blur_data.num_passes` to 0 in `src/dwl/config.h` to turn blur off
(corners and shadows stay).

## Keys

Super is the Mac's Cmd, and it's where Cmd is: on the laptop's own keyboard left Alt and the Windows key swap places (`system/etc/udev/hwdb.d`), so the key next to the space bar is Super and Alt is the one further out. Alt itself is left to apps: Firefox and LazyVim use Alt shortcuts. Right Alt is still AltGr. USB and Bluetooth keyboards aren't swapped: a Mac one has Cmd there already. On a laptop they also get the US layout, whatever the laptop's own is (`DWL_EXTERNAL_LAYOUT` in `~/.local/bin/dwl-session`, `27-external-layout.diff`).

With a monitor plugged in, workspace 9 (a house on the bar) is the laptop's own screen, which has no bar and no other workspace: Super+9 goes there and Super+Shift+9 sends a window there. The other workspaces and the status are on the monitor, and move back to the laptop when it's unplugged.

| Keys | Action | From |
|---|---|---|
| Super+Return | terminal (foot) | dwmac |
| Super+B | new Firefox window | dwmac (Cmd+B) |
| Super+E | file manager: Thunar | dwmac (Cmd+E opens Finder) |
| Super+Q | close window | dwmac |
| Super+J / K | focus next / previous, wrapping around | dwmac, but wraps |
| Super+H / L | master area −5% / +5% | dwmac |
| Super+Shift+Return | move to master | dwmac |
| Super+Shift+J / K | swap with next / previous (no wrap) | dwmac |
| Super+Shift+H / L | move a floating window left / right 50px | dwmac |
| Super+Shift+− / = | make a floating window narrower / wider by 50px | dwmac |
| Super+1…0 | workspace 1…10 | dwmac |
| Super+Shift+1…0 | send window to workspace 1…10 and follow it | dwmac |
| Super+Space | rofi app launcher (type `firefox`); `note NAME` opens `~/notes/NAME.md`, `qnote` a new `~/quick-notes/dd-mm-yy_hh:mm.md`, each in nvim (`~/.local/bin/launcher`) | added: Spotlight |
| Super+, / . | focus previous / next monitor | added |
| Super+Shift+, / . | send window to previous / next monitor | added |
| Super+Shift+Q | quit dwl (back to the greeter) | added |
| Super+Ctrl+Q | lock the screen (`~/.local/bin/lock`), like Ctrl+Cmd+Q | added |
| Volume / mute / mic-mute / brightness keys | wpctl, brightnessctl | added |
| Print / Shift+Print | screenshot / screenshot of a selection to `~/Pictures`. No Print key: "Screenshot" in rofi (`~/.local/bin/screenshot`) offers an area, the main screen (the external monitor), the side one (the laptop's) or both, and copies the picture to the clipboard too | added: Cmd+Shift+3/4 |
| Ctrl+Alt+F1…F12 | switch virtual terminal | dwl default |
| Super+left / right drag | move / resize a window (it starts floating) | dwl default |

In foot: Shift+PgUp/PgDn scroll, Ctrl+= / Ctrl+− / Ctrl+0 zoom,
Ctrl+Shift+C/V copy/paste, Ctrl+Shift+O picks a URL on screen to open.

## Not carried over

- **X11 programs**: there's no XWayland, so programs that only speak X11 won't start. Everything installed here is native Wayland, Firefox included.
- **Ghostty tabs and splits**: dwl handles windows.
- **The bar on every monitor**: sketchybar shows only on the main display. dwl draws a bar per monitor, and the status text goes on the focused one.
- **Mac-only shell bits**: Homebrew, conda, nvm (node comes from pacman), pnpm, the Android SDK, Flutter's pub cache, pywal.
- **nvim**: the Dart/Flutter, Swift and Quarto parts of the config are kept but nothing for them is installed (no Flutter SDK or Swift toolchain). Two portability tweaks were made, both no-ops on the Mac:
  - `swift.lua` drops `xcrun` off macOS.
  - `flutter.lua` opens foot instead of Ghostty off macOS.

## Wallpaper

At each login the wallpaper is the one the login screen just showed, a
random pick from `~/wallpapers` (`/var/cache/wayland-lazy-setup-greeter/wallpaper`
points to its copy in the cache; the desktop shows the one in `~/wallpapers`). Without a
login screen (the live ISO), it's a random image from `~/wallpapers`. The
installer copies the defaults there from `wallpapers/`, unless the folder
already has images. `wallpaper IMAGE` switches to IMAGE and keeps it at every login; `wallpaper --random` switches to another
random one and goes back to the login screen's at login.
The launcher, the bar and the window borders take their background from it:
ImageMagick picks the wallpaper's darkest colour, pushed dark enough for text,
and writes it to `~/.cache/wayland-lazy-setup/` as `colors.rasi` (rofi reads it
each time it opens) and `dwl-colors` (dwl watches it and recolours the bar and
borders at once, `src/dwl/patches/09-theme.diff`). Text and accents stay
Monokai whatever the wallpaper, as nvim shows it: text `#F8F8F2`, dim text
`#75715E`, and nvim's green `#A6E22E` for the launcher's selected row, the
selected workspace and the focused window's border. `wallpaper --colors` redoes the colours. The status
colours (red when muted or low, the battery's green) stay as they are.

The GTK apps follow too: Thunar and the settings tools. `wallpaper` writes
`gtk.css` there as well, which `~/.config/gtk-3.0/gtk.css` (Thunar, blueman,
nm-connection-editor) and `~/.config/gtk-4.0/gtk.css` (pavucontrol) import, so
they get the same background (85% opaque, blurred behind like foot), with
Monokai text and green selection. New windows get the new colours; open ones
keep theirs until reopened (GTK doesn't reload CSS).

Firefox follows through [Pywalfox](https://github.com/frewacom/pywalfox), without
pywal: `wallpaper` writes the terminal's palette (Monokai on the wallpaper's
background colour) in pywal's format to `~/.cache/wal/colors.json`, and open
windows change at once. `python-pywalfox` comes from `aur-packages.txt`; Firefox
installs the add-on itself, told to by `firefox/policies.json`
(`/etc/firefox/policies/`), so its settings say it's managed by an organisation.
After the first install, restart Firefox and run `wallpaper --colors` once; from
then on it gets the colours by itself.
Don't run `pywalfox install`: it creates `~/.mozilla`, which Firefox prefers to
`~/.config/mozilla`, where the profile is. If the colours stop after a Python
upgrade (3.14 to 3.15), rebuild it: `yay -S --rebuild python-pywalfox`.

Firefox's toolbars are 85% opaque like foot, and dwl blurs the wallpaper behind
them; pages stay opaque. That's `firefox/userChrome.css`, which `install.sh`
links into the profile, with a default preference that has Firefox read it.
Pywalfox only starts about a second after the window opens, so until then Firefox
uses the wallpaper's colours from two files `wallpaper` writes to
`~/.cache/wayland-lazy-setup/`, also linked into the profile: `firefox.css` for
the toolbars and `firefox-content.css` (the profile's `userContent.css`) for the
new tab page. The second also hides the pages' scrollbars. Firefox
makes the profile at its first start, so on a new system start it once and run
`./install.sh` again.

## Colour profile (`machines/`)

Laptop panels with a measured ICC profile get colour management: the
wallpaper and the theme colours are converted to the profile
(`~/.local/bin/wallpaper`), its calibration curves are loaded onto the screen
(`display-gamma.service`, a user unit that runs `src/display-gamma`), and
Firefox colour-manages pages with it. `install.sh` matches the panel by the
model name in its EDID. Now there's one: the ThinkPad T14 Gen 1's BOE
NV140FHM-N48 (see `machines/README.md`). On other machines nothing changes. While a monitor is plugged in, its profile is used instead (`machines/viewsonic-vx3276-qhd`, made from its EDID by `scripts/edid-icc.py`), or sRGB if it has none; restart Firefox after docking for it to notice.

## Android phone over Wi-Fi

`flutter run` finds the phone by itself, without typing its IP address and port:
the phone announces them over mDNS (UDP 5353), and adb, which `dwl-startup`
starts at login, connects to it. The firewall lets mDNS in from that one phone
only, by its MAC address. The address is this machine's own, so it's in a file
in `/etc` and not in the repo; without the file mDNS stays blocked.

1. On the phone, on your Wi-Fi, look up its MAC address in the network's
   details (the randomised one, if that's what it uses there).
2. Let it in, with your phone's address in place of `aa:bb:cc:dd:ee:ff`:

   ```sh
   sudo install -d /etc/wayland-lazy-setup/firewall.d
   echo 'ether saddr aa:bb:cc:dd:ee:ff udp dport 5353 accept comment "mDNS: the Android phone"' |
       sudo tee /etc/wayland-lazy-setup/firewall.d/phone.nft
   sudo systemctl restart wayland-lazy-setup-firewall
   ```

3. Pair it once: Developer options > Wireless debugging > Pair device with
   pairing code, then `adb pair IP:PORT` with the
   address and code it shows.

adb comes from the Android SDK in `~/android/sdk`, which `.zprofile` and `.zshrc`
put on the PATH. If the phone stops
being found: is wireless debugging still on (Android can turn it off after a
reboot or on another Wi-Fi), and is its MAC address still the same (it differs
per Wi-Fi network, and can change when the network is forgotten)? `adb mdns
services` lists what adb hears. A MAC address can be faked, so this keeps other
devices out but isn't a login; the phone itself only accepts paired computers.

## Keeping it in sync

- **nvim**: `home/.config/nvim` is a copy of the Mac's `~/.config/nvim` git repo. To pick up Mac changes, copy them over again, keeping the two tweaks above, or make the Mac config a submodule. After `:Lazy update` on the Mac, copy `lazy-lock.json` too, keeping its `render-markdown.nvim` line unless the Mac has that plugin as well. The next `./install.sh` restores the plugins on this machine to the new commits.
- **dwl**: to move to a newer upstream, change `commit` in `src/dwl/PIN`, check the patches still apply, and re-run. dwl follows `main` rather than a release because `01-scenefx.diff` (blur, corners, shadows) needs it; it moves with Arch's `wlroots0.20` and `scenefx` packages.
- **HiDPI screens**: `wlr-randr --output eDP-1 --scale 1.5` (or similar) for a quick try; to keep it, add a rule for that output to `monrules` in `src/dwl/config.h` and re-run `./install.sh`. foot, rofi and the bar scale with it.

## Layout

```
install.sh                  the only entry point
packages.txt                pacman packages for the desktop
disk-packages.txt           installed systems only: the login screen (greetd, nwg-hello,
                            labwc), archiso for image/build.sh, old leftovers
aur-packages.txt            AUR packages, through yay (not on the live ISO)
build-packages.txt          what building dwl and display-gamma needs
pinned-packages.txt         packages held at an older version (none now; why: CLAUDE.md)
CLAUDE.md                   notes for Claude Code: how to work here, and open problems
src/dwl/                    PIN (upstream url, ref, commit), patches/*.diff, config.h
src/powerlevel10k/PIN       prompt theme, pinned (AUR-only)
src/display-gamma/          loads a panel profile's calibration curves (ours)
machines/                   colour profiles for laptop panels, matched by EDID
home/                       mirrors $HOME: .zprofile, .zshrc, .p10k.zsh,
                            .config/{foot,nvim,rofi,gtk-3.0,gtk-4.0,hyprlock,mako,udiskie},
                            .local/bin/{dwl-session,dwl-status,dwl-startup,wallpaper,
                            lock,settings,displays,wifi,cache-wallpapers,artwork,
                            screenshot},
                            .local/share/applications/{wallpaper-art,screenshot,network.cycles.wdisplays}.desktop
docs/                       the screenshot above
wallpapers/                 the default wallpapers and credits.tsv, copied to ~/wallpapers
splash/                     the disk password screen: plymouth theme, initramfs hook,
                            and what prepares its wallpaper
greeter/                    the login screen: greetd's config, the script it
                            runs (wayland-lazy-setup-greeter), nwg-hello's
                            config, layout and style, labwc's config, the cache
                            directory's tmpfiles.d entry (install.sh, not --live)
firefox/                    policies.json has Firefox install the Pywalfox add-on;
                            userChrome.css makes its toolbars translucent
                            (see Wallpaper)
system/                     mirrors /: mimeapps.list, cache-wallpapers.{path,service},
                            display-gamma.service
                            (etc/systemd/user/), the built-in keyboard's
                            Alt/Super swap (etc/udev/hwdb.d/),
                            the dwl session for the login screen
                            (wayland-sessions/),
                            the Settings entry for rofi (usr/local/share/
                            applications/)
scripts/nvim-bootstrap.lua  headless first run of nvim (used by install.sh)
scripts/add-us-disk-password  once, by hand: the disk password typed on a US keyboard works
                            too, as the disk password screen reads every keyboard as UK
scripts/check               tests without sudo: shellcheck, the patches apply, dwl builds
scripts/audit               root's side of a security check, read-only: (umask 077; sudo scripts/audit > ~/security-audit-root-checks.txt)
scripts/updates             is anything pinned here out of date, or anything installed known to be unsafe?
scripts/shot                a picture of the desktop as the repo has it, off screen
image/build.sh              live ISO (archiso releng + install.sh --root)
image/live-packages.txt     image-only desktop extras (none now)
out/                        built ISOs (git-ignored)
```
