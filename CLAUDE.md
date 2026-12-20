# CLAUDE.md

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
