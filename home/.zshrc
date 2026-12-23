# ~/.zshrc: the Mac's ~/.zshrc, made for Arch.
#
# Same prompt, plugins and vi mode. Differences:
#  - plugins come from pacman packages instead of zplug, so nothing is
#    fetched when a shell starts and it works offline in the live image
#  - powerlevel10k is AUR-only, so install.sh puts a pinned checkout in
#    /usr/local/share/zsh-theme-powerlevel10k
#  - Mac-only parts left out: Homebrew, conda, nvm (node comes from pacman),
#    pnpm, the Android SDK, ~/.pub-cache (Flutter), pywal

# put user-local binaries first
typeset -U path PATH
path=("$HOME/.local/bin" $path)
# Flutter SDK, where there is one (a git clone, updated with `flutter upgrade`)
[[ -d $HOME/flutter/bin ]] && path=("$HOME/flutter/bin" $path)
# adb, where the Android SDK is
[[ -d $HOME/android/sdk/platform-tools ]] && path=($path "$HOME/android/sdk/platform-tools")

# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# History
HISTFILE=$HOME/.histfile
HISTSIZE=1000
SAVEHIST=1000

# Completion (zsh-completions installs into the default fpath)
zstyle :compinstall filename "$HOME/.zshrc"
autoload -Uz compinit
compinit

# === Plugins (zplug on the Mac) ===
# Powerlevel10k theme
[[ -r /usr/local/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme ]] &&
  source /usr/local/share/zsh-theme-powerlevel10k/powerlevel10k.zsh-theme
[[ ! -f $HOME/.p10k.zsh ]] || source $HOME/.p10k.zsh

# Zsh autosuggestions
[[ -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]] &&
  source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh

# Vi mode
bindkey -v
KEYTIMEOUT=30
bindkey -M viins 'jk' vi-cmd-mode

function zle-keymap-select {
  if [[ $KEYMAP == vicmd ]]; then
    echo -ne '\e[1 q'   # block = NORMAL
  else
    echo -ne '\e[5 q'   # beam = INSERT
  fi
}
zle -N zle-keymap-select

# Zsh syntax highlighting: sourced last, as its README asks
[[ -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] &&
  source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
