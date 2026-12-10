# ~/.zprofile: login shell. On the Mac this file only runs `brew shellenv`.

# User binaries first (dwl-status, uv tools like jupytext). Set here as well
# as in .zshrc because dwl, and so everything it starts, inherits this
# environment.
typeset -U path PATH
path=("$HOME/.local/bin" $path)
export PATH

# Qt apps (Dolphin, Super+E) take their colours, icons and fonts from
# kdeglobals (/etc/xdg/kdeglobals, from system/; ~/.config/kdeglobals on
# top, where ~/.local/bin/wallpaper puts the wallpaper's colours) through
# the KDE platform theme, as on Plasma. The live image has no Qt apps, so
# there it does nothing.
export QT_QPA_PLATFORMTHEME=kde

# No display manager: logging in on tty1 starts dwl. The live image's tty1
# autologin lands here too. No `exec`, so if dwl can't start on a machine
# you're left at a shell on tty1 to see why.
if [[ -z $WAYLAND_DISPLAY && -z $DISPLAY && $XDG_VTNR == 1 ]]; then
	# selects xdg-desktop-portal-wlr's own wlr-portals.conf (screen sharing)
	export XDG_CURRENT_DESKTOP=wlr
	# No GPU render node (a VM without 3D): render with llvmpipe instead.
	# Slow, but the blur and corners still work.
	nodes=(/dev/dri/renderD*(N))
	if ((!$#nodes)); then
		export WLR_RENDERER_ALLOW_SOFTWARE=1 WLR_NO_HARDWARE_CURSORS=1
	fi
	unset nodes
	# dwl reads the bar's status text from stdin (see dwl-status). Process
	# substitution, not a pipe: zsh would wait for dwl-status to notice
	# dwl is gone, which takes until its next update.
	dwl -s dwl-startup < <(dwl-status)
fi
