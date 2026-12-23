# ~/.zprofile: login shell. On the Mac this file only runs `brew shellenv`.

# User binaries first (dwl-status, uv tools like jupytext). Set here as well
# as in .zshrc because dwl, and so everything it starts, inherits this
# environment.
typeset -U path PATH
path=("$HOME/.local/bin" $path)
# Flutter SDK, where there is one (a git clone, updated with `flutter upgrade`)
[[ -d $HOME/flutter/bin ]] && path=("$HOME/flutter/bin" $path)
# adb, where the Android SDK is
[[ -d $HOME/android/sdk/platform-tools ]] && path=($path "$HOME/android/sdk/platform-tools")
export PATH

# Installed machines log in at the login screen, whose "dwl" session runs
# `zsh -l -c dwl-session`: a login shell, for this file's PATH, but not an
# interactive one, so the block below leaves the starting to it. The live
# image has no login screen: its tty1 autologin lands here, at an
# interactive shell, and this starts dwl (~/.local/bin/dwl-session). No
# `exec`, so if dwl can't start you're left at a shell on tty1 to see why.
if [[ -o interactive && -z $WAYLAND_DISPLAY && -z $DISPLAY && $XDG_VTNR == 1 ]]; then
	dwl-session
fi
