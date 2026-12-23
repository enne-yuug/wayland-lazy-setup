# wayland-lazy-setup – plan

## What this repo is

My "lazy" Wayland desktop as a dotfiles repo: **dwl**, a terminal and a web browser, plus one install script that sets it all up on a fresh machine.

It has two uses:

1. **Everyday use:** run the install script on any Linux box (e.g. the ThinkPad T14 bench PC) to get my dwl setup.
2. **Live test image:** `image/build.sh` builds a live ISO for the Ventoy stick with archiso. The ISO boots refurb laptops (DeSH Lane A/B: ThinkPads, Latitudes, EliteBooks) into this setup so I can test each unit on day-to-day tasks under Wayland.

**No separate image repo** (decided 2026-12-07 in the x11 session). The ISO build lives in this repo under `image/`. ISOs are build output: they live on the USB stick and stay out of git. `install.sh` knows nothing about ISOs; `image/build.sh` drives it in target-root mode.

The sister repo `x11-lazy-setup` (`~/proj/x11-lazy-setup`, finished 2026-12-07) does the same job with dwm on X11. **Copy its structure, install.sh, image build and nvim bootstrap.** Most of this repo is that repo with dwm/st/dmenu swapped for dwl/foot/wmenu. See "Notes from the x11 session" below.

## Target

- **Distro:** Arch Linux, x86_64 (the x11 repo was built for this too).
- **Hardware:** Intel/AMD graphics from Sandy Bridge (X220) onwards. dwl needs working GLES2 acceleration via wlroots. The oldest GM45 machines (X200, T400, Latitude E6400) are not a target here; they use the X11 setup.

## What gets installed

| Part | Choice | Notes |
|---|---|---|
| Compositor | dwl | Built from source with my `config.h` and patches. Pinned to **main** `6aab5b0`, not v0.9: the scenefx patch needs main |
| Effects | scenefx 0.5 (`extra/scenefx`) | Drop-in wlr_scene with blur, rounded corners, shadows. **Required:** rounded corners, transparency and blur on the bar and the terminal |
| wlroots | `wlroots0.20` | What both dwl main and scenefx 0.5 build against |
| Launcher | rofi (Arch package, native Wayland) + Papirus-Dark icons | Replaced wmenu on 2026-12-07: app icons, adi1090x type-1/style-3 layout in the bar's colours (`home/.config/rofi/config.rasi`) |
| Terminal | foot | Native Wayland, light. Set up like Ghostty on the Mac |
| Browser | Firefox | Real browser for realistic day-to-day testing (native Wayland) |
| Boot | systemd-boot with `timeout 0` (no menu; hold Space for it) on installed systems (`install.sh`); the ISO's systemd-boot, syslinux and GRUB menus are off too (`image/build.sh`) | Added 11 Dec 2026 |
| Session start | login screen on tty1 → `~/.local/bin/dwl-session` (installed systems); live image: tty1 autologin → `~/.zprofile` → `dwl-session` | ly added 10 Dec 2026; replaced 13 Dec 2026 by greetd + nwg-hello (GTK3, maintained, takes a custom layout) in labwc, laid out and styled like the lock screen (`greeter/`). Its random wallpaper becomes the desktop's. ReGreet was the other maintained option, but its layout is fixed in code and can't look like the lock screen |
| Lock screen | hyprlock, styled like the login screen (`home/.config/hyprlock`) | Replaced gtklock 16 Dec 2026: it takes a finger or the password at any time, where gtklock with pam_fprintd would need Enter first. It slides up at unlock (`24-lock-slide.diff`) |
| Boot to desktop | disk password on plymouth (`splash/`) → greetd `initial_session` → `dwl`, unlocked; the disk password screen's picture slides up off the desktop | Added 16 Dec 2026, first with the lock screen in between; dropped the same day ("the lock screen is only used when i close the lid or lock the laptop purposefully"), and the disk screen's clock with it; the clock came back later that day. Plymouth has no clock: the initramfs hook sends it the time every second until the root is mounted, then leaves the clock's pictures and their places in `/run/wayland-lazy-setup/clock` for dwl, so the handover still shows no change (the date is a picture per word for the same reason). Without a disk password (no `cryptdevice=`, or a `cryptkey=`, on the kernel command line) dwl still starts locked; keep it that way, and don't combine this with unlocking the disk from the TPM alone. There was about 4 s of black: plymouth quit before greetd, and its picture goes with it. Now plymouth-quit.service runs `wayland-lazy-setup-handover`, which keeps plymouthd alive until dwl's first frame, and that frame is the same picture (`$DWL_COVER`, patch 25). greetd sets the console to text mode before the session, at which the kernel puts the text console on the screen over anything (`FB_ACTIVATE_KD_TEXT`), so fbcon is unbound meanwhile. Tested in QEMU with `LP_NUM_THREADS=0`: llvmpipe's frames otherwise reach the screen half drawn. Plymouth starts the theme with the first screen it finds and adds a second one after, moving the first: the theme lays everything out again then, per screen, side by side (17 Dec 2026; before, docked, the wallpaper was sized for one screen and covered neither). It puts the screens back over each other after every prompt and key, too, so the theme's refresh function moves them apart again before each draw. Plymouth falls back to text if the machine has a serial console (seen in QEMU with `-serial`). The wallpaper reaches the initramfs as a `.cred` file that systemd-stub passes on from `<image>.efi.extra.d/` |
| Wayland tools | wlr-randr, wl-clipboard, grim, slurp, swaybg, xdg-desktop-portal-wlr | wtype dropped: nothing uses it yet |
| XWayland | no | Decided. dwl's default build has none |
| Basics | fonts, audio (pipewire), network (NetworkManager) | Keep minimal |
| Shell / editor | zsh (powerlevel10k), nvim (LazyVim) | Same configs as the Mac, same as the x11 repo |

