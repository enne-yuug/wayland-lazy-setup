#!/usr/bin/env bash
# wayland-lazy-setup installer: dwl + foot + rofi + Firefox, zsh and nvim,
# set up like the Mac. Arch Linux. Safe to re-run: finished steps are skipped.
#
# ./install.sh --help for usage. Steps, in order:
#   packages    pacman: packages.txt (+ build-packages.txt where we compile,
#               + disk-packages.txt unless --live)
#   aur         yay, then aur-packages.txt (not --live or --root)
#   build       dwl from pinned upstream + src/<name>/patches (+
#               config.h); display-gamma (src/display-gamma);
#               powerlevel10k (AUR-only) from a pinned commit
#   config      home/ into the user's home, wallpapers/ into ~/wallpapers
#               (if it has no images), system/ into /, zsh as login
#               shell, NetworkManager enabled, the login screen and no
#               systemd-boot menu (both unless --live)
#   user-tools  per-user downloads: nvim plugins/parsers/LSPs
#               (scripts/nvim-bootstrap.lua), jupytext, gitstatusd
#
# Written for bash 3.2+ so it can be dry-run anywhere; runs for real on Arch.

set -euo pipefail
shopt -s nullglob

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PREFIX=/usr/local
P10K_DIR=$PREFIX/share/zsh-theme-powerlevel10k
STAMP_DIR=$PREFIX/share/wayland-lazy-setup
SOURCES="dwl"
# What's downloaded at a version someone looked at (scripts/updates says when
# there's a newer one): yay's AUR repository (13.1.0), and jupytext from PyPI
YAY_COMMIT=a856562dc26bb1ea060e167983cd22ca6bcac9ec
JUPYTEXT=1.19.8

# options
ROOT=            # "" = this machine; else a target root (chroot / airootfs)
TARGET_USER=
YES=0
DRY_RUN=0
COPY=0
DO_PACKAGES=1
DO_AUR=1
DO_BUILD=1
DO_CONFIG=1
DO_USER_TOOLS=1
LIVE=0           # 1 = a live image: leave out disk-packages.txt (the login screen)

# resolved later
TARGET_UID='' TARGET_GID='' TARGET_HOME='' TARGET_HOME_IN='' TARGET_SHELL=''
CACHE=${XDG_CACHE_HOME:-$HOME/.cache}/wayland-lazy-setup

# ---------------------------------------------------------------- helpers

if [[ -t 1 ]]; then
	C_STEP=$'\033[1;32m' C_WARN=$'\033[1;33m' C_ERR=$'\033[1;31m' C_DIM=$'\033[2m' C_OFF=$'\033[0m'
else
	C_STEP='' C_WARN='' C_ERR='' C_DIM='' C_OFF=''
fi
step() { printf '%s==>%s %s\n' "$C_STEP" "$C_OFF" "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '%swarning:%s %s\n' "$C_WARN" "$C_OFF" "$*" >&2; }
die() {
	printf '%serror:%s %s\n' "$C_ERR" "$C_OFF" "$*" >&2
	exit 1
}

# run CMD...: run it, or just print it with --dry-run
run() {
	if ((DRY_RUN)); then
		printf '    %s+' "$C_DIM"
		printf ' %q' "$@"
		printf '%s\n' "$C_OFF"
		return 0
	fi
	"$@"
}

as_root() {
	if ((EUID == 0)); then
		run "$@"
	else
		run sudo -- "$@"
	fi
}

# sudo_q CMD...: a read-only look as root, run even with --dry-run
sudo_q() {
	if ((EUID == 0)); then
		"$@"
	else
		sudo -- "$@"
	fi
}

# as_user CMD...: run as the target user, inside the target root in --root mode
as_user() {
	if [[ -n $ROOT ]]; then
		run arch-chroot "$ROOT" runuser -u "$TARGET_USER" -- env -i \
			HOME="$TARGET_HOME_IN" USER="$TARGET_USER" LOGNAME="$TARGET_USER" \
			PATH="$TARGET_HOME_IN/.local/bin:/usr/local/bin:/usr/bin" LANG=C.UTF-8 "$@"
	elif [[ $(id -un) == "$TARGET_USER" ]]; then
		run "$@"
	else
		run runuser -u "$TARGET_USER" -- env HOME="$TARGET_HOME" "$@"
	fi
}

# file operations in the user's home: as the user when we are the user,
# otherwise as root followed by chown_user
as_home() {
	if [[ -z $ROOT && $(id -un) == "$TARGET_USER" ]]; then
		run "$@"
	else
		as_root "$@"
	fi
}

# chown_user [-R] PATH...: hand files we made as root over to the user
chown_user() {
	[[ -n $ROOT || $(id -un) != "$TARGET_USER" ]] || return 0
	local recursive=
	if [[ $1 == -R ]]; then
		recursive=-R
		shift
	fi
	as_root chown -h $recursive "$TARGET_UID:$TARGET_GID" "$@"
}

# read_list FILE: package names, without comments and blank lines
read_list() {
	sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^[[:space:]]*$/d' "$1"
}

# pin_get FILE KEY: value of KEY=value in a src/*/PIN file (never sourced)
pin_get() {
	local v
	v=$(sed -n "s/^$2=//p" "$1" | head -n 1)
	[[ -n $v ]] || die "$1: no $2="
	printf '%s' "$v"
}

# pin_opt FILE KEY: the same, but KEY may be missing
pin_opt() {
	sed -n "s/^$2=//p" "$1" | head -n 1
}

sha256() {
	if command -v sha256sum >/dev/null; then
		sha256sum | cut -d' ' -f1
	else
		shasum -a 256 | cut -d' ' -f1
	fi
}

confirm() {
	((YES || DRY_RUN)) && return 0
	[[ -t 0 ]] || die "not a terminal; pass --yes to run unattended"
	local answer
	read -r -p "$1 [y/N] " answer
	[[ $answer == [yY]* ]]
}

usage() {
	cat <<EOF
Usage: ./install.sh [options]

Sets up dwl, foot, rofi, Firefox, zsh and nvim with the configs in this repo.

Where:
  (default)          this machine, for you (sudo is used for system steps).
                     Configs are symlinked into your home, so edits made
                     there land back in this repo.
  --root DIR         a target root instead, e.g. an image's airootfs. Run as
                     root on an Arch host with arch-install-scripts. Configs
                     are copied. Needs --user.
  --user NAME        whose home to set up (default: you). The user must exist
                     (in DIR/etc/passwd with --root).

Options:
  -y, --yes          don't ask; pacman runs with --noconfirm
  -n, --dry-run      print what would be done, change nothing
      --copy         copy configs instead of symlinking (always with --root)
      --no-packages  skip pacman (an image builder may install packages.txt itself)
      --no-aur       skip the AUR packages (aur-packages.txt, through yay)
      --no-build     skip building dwl and display-gamma and installing
                     powerlevel10k
      --no-config    skip home/, system/, login shell, NetworkManager and the
                     login screen
      --no-user-tools  skip the per-user downloads (nvim plugins, parsers and
                     LSPs, jupytext, gitstatusd)
      --live         for a live image (image/build.sh): leave out
                     disk-packages.txt and the login screen; the image
                     logs in on tty1 by itself
  -h, --help         this help
EOF
}

# ---------------------------------------------------------------- setup

parse_args() {
	while (($#)); do
		case $1 in
		--root)
			[[ $# -ge 2 ]] || die "--root needs a directory"
			ROOT=$2
			shift
			;;
		--root=*) ROOT=${1#*=} ;;
		--user)
			[[ $# -ge 2 ]] || die "--user needs a name"
			TARGET_USER=$2
			shift
			;;
		--user=*) TARGET_USER=${1#*=} ;;
		-y | --yes) YES=1 ;;
		-n | --dry-run) DRY_RUN=1 ;;
		--copy) COPY=1 ;;
		--no-packages) DO_PACKAGES=0 ;;
		--no-aur) DO_AUR=0 ;;
		--no-build) DO_BUILD=0 ;;
		--no-config) DO_CONFIG=0 ;;
		--no-user-tools) DO_USER_TOOLS=0 ;;
		--live) LIVE=1 ;;
		-h | --help)
			usage
			exit 0
			;;
		*) die "unknown option: $1 (see --help)" ;;
		esac
		shift
	done

	if [[ -n $ROOT ]]; then
		ROOT=$(cd "$ROOT" 2>/dev/null && pwd) || die "--root: no such directory"
		[[ $ROOT != / ]] || ROOT=
	fi
	if [[ -n $ROOT ]]; then
		COPY=1 # links would point at this checkout, which the image won't have
		[[ -n $TARGET_USER ]] || die "--root needs --user"
	fi
}

