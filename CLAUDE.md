# CLAUDE.md

## Working here

- `PLAN.md` has what the user decided and why (the dwl patch table, "Already
  answered by me", gotchas): read the parts about what you're changing first,
  and add to them when something is decided. `README.md` is for users.
- Before a commit: `scripts/check` (a few seconds, no sudo): shellcheck, the
  patches apply, dwl and display-gamma build.
- `scripts/updates` (no sudo) says which pinned versions are behind upstream.
- `scripts/audit` shows root's side of the machine's security, read-only. It needs
  sudo, so only the user runs it; its output stays out of the repo.
- For anything you can see: `scripts/shot OUT.png` draws the desktop as the repo
  has it, off screen, and `scripts/shot --firefox OUT.png` Firefox; look at the
  picture before saying it's done. Not in it: hovering, rofi opened with a key,
  real monitors, Pywalfox, the login, lock and disk password screens.
- Only the user runs `install.sh`, also with `--dry-run`, as it uses sudo. It's
  what puts a new dwl, and anything in `system/`, `greeter/` or `splash/`, in
  place; a new dwl then starts with the next login.
- `home/` and `firefox/userChrome.css` are linked into the user's home, so an
  edit there is live at once, or when the program next starts.
- To change how dwl works: `src/dwl/config.h` for settings, else a new patch at
  the end, or the workflow in `PLAN.md` ("Patch workflow") for an older one.
  `src/dwl/patches/*.diff` aren't edited by hand.

## If the user says the external display cut out again

On 17 Dec 2026 the ViewSonic (DP-1, through the dock) went off and came back
just after the disk password. Cause not found, probably the DisplayPort link:
that boot the kernel logged `User-defined mode not supported: "2560x1440": 75`
2 s in, which the five boots before only did at shutdown. dwl and kanshi kept
the mode it was in (75 Hz), so it wasn't patch 30's bug again.

If it happens again:

1. Set up display logging: give the user the exact commands to add
   `drm.debug=0x106 log_buf_len=16M` to `/etc/kernel/cmdline` and run
   `sudo mkinitcpio -P`. Only the user runs anything with sudo. It starts with
   the next boot.
2. Add a section here, "Check the display logs", with the date and what the
   user saw: at the start of the next session, look in `journalctl -k` of the
   boots since (and `~/.local/state/wayland-lazy-setup/dwl.log`) for DP-1's
   link dropping or retraining, hotplugs, or a modeset around the unlock.
3. Once a boot where it cut out has been logged and checked, tell the user
   what it was, delete that section so it isn't checked again, and give
   them the commands to take the two words out of the cmdline again and run
   `sudo mkinitcpio -P`.