## Repo layout

Mirrors x11-lazy-setup:

```
wayland-lazy-setup/
├── install.sh          # the only entry point (same interface as x11-lazy-setup)
├── packages.txt        # pacman packages, one per line
├── build-packages.txt  # what building dwl needs (host only in --root mode)
├── src/
│   ├── dwl/            # PIN (url, ref, commit) + patches/*.diff + config.h
│   ├── powerlevel10k/  # PIN only (AUR-only theme, installed from git)
│   └── display-gamma/  # ours: a panel profile's calibration curves onto the screen
├── machines/           # laptop panels' and monitors' ICC profiles, a monitor's mode, matched by EDID (16 Dec 2026)
├── home/               # mirrors $HOME: .zprofile, .zshrc, .p10k.zsh, .config/{nvim,foot}, .local/bin
├── scripts/            # nvim-bootstrap.lua (copy from x11-lazy-setup); check and shot, to test changes
├── image/build.sh      # live ISO: archiso releng + install.sh --root
├── out/                # built ISOs (git-ignored)
└── README.md
```

## install.sh requirements

- **Installs packages** from `packages.txt` with pacman.
- **Builds** dwl from source: fetch a **pinned** version (git tag or commit), check the installed wlroots version matches, apply `config.h` and patches, `make install`.
- **Places configs** from `home/` into the user's home directory.
- **Idempotent:** safe to re-run; skips what's already done.
- **Non-interactive mode** (`--yes`) so it can run unattended.
- **Target-root mode** (e.g. `--root /path/to/airootfs --user live`): install into a chroot or image root for a given user rather than the running system. `image/build.sh` depends on this.
- **Copy vs symlink:** symlink configs on a normal machine (so edits go back to the repo), copy them in target-root mode.
- `--dry-run` to print what it would do.
- Fail loudly on errors (`set -euo pipefail`).

Use the same interface as x11-lazy-setup:

```
./install.sh [--yes] [--dry-run] [--root DIR --user NAME] [--copy]
             [--no-packages] [--no-build] [--no-config] [--no-user-tools]
```

## Not done yet (no home for these at the moment)

- Legacy BIOS boot for Libreboot units (SeaBIOS/GRUB payload, not UEFI). releng's ISO already boots BIOS via syslinux.

## The pressed-in look everywhere (asked for 20 Dec 2026; done, but the login and disk password screens still to be looked at)

The bar's wells (`bar_well*` in `src/dwl/config.h`) and Firefox's tabs and address bar (`firefox/userChrome.css`) look pressed in; these should match:

1. **rofi** (`home/.config/rofi/config.rasi`): done 20 Dec 2026. Its themes have no inner shadows, so the shadow is a `linear-gradient` with many evenly spread colours, clear below the top third. The search field and message boxes are wells, the selected row green and pressed in; the other rows stay plain (the user chose that over a well for every row).
2. **Notifications** (`home/.config/mako/config`): done 20 Dec 2026. mako only does flat colours and borders, so they match the launcher's box instead: no border, except red on critical ones. Background from the wallpaper, through `~/.cache/wayland-lazy-setup/mako` (`wallpaper` writes it and runs `makoctl reload`). mako doesn't start if an included file is missing, so `dwl-startup` makes an empty one first.
3. **Lock screens**: done 20 Dec 2026. The password field lost its outline and has Firefox's shadow and lit edge; the raised disc stays. The lock and disk password screens share `home/.config/hyprlock/panel.svg`; the login screen has the same in `greeter/style.css`. The last two need `install.sh`, and the user to look.

What the user settled on in Firefox: inactive things are dark wells (25% black there) with a shadow from the top edge and only a faint lit edge below (7%); the active one is Monokai green `#A6E22E` at 90% with dark text; no grey boxes or extra borders; text centred. Show pictures before it goes live: `home/` is linked, so work on a copy. `scripts/shot` should do for rofi and mako; the lock and login screens need the user to look.

## Decisions (wayland session, 2026-12-07)