preflight() {
	local tool missing=
	if ! command -v pacman >/dev/null; then
		((DRY_RUN)) || die "this is for Arch Linux (no pacman found)"
		warn "no pacman here; dry run only"
	fi
	if [[ -n $ROOT ]]; then
		if ((EUID != 0)); then
			((DRY_RUN)) || die "--root must run as root"
			warn "--root normally needs root; dry run only"
		fi
		for tool in pacstrap arch-chroot; do
			command -v "$tool" >/dev/null || missing="$missing $tool"
		done
		if [[ -n $missing ]] && ((!DRY_RUN)); then
			die "--root needs arch-install-scripts (missing:$missing)"
		fi
	fi
	if [[ -z $TARGET_USER ]]; then
		if ((EUID == 0)); then
			TARGET_USER=${SUDO_USER:-}
			[[ -n $TARGET_USER && $TARGET_USER != root ]] ||
				die "running as root: say whose desktop this is with --user NAME"
		else
			TARGET_USER=$(id -un)
		fi
	fi
	[[ $TARGET_USER != root ]] || die "refusing to set up a desktop for root"
	if [[ -z $ROOT && $EUID -ne 0 && $TARGET_USER != "$(id -un)" ]]; then
		die "can't set up $TARGET_USER's home as $(id -un); run as $TARGET_USER, or as root with --user"
	fi
}

# resolve_user: uid, gid, home and login shell of TARGET_USER
resolve_user() {
	local entry
	if [[ -n $ROOT ]]; then
		entry=$(awk -F: -v u="$TARGET_USER" '$1 == u { print; exit }' "$ROOT/etc/passwd" 2>/dev/null || true)
	elif command -v getent >/dev/null; then
		entry=$(getent passwd "$TARGET_USER" || true)
	fi
	if [[ -z $entry && -z $ROOT && $TARGET_USER == "$(id -un)" ]]; then
		entry="$TARGET_USER:x:$(id -u):$(id -g)::$HOME:${SHELL:-/bin/sh}" # no getent (not Linux)
	fi
	if [[ -z $entry ]]; then
		local hint="useradd -m -G wheel $TARGET_USER"
		[[ -z $ROOT ]] || hint="useradd -R $ROOT -m -G wheel $TARGET_USER"
		((DRY_RUN)) || die "no user '$TARGET_USER'${ROOT:+ in $ROOT/etc/passwd}; create it first ($hint)"
		warn "no user '$TARGET_USER' yet; dry run assumes /home/$TARGET_USER"
		entry="$TARGET_USER:x:1000:1000::/home/$TARGET_USER:/bin/bash"
	fi
	IFS=: read -r _ _ TARGET_UID TARGET_GID _ TARGET_HOME_IN TARGET_SHELL <<<"$entry"
	if [[ -z $ROOT && $TARGET_USER == "$(id -un)" ]]; then
		TARGET_HOME_IN=$HOME # honour HOME, as every other program does
	fi
	TARGET_HOME=$ROOT$TARGET_HOME_IN
	[[ -d $TARGET_HOME ]] || ((DRY_RUN)) || die "$TARGET_USER's home $TARGET_HOME doesn't exist"
}

# ---------------------------------------------------------------- packages

install_packages() {
	step "Packages"
	local -a pkgs build_pkgs
	local p
	pkgs=()
	build_pkgs=()
	while IFS= read -r p; do pkgs+=("$p"); done < <(read_list "$REPO/packages.txt")
	while IFS= read -r p; do build_pkgs+=("$p"); done < <(read_list "$REPO/build-packages.txt")
	# installed systems only: the login screen
	if ((LIVE)); then
		info "live image: leaving out disk-packages.txt"
	else
		while IFS= read -r p; do pkgs+=("$p"); done < <(read_list "$REPO/disk-packages.txt")
	fi
	local -a noconfirm=()
	((YES)) && noconfirm=(--noconfirm)

	if [[ -z $ROOT ]]; then
		# -Syu: Arch doesn't support partial upgrades, so installing means upgrading
		local -a all=()
		while IFS= read -r p; do all+=("$p"); done < <(printf '%s\n' "${pkgs[@]}" "${build_pkgs[@]}" | awk '!seen[$0]++')
		as_root pacman -Syu --needed ${noconfirm[@]+"${noconfirm[@]}"} "${all[@]}"
	else
		info "build host: ${build_pkgs[*]}"
		as_root pacman -S --needed ${noconfirm[@]+"${noconfirm[@]}"} "${build_pkgs[@]}"
		info "target $ROOT: ${#pkgs[@]} packages"
		# -c host cache, -G/-M keep the target's own keyring/mirrorlist
		as_root pacstrap -c -G -M "$ROOT" --needed "${pkgs[@]}"
	fi
}

# ---------------------------------------------------------------- AUR

