# CLAUDE.md

## libinput is pinned at 1.32.0-2 (since 15 Dec 2026)

`pinned-packages.txt` holds libinput at 1.32.0-2. `install.sh`
(`pin_packages`) installs that build from the Arch Linux Archive and adds
`IgnorePkg = libinput` to `/etc/pacman.conf`, under the marker line
`# wayland-lazy-setup: pinned-packages.txt (see its CLAUDE.md)`.
`image/build.sh` adds the same IgnorePkg to the ISO profile's pacman.conf.

### Why

libinput 1.33.0-1 reached Arch on 15 Dec 2026 and aborts in its touchpad
tap-to-click code:

```
../libinput/src/evdev-mt-touchpad-tap.c:1367: tp_tap_handle_state:
Assertion `tp->tap.nfingers_down <= tp->nfingers_down' failed.
```

libinput runs inside the display server (dwl here, and labwc on the login screen), so the abort takes the
whole session down. Every window closes and you're back at the login screen,
which looks like a reboot. On the ThinkPad it happened three times in the
first few minutes after the upgrade: dwl twice, and the labwc login screen
once. labwc doesn't use this repo's patches, so the bug is in libinput itself.
It never happened with 1.32.0. No upstream report of it had turned up
by 15 Dec 2026. The 2018 reports of the same assertion are about libinput 1.10
and were fixed then.

### Check whether it's fixed: do this first in every session here

1. Look up the version in Arch's repos (no root needed):
   `curl -s https://archlinux.org/packages/extra/x86_64/libinput/json/ | jq -r '.pkgver + "-" + .pkgrel'`
2. If it's still 1.33.0-*, it isn't fixed: leave the pin alone and say
   nothing.
3. If it's newer, look for a fix for this assertion between 1.33.0 and that
   release:
   - commits: `https://gitlab.freedesktop.org/libinput/libinput/-/compare/1.33.0...NEW`
     (anything that touches `evdev-mt-touchpad-tap.c`, tap finger counting,
     or `nfingers_down`)
   - issues: `https://gitlab.freedesktop.org/libinput/libinput/-/issues?search=nfingers_down`
     (also check closed ones)
   - the release announcement on the wayland-devel list
4. **Fixed** (the release carries a fix for this assertion): unpin it.
   - Delete the libinput line from `pinned-packages.txt`, and this section
     from CLAUDE.md. Keep `pin_packages` and the empty list for next time.
   - Update README/PLAN if they mention the pin, then commit.
   - Tell the user to remove the IgnorePkg lines on each machine and upgrade.
     Running `install.sh` removes the marked one; a plain
     `IgnorePkg = libinput` added by hand has to be deleted by hand:
     `sudo sed -i '/^# wayland-lazy-setup: pinned-packages.txt/{N;d}; /^IgnorePkg = libinput$/d' /etc/pacman.conf && sudo pacman -Syu`
   - Then watch for a week or so: `coredumpctl list` should show no SIGABRT
     from dwl or labwc with libinput in its stack trace (`coredumpctl info PID`).
5. **Newer but not clearly fixed:** keep the pin. Tell the user a newer
   libinput is out but nothing shows this crash was fixed, and offer to try
   it: install it, use the touchpad for a while (tapping, two-finger taps,
   scrolling), then check `coredumpctl list`. If it holds up, unpin as in 4.
   If it crashes, keep the pin and note the version here.