- **Must have:** rounded corners, transparency and blur on the bar and the terminal.
- **Bar shape:** the same as the x11 repo: a full-width strip on the top edge, not a floating pill. **Square corners** (the user asked: "dont round the bar corners"; rounded bottom corners were tried on 11 Dec 2026 and dropped the same day); `bar_corner_radius = 0`.
- **Launcher:** rofi with icons, `-show apps` (~/.local/bin/launcher: drun's list as a script mode, plus `note NAME`, `qnote` (`journal` dropped 16 Dec 2026: journal entries are on paper); was `-show drun` until 2026-12-12) (was wmenu, built from source with a `-H` patch, until 2026-12-07).
- **Windows:** all of them get rounded corners and shadows.
- **XWayland:** no.
- **Network:** NetworkManager (nmtui), as in the x11 repo.
- **dwl patches:** the same set as dwm got, plus scenefx and a launcher-blur one. See "Status" at the end.
- **Status bar:** dwl's own bar (ported `bar` patch) fed by `dwl-status` on stdin, with x11's markup (`^c#rrggbb^`, `^d^`, `^f<px>^`), so `dwm-status` ported almost unchanged.

---

## Notes from the x11 session (read first)

The x11 session took one long conversation, mostly spent working things out. Everything below was settled or checked there; don't redo it.

### Already answered by me: don't ask again

- **Mod key:** Super (stands in for Cmd on the Mac). dwl's default is Alt: set `#define MODKEY WLR_MODIFIER_LOGO`. Alt was tried on 10 Dec 2026 (it sits where Cmd does) and dropped the same day: Firefox (Alt+1…9 tabs, Alt+letter menus) and LazyVim (Alt+J/K move lines) need it. Instead left Alt and left Super swap places on the built-in keyboard, so Super is where Cmd is. Since 16 Dec 2026 udev does it (`system/etc/udev/hwdb.d`, matching `atkbd`), not XKB's `altwin:swap_lalt_lwin`, which swapped them on every keyboard: the one on the desk has a Mac layout.
- **Launcher key:** Super+Space (where Spotlight is).
- **Shell:** zsh, ported from the Mac. Use pacman packages instead of zplug, copy `~/.p10k.zsh`, and drop the Mac-only parts.
- **nvim extras:** the Python REPL stack and pre-installed LSPs. Not the Dart/Flutter, Quarto or Swift toolchains. Since 23 Dec 2026 also render-markdown.nvim (`lua/plugins/markdown.lua`), which the Mac doesn't have: just the plugin, not LazyVim's `lang.markdown` extra, whose linter shows warnings and can change files on save.
- **Programs:** foot, Firefox and a file manager. The file manager is Thunar everywhere, coloured from the wallpaper, translucent with blur (added 9 Dec 2026; Dolphin on disk installs dropped 12 Dec 2026: no KDE libraries, and it couldn't be made translucent). Super+B opens Firefox and Super+E the file manager, the same keys as Cmd+B / Cmd+E in dwmac.
- **Laptop tests:** not in this repo any more. Since 15 Dec 2026 the test tools and scripts (`presale-auto`, `presale-guided`) are in their own plain Arch image, `~/proj/hardware-test-image`; this ISO is only for the final day-to-day check on Lane A machines.
- **The config MUST match my Mac's `~/.config`.** The nvim config is the most important part.
- **Bar look:** like sketchybar. At first **no pill shapes** (the stock dwm look: the selected tag a highlight rectangle the full height of the bar); on 14 Dec 2026 I asked for the Mac's pills back, keeping the pressed-in 3D look (`18-pill.diff`). Only occupied tags (plus the current one) are shown; I didn't object to that.
- **No separate image repo**; ISOs live on the USB stick, out of git.

### Mac sources and what they mean

- **`~/.config/dwmac/dwmac.toml`** (dwmac 0.2.1): the keybinds. The x11 session read dwmac's source for the exact behaviour, so trust this list over the toml comments:
  - **focus** next/prev: through the stack, **no wrap-around** in dwmac. Here it **wraps** (dwl's `focusstack`), changed 10 Dec 2026 at my request.
  - **swap** next/prev: **no wrap**, tiled windows only; focus stays on the moved window.
  - **move-node-to-master:** does nothing when already master.
  - **move left/right** (cmd-shift-h/l): **floating windows only**, 50px steps.
  - **resize smart ±50** (cmd-shift-minus/equal): **floating windows only**, changes the width (minimum 10).
  - **New windows** go to the **bottom** of the stack (attach-below). Moving to a workspace also lands at the bottom.
  - **cmd-shift-N** moves the window to workspace N **and follows it**.
  - **Master area:** mfact 0.70, ±0.05, clamped to 0.05–0.95. One master.
  - **Workspaces:** 10 persistent workspaces, "1".."10".
  - **Gaps and borders:** gaps 15 everywhere; border 5px (JankyBorders); focused border `#28C840`, others `#272822`. Here the focused one is Monokai `#A6E22E` (17 Dec 2026: no point keeping the Mac's colours off a Mac; it was tried on 10 Dec and dropped for not looking like the Mac).
- **Keys** (Super = Cmd):
  - From dwmac:
    - Return: terminal; q: close window
    - j/k: focus next/previous; h/l: mfact −/+
    - Shift+Return: to master; Shift+j/k: swap
    - Shift+h/l: move a floating window; Shift+minus/equal: resize a floating window
    - 1..0: view workspace; Shift+1..0: send window there and follow
  - Additions, all accepted:
    - Space: launcher
    - comma/period: focus monitor; Shift+comma/period: send window to monitor
    - Shift+q: quit
    - media keys: `wpctl set-volume -l 1.0 @DEFAULT_AUDIO_SINK@ 5%+` etc., `brightnessctl -q set 5%±`
    - Print / Shift+Print: screenshot / screenshot of a selection to `~/Pictures` (here `grim` / `grim -g "$(slurp)"`)
  - The full annotated table is in x11-lazy-setup's `src/dwm/config.h` and `README.md`.
- **`~/.config/sketchybar`:** the bar.
  - Size and colour: 32px high (40 since 17 Dec 2026), Monokai background `#272822`, text `#F8F8F2`, GoMono Nerd Font 10pt.
  - Left: workspaces, selected one green `#28C840` with dark text. Here Monokai `#A6E22E` (since 17 Dec 2026) at 90%, as 62% looked desaturated over the dark bar, with dark text too. Only backgrounds follow the wallpaper; text and the other accents (launcher and file manager selection) stay classic Monokai, as nvim shows it, green `#A6E22E` (10 Dec 2026).
- **nvim colour scheme:** load `monokai-pro-classic` by name. Newer monokai-pro.nvim (the pinned commit) makes `:colorscheme monokai-pro` force the `pro` palette and ignore `filter = "classic"`, which looked nothing like the Mac (found 10 Dec 2026).
  - Scale: 1 (1.25 was tried on 10 Dec 2026 and looked bad).
  - Right, left to right: `VOLUME: 40%`, `BATTERY: 80%`, `DATE: Monday 07 December 2026`, `TIME: 14:05`.
  - Colours: volume red `#F92672` when muted ("VOLUME: MUTED"); battery red at ≤20%, yellow `#E6DB74` with " +" on AC; no battery item on a desktop. Each item is padded 13px a side.
  - Updates: volume instantly; the clock on the minute.
- **`~/.config/ghostty/config`:** the terminal. x11's `src/st/config.h` has every value with comments:
  - GoMono Nerd Font 14px (10.5pt)
  - padding x 20, y 10
  - the Monokai 16-colour palette, cursor `#FD971F`
  - scrollback
  - Shift+Enter sends `ESC CR`
  - truecolor
  - background opacity and blur: st couldn't do them; dwl renders translucency, but nothing will do blur
  - Ghostty tabs and splits are not wanted; dwl does windows.
- **`~/.config/nvim`:** a LazyVim git repo; copy it without `.git`. The Mac copy was 5 commits ahead of its origin, so copy from the Mac directory, not GitHub. Make two Linux tweaks, both no-ops on macOS:
  - `lua/plugins/swift.lua`: `cmd = vim.fn.has("mac") == 1 and { "xcrun", "sourcekit-lsp" } or { "sourcekit-lsp" }`
  - `lua/plugins/flutter.lua`: `local term = vim.fn.has("mac") == 1 and "ghostty" or "st"`. **Use `"foot"` here.**
- **`~/.zshrc` + `~/.p10k.zsh`:** take x11's `home/.zshrc` and `home/.p10k.zsh` as they are.
- **Keyboard:** the machine's own layout (`localectl`, `/etc/vconsole.conf`), `gb` if unset; `dwl-session` passes it to xkbcommon as `XKB_DEFAULT_*`. Changed 10 Dec 2026 from a fixed `pl`, which was wrong on the UK ThinkPad.
- **Trackpad:** tap-to-click on (10 Dec 2026; the Mac has it off).
- **Mouse and touchpad:** natural scrolling on touchpads only, flat acceleration for mice, adaptive for TrackPoints; pointer speed `accel_speed` 0.3 for mice and the TrackPoint, `accel_speed_touchpad` 0.8 (`20-touchpad-speed.diff`) except on touchpads in `mac_touchpads`, which get macOS's trackpad curve (`22-mac-accel.diff`), scrolling at a quarter (`scroll_factor` 0.25, `17-scroll.diff`); two fingers scroll however they are placed (`21-pinch-scroll.diff`).
- **Desktop background:** `#1f201b` behind the gaps (nvim's panel colour); dwl's `rootcolor`.

### Copy from x11-lazy-setup

| x11 file | Here |
|---|---|
| `install.sh` | Same flags, user and privilege handling, `--root` mode (pacstrap / DESTDIR / arch-chroot + runuser / copies chowned via the root's passwd), build stamps, dotfile placement with `.bak-<date>` backups, NetworkManager only if nothing else manages the network, user tools. Swap `SUCKLESS="dwm dmenu st"` for dwl; drop st's terminfo bit. foot's terminfo comes from the `foot-terminfo` package. |
| `scripts/nvim-bootstrap.lua` | As is. Must run with `--cmd`, not `-c` (see gotchas). |
| `image/build.sh` | Change the names (`iso_name`, the `X11LAZY_` label, the hostname); the rest applies as is. |
| `home/.zshrc`, `home/.p10k.zsh`, `src/powerlevel10k/PIN` | As is |
| `home/.zprofile` | Swap `startx` for dwl started with the status script on stdin, e.g. `dwl-status \| dwl`. Keep "no exec", so a failed start leaves a shell on tty1. |
| `home/.local/bin/dwm-status` | Keep the battery logic (sums BAT0+BAT1, skips device batteries, AC detection) and the volume logic (wpctl, `pactl subscribe` → instant redraw). Instead of `xsetroot -name`, print one line to stdout per change. Use barcolors markup `^fg(F92672)…^fg()` in place of `^c#…^`/`^d^`; there is no `^f` spacing, so pad with spaces or port `^f`. |
| `packages.txt` | Copy the fonts, audio, network, shell, nvim, Mason and Python REPL sections (all names verified). Replace the X section with the Wayland list below. |
| `.gitignore` | As is (`/out/`, `*.iso`) |
| `README.md` | Same structure: Install, Live ISO, Mac mapping table, Keys, Not carried over, Keeping it in sync, Layout |

### dwl: checked on 2026-12-07

- **Releases:** latest is **v0.9**, commit `98bea2c27f99c549023fb394bfd983a439d8ccb9`; the tag object is `e2e518b`, so pin the peeled commit. It builds against **wlroots 0.20** (`config.mk`: `wlroots-0.20`); Arch has `extra/wlroots0.20` 0.20.2. main is 85 commits ahead of v0.9 and still on wlroots 0.20.
- **Packages in Arch extra:** `wlroots0.20 wmenu foot fcft tllist pixman grim slurp wl-clipboard wlr-randr wtype xdg-desktop-portal-wlr xorg-xwayland libinput wayland-protocols`. `dwl` itself is not packaged (we build it anyway). The bar patch needs `fcft`, `pixman` and `tllist` (build only).
- **dwl-patches** (`https://codeberg.org/dwl/dwl-patches`) are kept against assorted commits on main, not releases. Against v0.9:
  - Apply cleanly: `naturalscrolltrackpad`, `movestack-0.8`, `focusdir-0.9`, `swapandfocusdir`.
  - Don't apply: `attachbottom`, `bar`, `barcolors`, `barpadding`, `hide_vacant_tags`, `gaps`, `warpcursor`, `moveresizekb`.
  - Against main, most of those would need 3-way merges, and `hide_vacant_tags`/`barpadding`/`barcolors` don't apply at all.
  - **Expect to port them by hand.** Do it the way the x11 session did (see the workflow below), using dwl-patches as starting points.
- **Not dwmac behaviour:** dwl-patches' `focusdir`/`swapandfocusdir` move by direction on screen (left/right/up/down). dwmac goes through the stack without wrapping. Port x11's `src/dwm/patches/05-dwmac.diff` (focusdir, swapstack, movefloat, resizefloat, tagview, tomaster) instead.
- **Useful patches:**
  - `hide_vacant_tags`: the "occupied tags only" behaviour.
  - `barcolors`: coloured status text, `^fg(rrggbb)text^fg()` and `^bg(...)`.
  - `bar-notitle`: no window title.
  - `warpcursor`: same as dwm's warp, which only moves the pointer if it isn't already on the window.
  - `naturalscrolltrackpad`: stock `natural_scrolling` also flips mouse wheels.
- **Global input settings:** `accel_profile` applies to every pointer, so flat for mice and adaptive for TrackPoints needs `perinputconfig` (not tested on v0.9) or a small edit in `createpointer()`.
- **Shifted keys:** ~~a shifted binding needs the shifted keysym~~. Obsolete: dwl main matches the unshifted (level 1) keysym too, so Super+Shift+1 is `XKB_KEY_1` and Super+Shift+minus is `XKB_KEY_minus`. Keep dwl's Ctrl+Alt+F1..F12 VT switching.
- **Bar fonts:** the bar uses fcft font strings like `"IntoneMono Nerd Font:size=10"`.
- **Checked in the wayland session:**
  - wmenu has no height option (always font height + 2), so `src/wmenu/patches/01-lineheight.diff` adds `-H`. Colours are `-N/-n/-M/-m/-S/-s` with `RRGGBB[AA]`.
  - foot sets `COLORTERM=truecolor` itself.
  - Portals: `dwl-startup` runs `dbus-update-activation-environment --systemd WAYLAND_DISPLAY XDG_CURRENT_DESKTOP`, and `XDG_CURRENT_DESKTOP=wlr` selects the `wlr-portals.conf` that xdg-desktop-portal-wlr ships.
  - QEMU: scenefx is GLES only (no pixman renderer). With no render node, `~/.zprofile` sets `WLR_RENDERER_ALLOW_SOFTWARE=1` (llvmpipe); scenefx's own EGL code honours it. Not tried in a VM yet.

### Gotchas already solved in x11 (reuse the fixes)

1. **lazy.nvim pins on a fresh install.** lazy.nvim installs in rounds and rewrites `lazy-lock.json` after the first one. Later plugins then come down at upstream HEAD, and in symlink mode that rewrite lands in the repo's lockfile. `scripts/nvim-bootstrap.lua` fixes it:
   - It runs before init.lua (`nvim --headless --cmd 'luafile …'`).
   - It pre-clones lazy.nvim + LazyVim at their pinned commits.
   - It restores to the lockfile and checks every commit.
   - It re-execs a fresh nvim if anything had to move.
   - It also downloads blink.cmp's matcher, the parsers (`TS.install` + `TS.update`) and Mason packages. Tested: all 46 plugins at their pins, lockfile byte-identical.
2. **AUR-only bits:**
   - `zsh-theme-powerlevel10k` → pinned git checkout to `/usr/local/share/zsh-theme-powerlevel10k`, via `git archive`.
   - `jupytext` isn't in the repos → `uv tool install jupytext`.
   - gitstatusd → `$P10K/gitstatus/install` as the user.
   - Apps only on the AUR (claude-code, claude-desktop) → `aur-packages.txt` through yay, which install.sh builds from the AUR when it's missing (16 Dec 2026). Installed systems only: not `--live`, not `--root`.
3. **archiso:**
   - The profile overlay is copied with `--no-preserve=mode`, so executables lose +x. Pre-fill `work/x86_64/airootfs` with `install.sh --root` instead; mkarchiso builds into an existing work dir as it finds it.
   - Delete releng's overlay `etc/passwd`/`etc/shadow`, or they wipe the root's system users.
   - Remove releng's networkd/resolved/iwd units and `etc/resolv.conf` (NetworkManager owns the network).
   - Drop `grml-zsh-config`; autologin `live`; passwordless sudo.
   - All in x11's `image/build.sh`, and its profile edits were tested against the real releng profile.
4. **Arch package API** (`archlinux.org/packages/search/json/?name=…`) rate-limits: sleep 1.5–2s between lookups.
5. **shellcheck** is on the Arch machine (`scripts/check` runs it), not on the Mac. `uvx --from shellcheck-py shellcheck …` works when I ask for it; it gets blocked if run unprompted. Otherwise use `bash -n`.
6. **Testing on the Mac:**
   - install.sh was kept bash-3.2 compatible, so `--dry-run` (both modes) and the real dotfile placement could run against a fake `HOME` and a fake root with a `live` passwd.
   - The C code got a header-only compile check against Arch package headers, extracted with Python 3.14's `compression.zstd`. dwl will be harder: it needs wlroots/wayland headers plus protocol headers generated by `wayland-scanner`. Consider asking for an Arch VM or the bench PC for a real build.
7. **Patch workflow:**
   - Clone upstream into the scratchpad and make a `lazy` branch with one commit per patch.
   - Export with `git format-patch --zero-commit` → `src/dwl/patches/NN-name.diff`.
   - `install.sh` applies them in order with `git apply` and refuses to build if the tag no longer points at the pinned commit.
   - To change an earlier patch: amend that commit, cherry-pick the later ones, and re-export.
   - In zsh, don't put a git command in a variable (`$C=…`); it won't word-split. Use a function.

## Status (updated 2026-12-20)

Everything in the layout above is written. dwl patches (on main `6aab5b0`), one commit each in the scratch clone's `lazy` branch:

| # | Patch | What |
|---|---|---|
| 01 | scenefx | dwl-patches' `scenefx` (Guido Cella), as is: blur, rounded corners, shadows; tiled windows reuse a cached blur of the wallpaper |
| 02 | attachbottom | new windows at the bottom of the stack |
| 03 | gaps | `gappx` between windows and to the screen edges |
| 04 | bar | dwl-patches' `bar` (drwl.h unchanged) ported by hand: occupied tags only, no title/layout, x11's status markup, translucent over the cached blur, optional rounded corners (`bar_corner_radius`, set to 0), status from stdin (last complete line wins) |
| 05 | warp | the pointer follows keyboard focus (not while on the bar) |
| 06 | dwmac | focusdir, swapstack, tomaster, movefloat, resizefloat, tagview; mfact clamped to 5–95% |
| 07 | input | natural scrolling on touchpads only; `accel_profile` for mice, `accel_profile_builtin` for touchpads and TrackPoints (udev `ID_INPUT_POINTINGSTICK`) |
| 08 | layerfx | layer surfaces above windows (rofi) get the bar's blur; the bar's corners if they lie along the bar's edge, else `corner_radius` |
| 09 | theme | the bar's and borders' colours from `~/.cache/wayland-lazy-setup/dwl-colors` (written by `wallpaper`), reread live via inotify |
| 10 | backdrop | added 11 Dec 2026: while a launcher (exclusive-keyboard layer surface on top/overlay, i.e. rofi) is open, the whole monitor behind it, bar included, is blurred live and dimmed (`launcher_backdrop`, `backdrop_dim`) |
| 11 | lone-window | added 11 Dec 2026: the only window in view on a monitor keeps the unfocused border colour when focused |
| 12 | depth | added 11 Dec 2026 ("give the windows and bar some dimension"): light from above; the focused window's shadow is wider, darker and further down than the others' (`shadow_*`, `shadow_*_unfocused`); the bar gets a bevel (`bar_bevel`) and a shadow on the gap below it (`bar_shadow_*`); rofi gets the focused window's shadow |
| 13 | launcher-focus | added 12 Dec 2026: while a layer surface has the keyboard (rofi), the previously focused window shows the unfocused border and shadow (rofi has the green border itself, `config.rasi`); it gets them back when rofi closes |
| 16 | inset | added 13 Dec 2026 (the green active workspace "looks like an overlay over the bar"): its fill drops to 45% and it's pressed into the bar: a shadow down from the bar's top edge and in from its sides, a lit bottom lip (`bar_inset_depth`, `bar_inset_side`, `bar_inset`); an urgent workspace too. Its number is drawn with greyscale antialiasing, as drwl's subpixel path would fade it to the fill's opacity. 14 Dec: still looked like it floated (top shadow swallowed its top edge, hard bottom edge): fill up to 62%, top shadow lighter and shallower (0.30, 4px), and the lit lip replaced by a fade back into the bar's colour over its bottom 9px (`bar_inset_fade`) |
| 17 | scroll | added 14 Dec 2026 (scrolling "way too quick"): `scroll_factor` in `config.h` (0.5) scales every axis event's `delta` and `delta_discrete` in `axisnotify()`, since libinput has no scroll speed setting. Same day: `accel_speed` 0.0 → 0.3, the pointer felt slow. 15 Dec 2026: scrolling still too quick, so `scroll_factor` 0.25; the slow pointer was the touchpad (patch 20) |
| 18 | pill | added 14 Dec 2026 ("i actually prefer the pill shaped workspace indicators i originally had on the mac setup", keeping the 3D look): the active (or urgent) workspace is a pill, `bar_pill_height` 22 high, centred, the number plus `bar_pill_padx` each side wide; `barpill()` replaces `barinset()`, drawing it per pixel from the distance to its edge so 16's shadows follow the curve. Retuned for a pill this small: top shadow 0.45 over 6px, ends 0.15 over 2px, bottom fade 0.50 over 3px (16's 9px fade blurred a 22px pill). Cells are pill-wide plus the margin before them (`TAGW`), for clicks too |
| 19 | center | added 14 Dec 2026 (floating windows "appear in the top left corner, which i dont like": they should be centred): `mapnotify()` centres new floating windows in the monitor's window area, below the bar, once the monitor is known. Same day, outside dwl: mako for notifications (blueman's fallback dialog never went away) and udiskie for automounting USB sticks, both in `dwl-startup` |
| 20 | touchpad-speed | added 15 Dec 2026 (the touchpad "too low" even at 0.3, the TrackPoint "if anything too quick", not to be changed): `accel_speed_touchpad` in `config.h` (0.8) for devices that tap, `accel_speed` (0.3) for the rest |
| 21 | pinch-scroll | added 15 Dec 2026 (two-finger scrolling worked only with the fingers within about 20° of level; "mac does not care how your fingers are oriented"): libinput scrolls at once only when the fingers are within 7mm vertically, otherwise it waits and often calls it a pinch, which dwl dropped. `pinchbegin/update/end()` turn a two-finger pinch into finger scrolling from the centre's movement (accelerated, unlike libinput's own scrolling), locked to one axis unless it starts diagonally, ending with an axis stop. No pinch zoom, which dwl never had |
| 22 | mac-accel | added 16 Dec 2026 (the touchpad "jumpy and janky": "small slow movements move it by too much and large fast movements dont move it enough"; wanted "the default acceleration curve from mac"): touchpads named in `mac_touchpads` (`config.h`: name, units/mm, px per macOS point) get libinput's custom profile with macOS's trackpad curve, 64 points at the default tracking speed (0.6875) as sampled for omarchy PR 19647 from IOHIDFamily's parametric acceleration. libinput's custom curve takes raw device units/ms and returns px/ms (checked in libinput 1.32.0's `evdev-mt-touchpad.c` and `filter-custom.c`), so the step becomes 11 mm/s × units/mm and the output is scaled by px per point. Scrolling keeps the adaptive profile's speed: 0.9 × 0.2968 × (1000/25.4) / units/mm px per unit. The T14's Synaptics TM3471-020: 12 units/mm, panel 309 mm / 1920 px, so 1.24 px per point; 1.7 since the same day ("perfect" curve, but too slow everywhere: first 25% more, then another 10%). Pinch-scroll (21) now goes through the same curve, as gestures use the motion filter. Other devices unchanged |
| 23 | app-scroll | added 16 Dec 2026 (scrolling in foot "extremely slow", normal in Firefox): `app_scroll` in `config.h` gives an app its own `scroll_factor` by app id; foot 1.0 (0.75 was still a bit slow in Claude Code). foot's `multiplier` only counts at the shell (and for its arrow-key scrolling): programs that grab the mouse (Claude Code, nvim) get one wheel click per cell height, so raising it did nothing for them. It's 1.5 now: the shell's speed is the two multiplied, and 1.5 in all (0.75 × 2.0, then 1.0 × 1.5) is "perfect" there |
| 24 | lock-slide | added 16 Dec 2026: `dwl -l` starts locked (for autologin with the lock screen as the login screen); unlocked, the lock screen's last buffer slides up over the desktop (`lock_slide_ms`); Ctrl+Alt+F1 to F12 work while locked. The cover behind a missing locker is not quite black on purpose: scenefx 0.5 skips a pure black rectangle, and a stale blur cache then draws the wallpaper over it |
| 25 | boot-cover | added 16 Dec 2026: `$DWL_COVER` is a directory with the disk password screen's last picture (`background.png`, `front.png`, and `clock`, a list of the time and date's pictures); dwl puts it in the commit that sets the mode, so its first frame isn't black, holds it over the desktop until the wallpaper's layer surface maps (8 s at most), then slides it away with 24's code. Needs libpng. On the T14 the screen still went black for 2.5 s in that commit: wlroots sets the connector's `max bpc` to 8 at every modeset, the kernel starts it at 12, and any change to it forces a full modeset (`drm_atomic_helper_check_modeset`; i915 only skips it for a changed mode). So the first commit keeps the value there is, through dwl's own `drmModeAtomicAddProperty`, as wlroots has no setting for it. To check: `touch ~/.local/state/wayland-lazy-setup/debug`, reboot, and see how long "Modesetting with" takes in `dwl.log` |
| 26 | wheel-scroll | added 16 Dec 2026 (for a mouse at the desk): `scroll_factor` 0.25 was set for the touchpad but slowed mouse wheels too, so they get `scroll_factor_wheel` (1.0) in every app; `app_scroll` is for the rest |
| 27 | external-layout | added 16 Dec 2026 (the desk keyboard is US ANSI, the ThinkPad's UK ISO): keyboards on USB or Bluetooth go in a second keyboard group with the layout in `$DWL_EXTERNAL_LAYOUT` (`us`, set by `dwl-session` on laptops). By bus, not name, as the name differs between cable, receiver and Bluetooth. The disk password screen is before dwl and keeps the machine's layout |
| 28 | home | added 16 Dec 2026 (the status jumped between monitors with the focus; on the Mac workspace 9 was always the laptop's screen): the status stays on the main monitor (the largest, not the built-in one). Docked, the built-in screen (`home_monitors`) shows only workspace 9 (`home_tag`), without a bar, and 9 is a house on the main monitor's bar, always shown and lit when the focus is there. Super+9 goes there, any other number back to the monitor. On docking the other workspaces move to the monitor with their windows; on undocking they come back, on the one last in view. The icon is Adwaita's `go-home-symbolic` (GNOME, LGPL-3.0/CC-BY-SA-3.0) as a 128px PNG, `src/dwl/home.png` |
| 29 | coarse | added 16 Dec 2026 (the bar's text looked unsharp on the 32" 1440p ViewSonic, 93 pixels per inch): on a monitor under `coarse_ppi` (110) the bar uses `coarse_fonts`, 12pt instead of 10, with grey instead of subpixel smoothing, whose colour fringes show at that density. The user picked it from samples on that monitor. The laptop's screen (about 160) keeps the old look |
| 30 | cover-docked | added 17 Dec 2026 (docked, both screens went black just after the disk password; undocked was fine): kanshi's profile, applied 0.1 s after dwl's first frame, sets the mode of every monitor again, and wlroots puts `max bpc` back to 8 with it, so both went off and on (2.7 s in `dwl.log`, between "configuration for profile" and the next line). There's only a profile for docked, hence not undocked. Now 25's kept value stays for good, per connector. The first commit also keeps the mode the kernel set rather than the preferred one, for a `video=` on the kernel command line: the ViewSonic prefers 60 Hz, the profile says 75, and that change alone still blanks it, so `install.sh` (`monitor_mode`) adds `video=DP-1:2560x1440@75` from `machines/viewsonic-vx3276-qhd/mode` |
| 31 | well | added 17 Dec 2026 (the text status looked "completely out of place" beside the pill, "very ipod era apple"; the user picked one long well over a pill per item or only a clock pill): the status lies in one dark well (`bar_well`), drawn by `barpill()`, with icons instead of labels: `^i<name>^` draws `src/dwl/icons/<name>.png` (Adwaita's symbolic icons as 128px PNGs, like the house, same licence), `^b<n>^` a glossy battery (`+` for a bolt). The network's name and the exact volume are no longer shown |
| 32 | recess | added 17 Dec 2026 (the status's well looked "like a floating component" where the active workspace looked recessed, and both looked off-centre): the well was so dark that the shadow in it didn't show, so `bar_well` went from 45% to 20% black, with shadows of its own (`bar_well_inset`, 0.60 at the top). Both pills were 22px and centred all along, but 18's fade over the bottom 3px made them look thinner and too high: a well has no fade, and the bar's edge just below it is lit (`bar_well_lip`). The active workspace's shading stays as 18 had it: the user likes it and doesn't want it changed. Workspaces that aren't active get a well each, as asked. `drwl_text()` now centres on the digits' height: text sat 1px low. Later that day, still too dark and the icons cramped: `bar_well` 8% black (lighter, but never lighter than the bar), every pill 26px high and the bar 36px, then 30px and 40px |
| 33 | vt-repeat | added 20 Dec 2026: upstream's 666a0c4, newer than the pin: a held Ctrl+Alt+F2 kept switching consoles. Drop it when the pin moves past it |

Where it stands (20 Dec 2026): built and in daily use on Arch, on the ThinkPad T14 Gen 1, alone and docked to the ViewSonic. The looks have been tuned there since (the dated rows above).

Checked by `scripts/check`, without sudo: the patches apply to the pinned commit in order, dwl and display-gamma build, shellcheck on the scripts. `scripts/shot` takes a picture of the desktop, or of Firefox with `firefox/userChrome.css`, off screen.

No note here that these were ever checked:
- Performance on Sandy Bridge.
- dwl-status's exit when dwl quits.
- `image/build.sh` and the ISO in QEMU with software rendering.

## Security (20 Dec 2026)

From an audit of the whole setup. Decided by the user then:

- **The lock screen** also comes up when the lid closes while docked (without sleeping) and after 10 minutes idle. That replaces "only when i close the lid or lock the laptop purposefully" (16 Dec). The boot still goes straight to the desktop after the disk password.
- **sudo keeps the fingerprint**, knowing that any program running as the user can ask for it.
- **A firewall**: nothing comes in but LocalSend.
- **mDNS (UDP 5353) comes in from the user's Android phone only** (21 Dec 2026), by its MAC address: `flutter run` should find the phone without typing its IP and port, as the Mac does with the iPhone, "but in a safe way". Not open to every device. The address stays out of the repo, in `/etc/wayland-lazy-setup/firewall.d/phone.nft`, which `firewall.nft` includes. `dwl-startup` starts adb, so it has heard the phone before `flutter run`.

Worth knowing when changing these:

- `lock` must only succeed once the screen is locked, and must try swaylock if hyprlock fails: the laptop goes to sleep after it either way, with the desktop showing on waking if it hadn't. It has `InhibitDelayMaxSec` (10 s) for that. Test it in an off-screen dwl with a fake `hyprlock` that fails, and one that hangs.
- `lock` stops udiskie (SIGSTOP) while locked, only the one of its own session.
- A Wi-Fi network's name is hostile input in `wifi`: connections go by UUID, and names are escaped in rofi's `-mesg`.
- What runs as root doesn't trust files the user or `greeter` can write (`wayland-lazy-setup-splash`).
- archiso's releng starts sshd and cloud-init; `image/build.sh` takes both out.
- `scripts/updates` says when the pinned versions are behind. dwl gets no security fixes otherwise.

## Settings (12 Dec 2026)

The user wanted a graphical settings app ("Settings" with a gear in rofi: Wi-Fi, audio, Bluetooth, cellular). GNOME Settings was tried first and dropped the same day: it pulls in gnome-shell's libraries, which goes against the suckless spirit of the setup, and KDE's System Settings is as heavy (plasma-workspace). Decided: a rofi menu (`~/.local/bin/settings`) of small separate tools, all translucent with blur: Wi-Fi in rofi (`~/.local/bin/wifi`, nmcli), blueman, pavucontrol, nm-connection-editor. In `packages.txt`, so the live ISO has them too.

16 Dec 2026, Displays added: wdisplays arranges the monitors but saves nothing, and kanshi restores them but has no window, so `~/.local/bin/displays` runs the first and, when it's closed, writes what `wlr-randr` reports as a kanshi profile (one per set of monitors, in `~/.local/state/wayland-lazy-setup/displays`). nwg-displays was no use: it only supports sway and Hyprland. The launcher's own "Displays" entry ran wdisplays directly and so saved nothing: `home/.local/share/applications/network.cycles.wdisplays.desktop` replaces it. In wdisplays, pick a mode from the three-dots list: a typed rate that isn't one of the monitor's exactly (75 for 74.932) becomes a made-up CVT mode, which the ViewSonic calls "out of range".

Colour when docked (16 Dec 2026): the user wants the monitor right and the laptop off, so `wallpaper --follow` switches to a plugged-in monitor's profile (`machines/*/monitor`). No measured profile for the ViewSonic VX3276-QHD turned up (Notebookcheck, RTINGS, ViewSonic's site), so its one is made from its EDID. The monitor looked washed out even with the panel's profile, which raises saturation about 20% there: the cause is elsewhere, perhaps its own settings. It was: the monitor was in a Mac colour mode, and looked much better once the user set it to sRGB and raised its sharpness.

Wallpaper sharpness (16 Dec 2026): swaybg's own shrinking from 3840 to 2560 pixels measured about 11% softer than a Lanczos resize (to 1920, about the same), so `wallpaper` gives it a copy at each monitor's exact size, which it shows pixel for pixel.