# install_aur: aur-packages.txt, through yay, as the user (makepkg won't run
# as root). yay itself comes from the AUR first if it's missing (base-devel
# and go, which it builds with, from pacman). Only on an installed system:
# not in a live image, and not with --root, where the target has no network
# of its own for makepkg; run ./install.sh on the booted system instead.
install_aur() {
	local -a pkgs=() noconfirm=()
	local p dir=$TARGET_HOME/.cache/wayland-lazy-setup/yay # the user's: makepkg runs as them
	while IFS= read -r p; do pkgs+=("$p"); done < <(read_list "$REPO/aur-packages.txt")
	((${#pkgs[@]})) || return 0
	step "AUR: ${pkgs[*]}"
	if ((LIVE)) || [[ -n $ROOT ]]; then
		info "skipped in a live image or with --root; run ./install.sh on the installed system"
		return 0
	fi
	((YES)) && noconfirm=(--noconfirm)
	if ! command -v yay >/dev/null; then
		info "yay (from the AUR)"
		as_root pacman -S --needed ${noconfirm[@]+"${noconfirm[@]}"} base-devel git go
		as_user rm -rf "$dir"
		as_user mkdir -p "$(dirname "$dir")"
		as_user git clone --quiet https://aur.archlinux.org/yay.git "$dir"
		as_user git -C "$dir" -c advice.detachedHead=false checkout --quiet "$YAY_COMMIT"
		as_user sh -c 'cd "$1" && makepkg -si --needed ${2:+--noconfirm}' sh "$dir" "${noconfirm[*]-}"
	fi
	as_user yay -S --needed ${noconfirm[@]+"${noconfirm[@]}"} "${pkgs[@]}"
}

# ---------------------------------------------------------------- pinned packages

# pin_packages: hold each package in pinned-packages.txt ("NAME VERSION") at
# that version, from the Arch Linux Archive, and list it in pacman.conf's
# IgnorePkg so pacman -Syu leaves it there. Why each one is pinned, and when
# to unpin it: CLAUDE.md. Runs after install_packages, which may have just
# installed the repos' newer version. The IgnorePkg line sits under a marker
# line and is rewritten each run, so an empty list takes it away again.
PIN_MARK="# wayland-lazy-setup: pinned-packages.txt (see its CLAUDE.md)"
pin_packages() {
	local conf=$ROOT/etc/pacman.conf name version have
	local -a names=() urls=()
	while read -r name version; do
		[[ -n $version ]] || die "pinned-packages.txt: $name has no version"
		names+=("$name")
		have=$(pacman ${ROOT:+--root "$ROOT"} -Q "$name" 2>/dev/null || true)
		[[ $have == "$name $version" ]] ||
			urls+=("https://archive.archlinux.org/packages/${name:0:1}/$name/$name-$version-x86_64.pkg.tar.zst")
	done < <(read_list "$REPO/pinned-packages.txt")
	step "Pinned packages: ${names[*]:-none}"

	local -a noconfirm=()
	((YES)) && noconfirm=(--noconfirm)
	if ((${#urls[@]} == 0)); then
		info "already at their pinned versions"
	elif [[ -z $ROOT ]]; then
		as_root pacman -U ${noconfirm[@]+"${noconfirm[@]}"} "${urls[@]}"
	else
		as_root arch-chroot "$ROOT" pacman -U ${noconfirm[@]+"${noconfirm[@]}"} "${urls[@]}"
	fi

	as_root sed -i "/^$PIN_MARK\$/{N;d}" "$conf"
	if ((${#names[@]})); then
		as_root sed -i "/^\[options\]\$/a $PIN_MARK\nIgnorePkg = ${names[*]}" "$conf"
	fi
}

# ---------------------------------------------------------------- build

# fetch NAME URL COMMIT [TAG]: a clean checkout of COMMIT in $CACHE/src/NAME
fetch() {
	local name=$1 url=$2 commit=$3 tag=${4:-} dir=$CACHE/src/$1
	if [[ ! -d $dir/.git ]]; then
		run mkdir -p "$CACHE/src"
		run git clone --quiet "$url" "$dir"
	elif ! git -C "$dir" cat-file -e "$commit^{commit}" 2>/dev/null; then
		run git -C "$dir" fetch --quiet --tags origin
	fi
	run git -C "$dir" -c advice.detachedHead=false checkout --quiet --force "$commit"
	run git -C "$dir" clean --quiet -fdx
	if ((!DRY_RUN)); then
		[[ $(git -C "$dir" rev-parse HEAD) == "$commit" ]] || die "$name: checkout isn't $commit"
		if [[ -n $tag && $(git -C "$dir" rev-parse "$tag^{commit}" 2>/dev/null) != "$commit" ]]; then
			die "$name: upstream tag $tag no longer points at $commit; check before trusting it"
		fi
	fi
}

# build_src NAME: dwl from the pinned upstream with our patches and config.h
build_src() {
	local name=$1 src=$REPO/src/$1 dir=$CACHE/src/$1
	local pin=$src/PIN url tag ref commit stamp stampfile patch
	local -a inputs
	url=$(pin_get "$pin" url)
	commit=$(pin_get "$pin" commit)
	tag=$(pin_opt "$pin" tag) # a release, checked against upstream's tag
	ref=$(pin_opt "$pin" ref) # or a branch commit (dwl: main)
	[[ -n $tag || -n $ref ]] || die "$pin: no tag= or ref="

	# everything that decides the binary
	inputs=("$pin" "$src"/patches/*.diff)
	[[ ! -f $src/config.h ]] || inputs+=("$src/config.h")
	[[ ! -f $src/home.png ]] || inputs+=("$src/home.png")
	[[ ! -d $src/icons ]] || inputs+=("$src"/icons/*.png)
	stamp=$(cat "${inputs[@]}" | sha256)
	stampfile=$ROOT$STAMP_DIR/$name.stamp
	if [[ -x $ROOT$PREFIX/bin/$name && -r $stampfile && $(cat "$stampfile") == "$stamp" ]]; then
		info "$name ${tag:-$ref}: up to date"
		return
	fi
	info "$name ${tag:-$ref} ($commit)"

	fetch "$name" "$url" "$commit" "$tag"
	for patch in "$src"/patches/*.diff; do
		info "  patch $(basename "$patch")"
		run git -C "$dir" apply --whitespace=nowarn "$patch"
	done
	[[ ! -f $src/config.h ]] || run cp "$src/config.h" "$dir/config.h"

	case $name in
	dwl)
		# dwl's Makefile adds only -g, so optimise here. The stock commands
		# our key table leaves unbound would each warn as unused, and
		# upstream's strncpy of the layout symbol into ltsymbol[16] warns
		# it could be cut short; ours ("[]=") is 3 characters.
		run make -C "$dir" --no-print-directory -s \
			CFLAGS="-O2 -Wno-unused-function -Wno-stringop-truncation"
		as_root make -C "$dir" --no-print-directory -s PREFIX="$PREFIX" DESTDIR="$ROOT" install
		# the bar's house (home_icon in config.h)
		as_root install -D -m 644 "$src/home.png" "$ROOT$STAMP_DIR/home.png"
		# the status's icons (bar_icons)
		as_root install -D -m 644 -t "$ROOT$STAMP_DIR/icons" "$src"/icons/*.png
		;;

	*) die "build_src: don't know how to build $name" ;;
	esac

	as_root mkdir -p "$ROOT$STAMP_DIR"
	if ((DRY_RUN)); then
		run tee "$stampfile"
	else
		printf '%s\n' "$stamp" | as_root tee "$stampfile" >/dev/null
	fi
}

install_p10k() {
	local pin=$REPO/src/powerlevel10k/PIN url commit dest=$ROOT$P10K_DIR
	local stampfile=$ROOT$STAMP_DIR/powerlevel10k.stamp
	url=$(pin_get "$pin" url)
	commit=$(pin_get "$pin" commit)
	if [[ -r $dest/powerlevel10k.zsh-theme && -r $stampfile && $(cat "$stampfile") == "$commit" ]]; then
		info "powerlevel10k: up to date"
		return
	fi
	info "powerlevel10k ($commit)"
	fetch powerlevel10k "$url" "$commit"
	as_root rm -rf "$dest"
	as_root mkdir -p "$dest" "$ROOT$STAMP_DIR"
	if ((DRY_RUN)); then
		run git -C "$CACHE/src/powerlevel10k" archive "$commit" "|" tar -x -C "$dest"
		run tee "$stampfile"
	else
		git -C "$CACHE/src/powerlevel10k" archive "$commit" | as_root tar -x -C "$dest"
		printf '%s\n' "$commit" | as_root tee "$stampfile" >/dev/null
	fi
}

# build_display_gamma: src/display-gamma (our own, no upstream), which loads
# a panel profile's calibration curves (display-gamma.service), into
# /usr/local/bin. Built in a copy under $CACHE, so the repo stays clean.
build_display_gamma() {
	local src=$REPO/src/display-gamma dir=$CACHE/src/display-gamma
	local stamp stampfile=$ROOT$STAMP_DIR/display-gamma.stamp
	stamp=$(cat "$src"/* | sha256)
	if [[ -x $ROOT$PREFIX/bin/display-gamma && -r $stampfile && $(cat "$stampfile") == "$stamp" ]]; then
		info "display-gamma: up to date"
		return
	fi
	info "display-gamma"
	run rm -rf "$dir"
	run mkdir -p "$dir"
	run cp "$src"/* "$dir/"
	run make -C "$dir" --no-print-directory -s
	as_root make -C "$dir" --no-print-directory -s PREFIX="$PREFIX" DESTDIR="$ROOT" install
	as_root mkdir -p "$ROOT$STAMP_DIR"
	if ((DRY_RUN)); then
		run tee "$stampfile"
	else
		printf '%s\n' "$stamp" | as_root tee "$stampfile" >/dev/null
	fi
}

build_all() {
	step "Build (cache: $CACHE)"
	local name
	for name in $SOURCES; do
		build_src "$name"
	done
	build_display_gamma
	install_p10k
}

# ---------------------------------------------------------------- config

# home_units: what gets linked/copied, relative to home/. Whole directories
# under .config (so new files in ~/.config/nvim end up in the repo), single
# files everywhere else.
home_units() {
	(
		cd "$REPO/home"
		find . -mindepth 1 -maxdepth 1 -type f
		[[ ! -d .config ]] || find .config -mindepth 1 -maxdepth 1
		[[ ! -d .local/bin ]] || find .local/bin -mindepth 1 -maxdepth 1 -type f
		[[ ! -d .local/share/applications ]] ||
			find .local/share/applications -mindepth 1 -maxdepth 1 -type f
	) | sed 's|^\./||' | LC_ALL=C sort
}

# mkdir_home DIR: create DIR (under the home) and parents, owned by the user
mkdir_home() {
	local dir=$1 parts=()
	while [[ ! -d $dir && $dir != "$TARGET_HOME" && $dir == "$TARGET_HOME"/* ]]; do
		parts=("$dir" ${parts[@]+"${parts[@]}"})
		dir=$(dirname "$dir")
	done
	for dir in ${parts[@]+"${parts[@]}"}; do
		as_home mkdir "$dir"
		chown_user "$dir"
	done
}

# backup PATH: move an existing PATH aside. A broken symlink (say into the
# repo's old location, after it was moved) holds nothing: it's just removed
backup() {
	local bak
	if [[ -L $1 && ! -e $1 ]]; then
		info "  remove broken link $1 -> $(readlink "$1")"
		as_home rm "$1"
		return
	fi
	bak="$1.bak-$(date +%Y%m%d-%H%M%S)"
	info "  backup $1 -> $(basename "$bak")"
	as_home mv "$1" "$bak"
}

# place_unit REL: link (or copy) home/REL to ~/REL
place_unit() {
	local rel=$1 src=$REPO/home/$1 dst=$TARGET_HOME/$1
	mkdir_home "$(dirname "$dst")"
	if ((COPY)); then
		if [[ ! -L $dst && -e $dst ]] && diff -r -q -x bookmarks "$src" "$dst" >/dev/null 2>&1; then
			return # same content
		fi
		if [[ -L $dst || -e $dst ]]; then
			if [[ -L $dst && $(readlink "$dst") == "$src" ]]; then
				as_home rm "$dst" # our own link from an earlier symlink install
			else
				backup "$dst"
			fi
		fi
		info "  copy $rel"
		as_home cp -R "$src" "$dst"
		# this machine's own, not in git (.gitignore): the folders Thunar's
		# sidebar has, which are nobody's business on an image
		[[ $rel != .config/gtk-3.0 ]] || as_home rm -f "$dst/bookmarks"
	else
		[[ -L $dst && $(readlink "$dst") == "$src" ]] && return
		if [[ -L $dst || -e $dst ]]; then
			backup "$dst"
		fi
		info "  link $rel"
		as_home ln -s "$src" "$dst"
	fi
	chown_user -R "$dst"
}

place_home() {
	local rel
	info "home: $TARGET_HOME ($( ((COPY)) && echo copies || echo "symlinks into $REPO/home"))"
	while IFS= read -r rel; do
		place_unit "$rel"
	done < <(home_units)
}

# place_wallpapers: the default wallpapers (wallpapers/) go into the user's
# ~/wallpapers, as copies, and only if it has no images yet: any already
# there are the user's choice and are left alone
place_wallpapers() {
	local src dst=$TARGET_HOME/wallpapers
	if [[ -n $(find -L "$dst" -maxdepth 1 -type f \
		\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
		-print -quit 2>/dev/null) ]]; then
		info "wallpapers: $dst already has images; not copying the defaults"
		return
	fi
	info "wallpapers: $dst"
	mkdir_home "$dst"
	for src in "$REPO"/wallpapers/*; do
		info "  $(basename "$src")"
		as_home install -m 644 "$src" "$dst/"
		chown_user "$dst/$(basename "$src")"
	done
}

place_system() {
	local rel src dst
	info "system: ${ROOT:-/}"
	while IFS= read -r rel; do
		src=$REPO/system/$rel dst=$ROOT/$rel
		cmp -s "$src" "$dst" && continue
		info "  $rel"
		as_root install -D -m 644 "$src" "$dst"
	done < <(cd "$REPO/system" && find . -type f | sed 's|^\./||' | LC_ALL=C sort)
	# the built-in keyboard's swapped keys: into udev's compiled database,
	# the one systemd's pacman hook keeps up to date
	dst=$ROOT/etc/udev/hwdb.d/90-wayland-lazy-setup-keyboard.hwdb
	if [[ $dst -nt $ROOT/usr/lib/udev/hwdb.bin ]] || { ((DRY_RUN)) && [[ ! -e $dst ]]; }; then
		info "  udev: the built-in keyboard's Alt and Super swap (from the next boot)"
		as_root systemd-hwdb ${ROOT:+--root="$ROOT"} --usr update
	fi
}

set_shell() {
	local zsh=/usr/bin/zsh
	if [[ $TARGET_SHELL == "$zsh" || $TARGET_SHELL == /bin/zsh ]]; then
		info "login shell: zsh already"
		return
	fi
	info "login shell: $TARGET_SHELL -> $zsh"
	if [[ -n $ROOT ]]; then
		as_root usermod -R "$ROOT" -s "$zsh" "$TARGET_USER"
	else
		as_root chsh -s "$zsh" "$TARGET_USER"
	fi
}

enable_network() {
	local unit=NetworkManager.service other
	if [[ -n $ROOT ]]; then
		as_root systemctl --root="$ROOT" enable "$unit"
		return
	fi
	if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
		info "network: NetworkManager already enabled"
		return
	fi
	# don't fight whatever already runs the network on this machine
	for other in systemd-networkd iwd dhcpcd connman netctl; do
		if systemctl is-enabled --quiet "$other" 2>/dev/null; then
			warn "$other is enabled here, so NetworkManager is left off; switch by hand if you want it"
			return
		fi
	done
	info "network: enabling NetworkManager"
	as_root systemctl enable --now "$unit"
}

# setup_firewall: nothing can connect to this machine from the network, except
# to LocalSend (system/etc/wayland-lazy-setup/firewall.nft, which place_system
# has put in /etc). Left off where another firewall is on already.
setup_firewall() {
	local unit=wayland-lazy-setup-firewall.service other
	if [[ -n $ROOT ]]; then
		as_root systemctl --root="$ROOT" enable "$unit"
		return
	fi
	for other in ufw firewalld nftables iptables; do
		if systemctl is-enabled --quiet "$other.service" 2>/dev/null; then
			info "firewall: $other is on here, so ours is left off"
			return
		fi
	done
	info "firewall: nothing comes in but LocalSend"
	as_root systemctl daemon-reload
	systemctl is-enabled --quiet "$unit" 2>/dev/null || as_root systemctl enable --quiet "$unit"
	as_root systemctl restart "$unit" || warn "the firewall didn't load: systemctl status $unit"
}

# setup_greeter: the login screen on tty1, in place of tty1's login prompt.
# At boot greetd skips it and starts the target user's desktop: the disk
# password was the login, or without one it starts at the lock screen
# (greeter/greetd.toml, dwl-session). The login screen comes up after logging
# out. It's
# made to look like the lock screen: greetd runs nwg-hello in labwc
# (greeter/: wayland-lazy-setup-greeter, its layout, style and configs) over
# a random wallpaper, which the desktop then keeps (~/.local/bin/wallpaper).
# Its wallpapers are the user's ~/wallpapers, copied with their blurred
# backgrounds made ahead into /usr/local/share/backgrounds/wayland-lazy-setup
# (the user's, so ~/.local/bin/cache-wallpapers can keep it up to date),
# where the "greeter" user can read them; cache-wallpapers.path
# (system/etc/systemd/user) runs it whenever ~/wallpapers changes. Not in the live image, which keeps its tty1 autologin
# (image/build.sh). A machine set up with ly before moves from it to greetd;
# the ly package stays installed, unused.
setup_greeter() {
	local mode rel dst src unit tmp
	if ((LIVE)); then
		info "greeter: none in a live image (tty1 autologin)"
		return
	fi
	if [[ ! -f $ROOT/usr/lib/systemd/system/greetd.service ]] && ((!DRY_RUN)); then
		warn "greetd isn't installed (disk-packages.txt), so no login screen"
		return
	fi
	info "greeter: greetd + nwg-hello on tty1"
	# greetd.toml: who it logs in at boot
	tmp=$(mktemp)
	sed "s/@user@/$TARGET_USER/" "$REPO/greeter/greetd.toml" >"$tmp"
	if ! cmp -s "$tmp" "$ROOT/etc/greetd/config.toml"; then
		info "  /etc/greetd/config.toml (at boot: straight to $TARGET_USER's desktop)"
		as_root install -D -m 644 "$tmp" "$ROOT/etc/greetd/config.toml"
	fi
	rm -f "$tmp"
	while read -r mode rel dst; do
		src=$REPO/greeter/$rel
		cmp -s "$src" "$ROOT$dst" && continue
		info "  $dst"
		as_root install -D -m "$mode" "$src" "$ROOT$dst"
	done <<'EOF'
755 wayland-lazy-setup-greeter /usr/local/bin/wayland-lazy-setup-greeter
644 nwg-hello.json             /etc/nwg-hello/nwg-hello.json
644 layout.ui                  /etc/nwg-hello/wayland-lazy-setup.ui
644 style.css                  /etc/nwg-hello/wayland-lazy-setup.css
644 labwc/rc.xml               /etc/nwg-hello/labwc/rc.xml
644 tmpfiles.conf              /etc/tmpfiles.d/wayland-lazy-setup-greeter.conf
EOF
	dst=/usr/local/share/backgrounds/wayland-lazy-setup
	info "  $dst: ~/wallpapers with their blurred backgrounds (cache-wallpapers)"
	as_root install -d -o "$TARGET_UID" -g "$TARGET_GID" -m 755 "$ROOT$dst"
	as_user "$TARGET_HOME_IN/.local/bin/cache-wallpapers"
	# kept up to date from now on, for every user with ~/wallpapers
	as_root systemctl ${ROOT:+--root="$ROOT"} --global enable cache-wallpapers.path cache-wallpapers.service
	if [[ -z $ROOT && $(id -un) == "$TARGET_USER" ]]; then
		# and in this session already (best effort: there may be none)
		run systemctl --user daemon-reload 2>/dev/null &&
			run systemctl --user start cache-wallpapers.path 2>/dev/null || true
	fi
	if [[ -n $ROOT ]]; then
		# its cache directory is made at boot (tmpfiles.d)
		as_root systemctl --root="$ROOT" disable getty@tty1.service
		as_root systemctl --root="$ROOT" enable greetd.service
		return
	fi
	as_root systemd-tmpfiles --create /etc/tmpfiles.d/wayland-lazy-setup-greeter.conf
	systemctl is-enabled --quiet greetd.service 2>/dev/null && return
	# no --now: that would end the session running on tty1, maybe this one.
	# Off with ly (a machine set up before greetd), or both would take tty1
	for unit in ly@tty1.service ly.service; do
		if systemctl is-enabled --quiet "$unit" 2>/dev/null; then
			as_root systemctl disable "$unit"
		fi
	done
	if systemctl is-enabled --quiet getty@tty1.service 2>/dev/null; then
		as_root systemctl disable getty@tty1.service
	fi
	as_root systemctl enable greetd.service
	info "  greetd takes over tty1 at the next boot"
}

# setup_panel_profile: colour management for a built-in panel that has a
# measured profile in machines/ (see machines/README.md), matched by the
# model name in its EDID. The profile goes to /usr/local/share/color/icc,
# ~/.local/share/icc/display.icc links to it (~/.local/bin/wallpaper and
# display-gamma.service read it), and Firefox gets it as a default pref.
# display-gamma.service is enabled for every user either way: it doesn't
# start without display.icc. Not for a live image, which may boot anywhere.
setup_panel_profile() {
	local dir model edid icm name dst link ff
	as_root systemctl ${ROOT:+--root="$ROOT"} --global enable display-gamma.service
	if ((LIVE)); then
		info "panel profile: none in a live image"
		return
	fi
	# monitors' profiles: all of them, as one may be plugged in at any time;
	# ~/.local/bin/wallpaper picks by the model name in its EDID
	for dir in "$REPO"/machines/*/; do
		[[ -r $dir/monitor ]] || continue
		icm=$(find "$dir" -maxdepth 1 -type f -iname '*.ic[cm]' -print -quit)
		[[ -n $icm ]] || continue
		dst=/usr/local/share/color/icc/monitors/$(head -n 1 "$dir/monitor").icm
		info "monitor profile: $dst"
		cmp -s "$icm" "$ROOT$dst" || as_root install -D -m 644 "$icm" "$ROOT$dst"
	done
	for dir in "$REPO"/machines/*/; do
		[[ -r $dir/panel ]] || continue
		model=$(head -n 1 "$dir/panel")
		for edid in /sys/class/drm/*-eDP-*/edid; do
			grep -a -q -F -- "$model" "$edid" 2>/dev/null || continue
			icm=$(find "$dir" -maxdepth 1 -type f -iname '*.ic[cm]' -print -quit)
			[[ -n $icm ]] || continue
			name=$(basename "$icm")
			dst=/usr/local/share/color/icc/$name
			info "panel profile: $model ($(basename "$dir")) -> $dst"
			cmp -s "$icm" "$ROOT$dst" || as_root install -D -m 644 "$icm" "$ROOT$dst"
			link=$TARGET_HOME/.local/share/icc/display.icc
			mkdir_home "$(dirname "$link")"
			if [[ ! -L $link || $(readlink "$link") != "$dst" ]]; then
				if [[ -e $link && ! -L $link ]]; then backup "$link"; fi
				as_home ln -sfn "$dst" "$link"
				chown_user "$link"
			fi
			# the one in use, which `wallpaper` switches to a plugged-in
			# monitor's; Firefox reads it as it starts
			if [[ ! -e ${link%/*}/current.icc ]]; then
				as_home ln -sfn "$dst" "${link%/*}/current.icc"
				chown_user "${link%/*}/current.icc"
			fi
			ff=$ROOT/usr/lib/firefox/browser/defaults/preferences
			if [[ -d $ff ]] || ((DRY_RUN)); then
				info "  Firefox: colour-managed with it"
				if ((DRY_RUN)); then
					run tee "$ff/wayland-lazy-setup-icc.js"
				else
					printf '%s\n' \
						'// wayland-lazy-setup (install.sh setup_panel_profile): colour-manage' \
						"// everything with the profile of the screen in use (~/.local/bin/wallpaper)." \
						'pref("gfx.color_management.mode", 1);' \
						"pref(\"gfx.color_management.display_profile\", \"$TARGET_HOME_IN/.local/share/icc/current.icc\");" \
						'pref("gfx.color_management.enablev4", false);' |
						as_root tee "$ff/wayland-lazy-setup-icc.js" >/dev/null
				fi
			fi
			return
		done
	done
	info "panel profile: none for this machine's built-in screen (machines/)"
}

# setup_firefox_theme: Firefox in the bar's and terminal's colours, through the
# Pywalfox add-on, which Firefox installs itself from addons.mozilla.org as
# this policy says (it can be disabled there). Only with python-pywalfox
# (aur-packages.txt), which hands it the colours ~/.local/bin/wallpaper writes:
# without that the add-on only shows an error. Never `pywalfox install`: it
# makes ~/.mozilla, which Firefox prefers to ~/.config/mozilla, where the
# profile is; the package has its own manifest in /usr/lib/mozilla.
setup_firefox_theme() {
	local src=$REPO/firefox/policies.json dst=$ROOT/etc/firefox/policies/policies.json
	if [[ ! -e $ROOT/usr/lib/mozilla/native-messaging-hosts/pywalfox.json ]]; then
		info "Firefox theme: skipped, python-pywalfox isn't installed (aur-packages.txt)"
		return
	fi
	cmp -s "$src" "$dst" && return
	if [[ -e $dst ]]; then
		warn "$dst has other policies; add firefox/policies.json's to it for the Firefox theme"
		return
	fi
	info "Firefox theme: restart Firefox for the Pywalfox add-on, then run wallpaper --colors once"
	as_root install -D -m 644 "$src" "$dst"
}

# setup_firefox_glass: Firefox's toolbars translucent like the terminal, and no
# scrollbar on pages: firefox/userChrome.css and the files wallpaper writes, linked (or copied) into the profile Firefox starts
# with, and a default pref that has Firefox read it (the profile's own user.js
# is left alone). Firefox makes the profile at its first start, so on a new
# system run this again after that.
setup_firefox_glass() {
	local dir profile="" css copy src dst
	local ff=$ROOT/usr/lib/firefox/browser/defaults/preferences
	local js=$ff/wayland-lazy-setup-chrome.js
	local pref='pref("toolkit.legacyUserProfileCustomizations.stylesheets", true);'
	if [[ -d $ff ]] && ! grep -qsF "$pref" "$js"; then
		if ((DRY_RUN)); then
			run tee "$js"
		else
			printf '%s\n' \
				"// wayland-lazy-setup (install.sh setup_firefox_glass): read the profile's" \
				'// chrome/userChrome.css and userContent.css.' \
				"$pref" | as_root tee "$js" >/dev/null
		fi
	fi
	for dir in "$TARGET_HOME/.mozilla/firefox" "$TARGET_HOME/.config/mozilla/firefox"; do
		[[ -r $dir/installs.ini ]] || continue
		profile=$(sed -n 's/^Default=//p' "$dir/installs.ini" | head -n 1)
		[[ -z $profile || ! -d $dir/$profile ]] || break
		profile=""
	done
	if [[ -z $profile ]]; then
		info "Firefox styles: no profile yet; start Firefox once, then run ./install.sh again"
		return
	fi
	# userChrome.css from here; what ~/.local/bin/wallpaper writes (the colours it
	# imports, and userContent.css) always as links
	for css in userChrome.css wallpaper-colors.css userContent.css; do
		dst=$dir/$profile/chrome/$css
		copy=0
		case $css in
		userChrome.css) src=$REPO/firefox/$css copy=$COPY ;;
		wallpaper-colors.css) src=$TARGET_HOME/.cache/wayland-lazy-setup/firefox.css ;;
		userContent.css) src=$TARGET_HOME/.cache/wayland-lazy-setup/firefox-content.css ;;
		esac
		if ((copy)); then
			[[ ! -L $dst ]] && cmp -s "$src" "$dst" && continue
		else
			[[ -L $dst && $(readlink "$dst") == "$src" ]] && continue
		fi
		info "Firefox styles: $css, from Firefox's next start"
		mkdir_home "$(dirname "$dst")"
		if [[ -L $dst || -e $dst ]]; then backup "$dst"; fi
		if ((copy)); then
			as_home install -m 644 "$src" "$dst"
		else
			as_home ln -s "$src" "$dst"
		fi
		chown_user "$dst"
	done
}

# enable_settings_services: what the settings tools (~/.local/bin/settings,
# packages.txt) drive: Bluetooth (blueman) and mobile broadband
# (ModemManager, for NetworkManager). In a live image too. Also the SSD's
# weekly TRIM (fstrim.timer) and the clock kept in sync over the network
# (systemd-timesyncd).
enable_settings_services() {
	local unit
	for unit in bluetooth.service ModemManager.service fstrim.timer systemd-timesyncd.service; do
		if [[ ! -e $ROOT/usr/lib/systemd/system/$unit ]] && ((!DRY_RUN)); then
			warn "$unit isn't installed (packages.txt), so it's left off"
			continue
		fi
		if [[ -n $ROOT ]]; then
			as_root systemctl --root="$ROOT" enable "$unit"
		elif ! systemctl is-enabled --quiet "$unit" 2>/dev/null; then
			info "settings: enabling $unit"
			as_root systemctl enable --now "$unit"
		fi
	done
}

# setup_sudo_fingerprint: sudo takes a finger on the reader (fprintd) as well
# as the password: one line at the top of /etc/pam.d/sudo, under a marker.
# PAM asks one after the other, so sudo waits for a finger first, and for the
# password after 3 failed scans or 15 seconds. A line from an earlier run (under
# the marker) is brought up to date; one added by hand is left alone.
# Straight to the password without a reader, with no finger enrolled, or
# over SSH. The "-" skips the line if fprintd is ever removed, so sudo can't
# break. Not for a live image, whose sudo asks for nothing.
setup_sudo_fingerprint() {
	local conf=$ROOT/etc/pam.d/sudo mark="# wayland-lazy-setup: fingerprint (install.sh setup_sudo_fingerprint)"
	local line="-auth sufficient pam_fprintd.so max-tries=3 timeout=15"
	((LIVE)) && return 0
	if [[ ! -f $conf ]]; then
		((DRY_RUN)) || warn "no $conf, so no fingerprint for sudo"
		return 0
	fi
	grep -qxF -e "$line" "$conf" && return 0
	if grep -qxF "$mark" "$conf"; then
		info "sudo: updating the fingerprint line ($conf)"
		as_root sed -i "\\|^$mark\$|{n;s|^-auth .*pam_fprintd\.so.*|$line|}" "$conf"
		return 0
	fi
	grep -q 'pam_fprintd\.so' "$conf" && return 0
	info "sudo: fingerprint or password ($conf)"
	# before the first auth line
	as_root sed -i "0,/^-\?auth[[:space:]]/s//$mark\n$line\n&/" "$conf"
}

# skip_boot_menu: systemd-boot starts its default entry straight away,
# without showing its menu ("timeout 0"; hold Space while it starts to get
# the menu back). Only where systemd-boot is the boot loader: GRUB and the
# rest are left alone. Not for a live image: image/build.sh turns its boot
# menus off itself. The ESP isn't readable without root, hence the sudo
# even to look.
skip_boot_menu() {
	local esp conf
	((LIVE)) && return 0
	if ! esp=$(bootctl ${ROOT:+--root="$ROOT"} --print-esp-path 2>/dev/null); then
		info "boot menu: no EFI system partition found, left alone"
		return 0
	fi
	conf=$esp/loader/loader.conf
	if ! sudo_q test -d "$esp/loader"; then
		info "boot menu: not systemd-boot ($esp has no loader/), left alone"
		return 0
	fi
	if sudo_q test -f "$conf" && [[ $(sudo_q grep -E '^[[:space:]]*timeout[[:space:]]' "$conf") == "timeout 0" ]]; then
		return 0
	fi
	info "boot menu: systemd-boot, timeout 0 ($conf)"
	# drop every timeout line (commented-out ones stay), then add ours
	as_root sh -c 'touch "$1" && sed -i "/^[[:space:]]*timeout[[:space:]]/d" "$1" && echo "timeout 0" >>"$1"' sh "$conf"
}

# monitor_mode CMDLINE: a plugged-in monitor whose folder in machines/ has a
# "mode" starts in it (video=PORT:MODE on the kernel command line), as changing
# it once the desktop is up blanks the monitor. The kernel goes by port, not by
# monitor, so this is only for the port it's on now; moved to another, the
# old one's goes. A video= for that port with anything else in it is left alone.
# Returns 0 if the file was changed.
monitor_mode() {
	local cmdline=$1 dir model mode edid port status=1
	for dir in "$REPO"/machines/*/; do
		[[ -r $dir/monitor && -r $dir/mode ]] || continue
		model=$(head -n 1 "$dir/monitor")
		mode=$(head -n 1 "$dir/mode")
		if [[ ! $mode =~ ^[0-9]+x[0-9]+@[0-9]+$ ]]; then
			warn "$dir/mode: not WIDTHxHEIGHT@HZ: $mode"
			continue
		fi
		for edid in "${DRM_DIR:-/sys/class/drm}"/card*-*/edid; do # override for testing
			grep -a -q -F -- "$model" "$edid" 2>/dev/null || continue
			grep -qxF "${mode%@*}" "${edid%/*}/modes" || continue
			port=$(basename "${edid%/*}")
			port=${port#card*-}
			grep -Eq "(^| )video=$port:" "$cmdline" && break
			info "  $cmdline: video=$port:$mode ($model)"
			as_root sed -i -E -e "1s/(^| )video=[^ :]+:$mode( |\$)/\2/" \
				-e "1s/[[:space:]]*\$/ video=$port:$mode/" "$cmdline"
			status=0
			break
		done
	done
	return "$status"
}

# setup_splash: the disk password screen (splash/): plymouth, with a theme
# that looks like the lock screen, asks for the LUKS password instead of the
# text console, and its picture stays up until the desktop is there
# (wayland-lazy-setup-handover). Only where archinstall set up LUKS with mkinitcpio's busybox
# "encrypt" hook and a unified kernel image; anything else is left alone.
#
# This changes how the machine boots, so the way it booted before stays as a
# second entry in systemd-boot's menu (hold Space while it starts): the
# preset's "fallback" image, built without plymouth, which asks on the text
# console. If building fails, the old image and settings are put back.
setup_splash() {
	local conf=/etc/mkinitcpio.conf cmdline=/etc/kernel/cmdline
	local theme=/usr/share/plymouth/themes/wayland-lazy-setup
	local skip="-S plymouth,wayland-lazy-setup-splash"
	local mode rel dst src preset uki fb esp loader keep unit word changed=0 ukis=
	local -a presets=()
	if ((LIVE)) || [[ -n $ROOT ]]; then
		info "disk password screen: only on an installed, running system"
		return 0
	fi
	if ! grep -Eq '^HOOKS=.*[( ]encrypt[ )]' "$conf" 2>/dev/null; then
		info "disk password screen: no encrypt hook in $conf, left alone"
		return 0
	fi
	for preset in /etc/mkinitcpio.d/*.preset; do
		uki=$(sed -n 's/^default_uki="\(.*\)"$/\1/p' "$preset")
		[[ -n $uki ]] || continue
		presets+=("$preset")
		ukis="$ukis $uki"
	done
	if ((${#presets[@]} == 0)) || [[ ! -s $cmdline ]]; then
		info "disk password screen: the kernel isn't a unified image here, left alone"
		return 0
	fi
	if ! command -v plymouth >/dev/null && ((!DRY_RUN)); then
		warn "plymouth isn't installed (disk-packages.txt), so the disk password screen stays text"
		return 0
	fi
	esp=$(bootctl --print-esp-path 2>/dev/null) || esp=
	loader=$esp/loader/loader.conf
	if [[ -z $esp ]] || ! sudo_q test -f "$loader"; then
		info "disk password screen: not systemd-boot, left alone"
		return 0
	fi
	info "disk password screen: plymouth, like the lock screen"

	while read -r mode rel dst; do
		src=$REPO/splash/$rel
		[[ $rel != panel.svg ]] || src=$REPO/home/.config/hyprlock/panel.svg
		cmp -s "$src" "$dst" && continue
		info "  $dst"
		as_root install -D -m "$mode" "$src" "$dst"
		changed=1
	done <<EOF
644 wayland-lazy-setup.plymouth      $theme/wayland-lazy-setup.plymouth
644 wayland-lazy-setup.script        $theme/wayland-lazy-setup.script
644 panel.svg                        /usr/local/share/wayland-lazy-setup/splash/panel.svg
755 wayland-lazy-setup-splash        /usr/local/bin/wayland-lazy-setup-splash
644 plymouthd.conf                   /etc/plymouth/plymouthd.conf
644 initcpio-install                 /etc/initcpio/install/wayland-lazy-setup-splash
644 initcpio-hook                    /etc/initcpio/hooks/wayland-lazy-setup-splash
755 wayland-lazy-setup-handover      /usr/local/bin/wayland-lazy-setup-handover
644 plymouth-start.conf              /etc/systemd/system/plymouth-start.service.d/wayland-lazy-setup.conf
644 plymouth-quit.conf               /etc/systemd/system/plymouth-quit.service.d/wayland-lazy-setup.conf
644 plymouth-quit-wait.conf          /etc/systemd/system/plymouth-quit-wait.service.d/wayland-lazy-setup.conf
644 wayland-lazy-setup-splash.service  /etc/systemd/system/wayland-lazy-setup-splash.service
644 wayland-lazy-setup-splash.timer    /etc/systemd/system/wayland-lazy-setup-splash.timer
644 wayland-lazy-setup-splash.path     /etc/systemd/system/wayland-lazy-setup-splash.path
EOF
	if ((changed)) || [[ ! -s $theme/wallpaper ]]; then
		as_root /usr/local/bin/wayland-lazy-setup-splash theme
		changed=1
	fi
	as_root install -d -m 755 /etc/wayland-lazy-setup
	if [[ $(cat /etc/wayland-lazy-setup/splash.conf 2>/dev/null) != "UKIS=\"${ukis# }\"" ]]; then
		as_root sh -c 'printf "UKIS=\"%s\"\n" "$1" >/etc/wayland-lazy-setup/splash.conf' sh "${ukis# }"
	fi

	# the old way to boot, as a menu entry of its own: today's image, until
	# mkinitcpio builds a fresh one with every kernel. The menu's default is
	# named first, or systemd-boot might pick the new entry
	word=$(basename "${ukis##* }")
	if ! sudo_q grep -Eq '^[[:space:]]*default[[:space:]]' "$loader"; then
		info "  $loader: default $word"
		as_root sh -c 'printf "default %s\n" "$2" >>"$1"' sh "$loader" "$word"
	fi
	for preset in "${presets[@]}"; do
		uki=$(sed -n 's/^default_uki="\(.*\)"$/\1/p' "$preset")
		fb=${uki%.efi}-fallback.efi
		if ! grep -qxF "fallback_options=\"$skip\"" "$preset"; then
			info "  $preset: fallback image, with the text password prompt"
			sudo_q test -f "$fb" || as_root cp "$uki" "$fb"
			as_root sed -i -e "/^#\?fallback_uki=/d" -e "/^#\?fallback_options=/d" \
				-e "s/^PRESETS=.*/PRESETS=('default' 'fallback')/" "$preset"
			as_root sh -c 'printf "fallback_uki=\"%s\"\nfallback_options=\"%s\"\n" "$2" "$3" >>"$1"' sh "$preset" "$fb" "$skip"
			changed=1
		fi
	done

	keep=/var/lib/wayland-lazy-setup/boot-before
	as_root install -d -m 700 "$keep"
	as_root cp "$conf" "$keep/mkinitcpio.conf"
	as_root cp "$cmdline" "$keep/cmdline"
	for word in quiet splash; do
		grep -Eq "(^| )$word( |\$)" "$cmdline" && continue
		info "  $cmdline: $word"
		as_root sed -i "1s/[[:space:]]*\$/ $word/" "$cmdline"
		changed=1
	done
	if monitor_mode "$cmdline"; then changed=1; fi
	if ! grep -Eq '^HOOKS=.*wayland-lazy-setup-splash plymouth ' "$conf"; then
		info "  $conf: the plymouth hook"
		as_root sed -i -e '/^HOOKS=/{s/ wayland-lazy-setup-splash//;s/ plymouth\([ )]\)/\1/;s/ \(block\|encrypt\)\([ )]\)/ wayland-lazy-setup-splash plymouth \1\2/}' "$conf"
		changed=1
	fi

	if ((changed)); then
		info "  building the boot images (mkinitcpio -P)"
		for uki in $ukis; do
			as_root cp "$uki" "$keep/"
		done
		if ! as_root mkinitcpio -P; then
			warn "mkinitcpio failed: putting the old boot image and settings back"
			as_root cp "$keep/mkinitcpio.conf" "$conf"
			as_root cp "$keep/cmdline" "$cmdline"
			for uki in $ukis; do
				as_root cp "$keep/$(basename "$uki")" "$uki"
			done
			return 0
		fi
	fi

	# the splash is for starting up only: shutting down stays as it was
	as_root systemctl mask --quiet plymouth-poweroff.service plymouth-reboot.service \
		plymouth-halt.service plymouth-kexec.service
	as_root systemctl daemon-reload
	for unit in wayland-lazy-setup-splash.timer wayland-lazy-setup-splash.path; do
		systemctl is-enabled --quiet "$unit" 2>/dev/null || as_root systemctl enable --quiet "$unit"
	done
	as_root systemctl start wayland-lazy-setup-splash.service ||
		warn "couldn't prepare the next boot's wallpaper; the built-in one will show"
}

configure() {
	step "Config"
	place_home
	place_wallpapers
	place_system
	set_shell
	enable_network
	setup_firewall
	setup_greeter
	setup_panel_profile
	setup_firefox_theme
	setup_firefox_glass
	enable_settings_services
	setup_sudo_fingerprint
	skip_boot_menu
	setup_splash
}

# ---------------------------------------------------------------- user tools

user_tools() {
	step "User tools (for $TARGET_USER)"
	local script=$REPO/scripts/nvim-bootstrap.lua
	# not /tmp: arch-chroot mounts an empty tmpfs over the root's /tmp, which
	# would hide the copy made there from outside
	local tmp=/var/tmp/wayland-lazy-setup-nvim-bootstrap.lua

	info "gitstatusd for the powerlevel10k prompt"
	as_user "$P10K_DIR/gitstatus/install"

	info "jupytext (uv tool)"
	as_user uv tool install --quiet "jupytext==$JUPYTEXT"

	info "nvim: plugins, treesitter parsers, Mason LSPs (takes a while)"
	if [[ -n $ROOT ]]; then
		as_root install -m 644 "$script" "$ROOT$tmp"
		script=$tmp
	fi
	# --cmd: it has to start before init.lua (see the script). If it can't be
	# loaded, quit: headless nvim would otherwise go on starting up and then
	# wait forever, as nothing would be left to tell it to exit.
	# shellcheck disable=SC2016 # $NVIM_BOOTSTRAP is for nvim to expand
	local load='try | execute "luafile" fnameescape($NVIM_BOOTSTRAP) | catch | echo v:exception .. "\n" | cquit 2 | endtry'
	if ! as_user env NVIM_BOOTSTRAP="$script" nvim --headless --cmd "$load" </dev/null; then
		[[ -z $ROOT ]] || as_root rm -f "$ROOT$tmp"
		die "nvim bootstrap failed (see above); re-run, or skip it with --no-user-tools"
	fi
	[[ -z $ROOT ]] || as_root rm -f "$ROOT$tmp"
}

# ---------------------------------------------------------------- main

main() {
	parse_args "$@"
	preflight

	step "wayland-lazy-setup"
	info "target: ${ROOT:-this machine}, user: $TARGET_USER"
	info "steps: $( ((DO_PACKAGES)) && printf 'packages ')$( ((DO_PACKAGES && DO_AUR)) && printf 'aur ')$( ((DO_BUILD)) && printf 'build ')$( ((DO_CONFIG)) && printf 'config ')$( ((DO_USER_TOOLS)) && printf 'user-tools')"
	((DRY_RUN)) && info "dry run: nothing will be changed"
	confirm "Go ahead?" || die "cancelled"

	((DO_PACKAGES)) && { install_packages; pin_packages; }
	resolve_user # after packages: pacstrap may have just created the target
	# the desktop doesn't need these, so a failed AUR build doesn't stop it
	if ((DO_PACKAGES && DO_AUR)); then
		install_aur || warn "AUR packages failed (see above); carrying on. Re-run ./install.sh to try again"
	fi
	((DO_BUILD)) && build_all
	((DO_CONFIG)) && configure
	((DO_USER_TOOLS)) && user_tools

	step "Done"
	if [[ -z $ROOT ]]; then
		info "Reboot: the desktop comes up by itself, after the disk password (or the lock screen, without one)."
		info "Super+Return terminal, Super+Space rofi, Super+B Firefox, Super+E files,"
		info "Super+Shift+Q leaves dwl."
		# a reader with no finger enrolled yet (no reader: fprintd-list fails)
		if grep -q 'no fingers enrolled' <<<"$(fprintd-list "$TARGET_USER" 2>/dev/null)"; then
			info "Fingerprint reader found: run fprintd-enroll to unlock the screen and use sudo with a finger."
		fi
	fi
}

# sourcing (tests) defines the functions without running anything
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
	main "$@"
fi
