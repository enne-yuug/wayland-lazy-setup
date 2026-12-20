#!/usr/bin/env bash
# Build a live ISO of this desktop with archiso. It boots (BIOS or UEFI, e.g.
# from Ventoy) straight into dwl as user "live", with everything install.sh
# sets up, nvim's plugins and language servers included, so it works offline.
# Image-only extras go in image/live-packages.txt (none at the moment). (The
# laptop test tools moved to ~/proj/hardware-test-image.)
#
#   sudo ./image/build.sh                               # ISO in ./out/
#   sudo ./image/build.sh -o /run/media/$USER/Ventoy    # straight onto the stick
#
# Needs an Arch x86_64 host with archiso and arch-install-scripts. ISOs are
# build output and stay out of git (out/ is ignored).
#
# How: start from archiso's releng profile (boot loaders for BIOS + UEFI,
# firmware, the usual live tools), with its network setup swapped for
# NetworkManager and its root autologin swapped for "live". mkarchiso builds
# into an existing work dir as it finds it, so the root is filled first with
# `install.sh --root`; mkarchiso then adds releng's packages, the kernel and
# boot loaders, and packs the ISO.
#
# Why not the profile's airootfs/ overlay for the desktop? mkarchiso copies it
# without file modes, so every executable in it (Mason's language servers,
# dwl-status, ...) would lose its x bit.

set -euo pipefail

REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
RELENG=/usr/share/archiso/configs/releng
LIVE_PKGS=$REPO/image/live-packages.txt
LIVE_USER=live
OUT=$REPO/out
WORK=/var/tmp/wayland-lazy-setup-iso
KEEP_WORK=0

step() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die() {
	printf '\033[1;31merror:\033[0m %s\n' "$*" >&2
	exit 1
}

usage() {
	cat <<EOF
Usage: sudo ./image/build.sh [options]

Builds a live ISO (archiso, releng profile) with this desktop for user "$LIVE_USER".

  -o, --out DIR    where the ISO goes (default: $OUT)
      --work DIR   scratch space, several GB; wiped before and after
                   (default: $WORK)
      --keep-work  leave the work dir after the build (to look inside)
  -h, --help       this help
EOF
}

