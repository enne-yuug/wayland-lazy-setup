# ~/.zprofile: login shell. On the Mac this file only runs `brew shellenv`.

# User binaries first (dwl-status, uv tools like jupytext). Set here as well
# as in .zshrc because dwl, and so everything it starts, inherits this
# environment.
typeset -U path PATH
path=("$HOME/.local/bin" $path)
export PATH

# No display manager: logging in on tty1 starts dwl (~/.local/bin/dwl-session).
# The live image's tty1 autologin lands here too. No `exec`, so if dwl
# can't start on a machine you're left at a shell on tty1 to see why.
if [[ -z $WAYLAND_DISPLAY && -z $DISPLAY && $XDG_VTNR == 1 ]]; then
	dwl-session
fi