while (($#)); do
	case $1 in
	-o | --out)
		[[ $# -ge 2 ]] || die "$1 needs a directory"
		OUT=$2
		shift
		;;
	--work)
		[[ $# -ge 2 ]] || die "$1 needs a directory"
		WORK=$2
		shift
		;;
	--keep-work) KEEP_WORK=1 ;;
	-h | --help)
		usage
		exit 0
		;;
	*) die "unknown option: $1 (see --help)" ;;
	esac
	shift
done

# ---------------------------------------------------------------- checks

((EUID == 0)) || die "run as root (sudo): the image root has to be owned by root"
for tool in mkarchiso pacstrap arch-chroot useradd findmnt pacman; do
	command -v "$tool" >/dev/null || die "missing $tool: pacman -S archiso arch-install-scripts"
done
[[ -d $RELENG ]] || die "no $RELENG (archiso not installed?)"
[[ -f $LIVE_PKGS ]] || die "missing $LIVE_PKGS"
[[ $WORK == /?* && $WORK != *..* ]] || die "--work must be an absolute path"
WORK=${WORK%/}
mkdir -p "$OUT"
OUT=$(cd "$OUT" && pwd)

PROFILE=$WORK/profile
OVERLAY=$PROFILE/airootfs
ROOTFS=$WORK/work/x86_64/airootfs # where mkarchiso builds the root
HOME_IN=/home/$LIVE_USER

# never rm -rf through a mount left behind by an interrupted arch-chroot
clean_work() {
	if grep -q "^$WORK/" <<<"$(findmnt -rno TARGET)"; then
		die "something is still mounted under $WORK; unmount it first (findmnt | grep $WORK)"
	fi
	rm -rf --one-file-system "$WORK"
}

if [[ -e $WORK ]]; then
	step "Removing the previous build in $WORK"
	clean_work
fi
mkdir -p "$WORK"

# ---------------------------------------------------------------- profile

step "Profile: releng, adapted"
cp -a "$RELENG" "$PROFILE"

# name the ISO; the label stays dated like releng's (evaluated by mkarchiso)
# shellcheck disable=SC2016 # the $(date ...) is meant for profiledef.sh, not here
sed -i \
	-e 's/^iso_name=.*/iso_name="wayland-lazy-setup"/' \
	-e 's/^iso_label=.*/iso_label="WAYLANDLAZY_$(date --date="@${SOURCE_DATE_EPOCH:-$(date +%s)}" +%Y%m)"/' \
	-e 's/^iso_publisher=.*/iso_publisher="wayland-lazy-setup"/' \
	-e 's/^iso_application=.*/iso_application="wayland-lazy-setup live (dwl)"/' \
	"$PROFILE/profiledef.sh"
grep -q '^iso_name="wayland-lazy-setup"' "$PROFILE/profiledef.sh" || die "profiledef.sh: couldn't set iso_name"

# grml's system-wide zsh config would load before the user's .zshrc
sed -i '/^grml-zsh-config$/d' "$PROFILE/packages.x86_64"
grep -qx sudo "$PROFILE/packages.x86_64" || echo sudo >>"$PROFILE/packages.x86_64"

# image-only packages: the live desktop's extras (image/live-packages.txt,
# empty now). mkarchiso installs the profile's package list, so they go
# there, once each. Names are checked against pacman first, so a typo stops
# the build now, not after the root is built.
step "Profile: image/live-packages.txt"
mapfile -t live_pkgs < <(sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^[[:space:]]*$/d' "$LIVE_PKGS")
missing=()
for p in "${live_pkgs[@]}"; do
	pacman -Si "$p" >/dev/null 2>&1 || missing+=("$p")
done
((${#missing[@]} == 0)) || die "not in the pacman repos (or the host needs pacman -Sy): ${missing[*]}"
for p in "${live_pkgs[@]}"; do
	grep -qxF "$p" "$PROFILE/packages.x86_64" || echo "$p" >>"$PROFILE/packages.x86_64"
done

# accounts: keep the ones in the pre-filled root. releng's overlay would
# replace /etc/passwd and /etc/shadow, dropping the system users (polkitd,
# dbus, ...) that packages already created there.
rm -f "$OVERLAY/etc/passwd" "$OVERLAY/etc/shadow"

# network: NetworkManager (enabled by install.sh), not releng's
# systemd-networkd + systemd-resolved + iwd
rm -f \
	"$OVERLAY"/etc/systemd/system/multi-user.target.wants/{iwd,systemd-networkd,systemd-resolved}.service \
	"$OVERLAY"/etc/systemd/system/sockets.target.wants/systemd-networkd.socket \
	"$OVERLAY"/etc/systemd/system/network-online.target.wants/systemd-networkd-wait-online.service \
	"$OVERLAY"/etc/systemd/system/dbus-org.freedesktop.{network1,resolve1}.service \
	"$OVERLAY"/etc/resolv.conf
rm -rf "$OVERLAY"/etc/systemd/network "$OVERLAY"/etc/systemd/system/systemd-networkd-wait-online.service.d

# nothing to log in to from the network, and no cloud-init: it would run, as
# root, what it finds on any disk called "cidata", and this boots machines
# with other people's disks in them
sed -i '/^cloud-init$/d' "$PROFILE/packages.x86_64"
rm -rf "$OVERLAY"/etc/systemd/system/cloud-init.target.wants "$OVERLAY"/etc/cloud
rm -f "$OVERLAY"/etc/systemd/system/multi-user.target.wants/sshd.service \
	"$OVERLAY"/etc/ssh/sshd_config.d/10-archiso.conf
! grep -rqlE 'sshd|cloud-init' "$OVERLAY/etc/systemd/system" ||
	die "releng starts sshd or cloud-init some other way now; update image/build.sh"

# tty1 logs in as live; ~/.zprofile starts dwl
autologin=$OVERLAY/etc/systemd/system/getty@tty1.service.d/autologin.conf
sed -i "s/--autologin root/--autologin $LIVE_USER/" "$autologin"
grep -q -- "--autologin $LIVE_USER" "$autologin" || die "releng's autologin.conf changed; update image/build.sh"

# no boot menu: straight into the first entry, whichever boot loader the
# machine takes the ISO with (UEFI systemd-boot, BIOS syslinux, GRUB for
# Ventoy's GRUB2 mode and loopback boots). Hold Space at systemd-boot, or
# press a key at GRUB, to get a menu back. syslinux reads TIMEOUT 0 as
# "wait for ever", so it gets 0.1 s.
bootmenu_set() { # bootmenu_set FILE SED-EXPR CHECK-REGEX
	[[ -f $PROFILE/$1 ]] || return 0
	sed -i "$2" "$PROFILE/$1"
	grep -qE "$3" "$PROFILE/$1" || die "releng's $1 changed; update image/build.sh"
}
bootmenu_set efiboot/loader/loader.conf 's/^timeout .*/timeout 0/; /^beep /d' '^timeout 0$'
bootmenu_set syslinux/archiso_sys.cfg 's/^TIMEOUT .*/TIMEOUT 1/' '^TIMEOUT 1$'
for cfg in grub/grub.cfg grub/loopback.cfg; do
	bootmenu_set "$cfg" 's/^timeout=.*/timeout=0/; s/^timeout_style=.*/timeout_style=hidden/' '^timeout_style=hidden$'
done
[[ -f $PROFILE/efiboot/loader/loader.conf || -f $PROFILE/grub/grub.cfg ]] ||
	die "releng has no systemd-boot or GRUB config any more; update image/build.sh"

# sudo without a password, as root on releng has no password either
install -d "$OVERLAY/etc/sudoers.d"
printf '%s ALL=(ALL:ALL) NOPASSWD: ALL\n' "$LIVE_USER" >"$OVERLAY/etc/sudoers.d/$LIVE_USER"
printf '\nfile_permissions["/etc/sudoers.d/%s"]="0:0:440"\n' "$LIVE_USER" >>"$PROFILE/profiledef.sh"

echo wayland-lazy >"$OVERLAY/etc/hostname"

# ---------------------------------------------------------------- root

step "Root: base system and user $LIVE_USER"
install -d -m 0755 "$ROOTFS"
pacstrap -c -G -M "$ROOTFS" base
useradd -R "$ROOTFS" -m -u 1000 -U -G wheel -s /usr/bin/zsh "$LIVE_USER"
usermod -R "$ROOTFS" -p '' "$LIVE_USER" # no password, like releng's root

step "Root: install.sh --root"
# --live: leaves out disk-packages.txt (the ly greeter)
"$REPO/install.sh" --root "$ROOTFS" --user "$LIVE_USER" --yes --live

# download caches; what was installed from them stays
rm -rf "$ROOTFS$HOME_IN/.npm" "$ROOTFS$HOME_IN/.cache/uv"

# ---------------------------------------------------------------- ISO

# pinned packages (pinned-packages.txt; why, and when to unpin: CLAUDE.md):
# install.sh has put them in the root at their version. mkarchiso's pacstrap
# installs releng's packages on top with the profile's pacman.conf, so it
# gets the same IgnorePkg.
mapfile -t pinned < <(sed -e 's/#.*//' -e '/^[[:space:]]*$/d' "$REPO/pinned-packages.txt" | awk '{ print $1 }')
if ((${#pinned[@]})); then
	sed -i "/^\[options\]\$/a IgnorePkg = ${pinned[*]}" "$PROFILE/pacman.conf"
	grep -qx "IgnorePkg = ${pinned[*]}" "$PROFILE/pacman.conf" || die "releng's pacman.conf has no [options]; update image/build.sh"
fi

step "mkarchiso"
mkarchiso -v -w "$WORK/work" -o "$OUT" "$PROFILE"

iso=
for f in "$OUT"/wayland-lazy-setup-*.iso; do # newest: the one just built
	[[ -n $iso && ! $f -nt $iso ]] || iso=$f
done
[[ -f $iso ]] || die "mkarchiso finished but there's no ISO in $OUT"
[[ -z ${SUDO_USER:-} ]] || chown "$SUDO_USER:" "$iso"
((KEEP_WORK)) || clean_work

step "Done: $iso ($(du -h "$iso" | cut -f1))"
printf '    try it: run_archiso -b -i %q   (BIOS; -u for UEFI)\n' "$iso"
printf '    (in a VM without 3D, dwl renders in software: slow, but it runs)\n'
printf '    Ventoy: copy it onto the stick\n'
