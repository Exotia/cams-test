#!/usr/bin/env bash
# Install asterope-cam from this clone on any Linux (openSUSE, Ubuntu, Fedora, Arch, ...).
# Installs Nix if it is missing, then installs asterope-cam into your user profile.
# Safe to run again: it replaces the old asterope-cam with the current clone.
set -euo pipefail

repo=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
say() { printf '\033[1;32m==>\033[0m %s\n' "$*"; }
die() { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

[[ $(uname -s) == Linux ]] || die "Linux only."
[[ $EUID -ne 0 ]] || die "Run as your normal user, not root (the installer asks for sudo itself)."

# Nix may be installed but not yet on PATH in this shell.
for f in /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh "$HOME/.nix-profile/etc/profile.d/nix.sh"; do
  if ! command -v nix >/dev/null && [[ -f $f ]]; then
    # shellcheck disable=SC1090
    . "$f"
  fi
done

# 1. Nix
if ! command -v nix >/dev/null; then
  if command -v getenforce >/dev/null && [[ $(getenforce) == Enforcing ]]; then
    die "SELinux is enforcing (default on new openSUSE Tumbleweed installs); the standard Nix installer may fail.
   Install Nix yourself first, then run this script again:
     curl -fsSL https://install.determinate.systems/nix | sh -s -- install
   or temporarily: sudo setenforce 0, run this script, then sudo setenforce 1"
  fi
  missing=()
  for t in curl xz; do command -v "$t" >/dev/null || missing+=("$t"); done
  if ((${#missing[@]})); then
    say "Installing ${missing[*]}"
    if   command -v zypper  >/dev/null; then sudo zypper --non-interactive install "${missing[@]}"
    elif command -v apt-get >/dev/null; then sudo apt-get install -y curl xz-utils
    elif command -v dnf     >/dev/null; then sudo dnf install -y "${missing[@]}"
    elif command -v pacman  >/dev/null; then sudo pacman -S --noconfirm "${missing[@]}"
    else die "Please install: ${missing[*]}"; fi
  fi
  say "Installing Nix (multi-user; asks for sudo)"
  sh <(curl -fsSL https://nixos.org/nix/install) --daemon --yes
  # shellcheck disable=SC1091
  . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
fi
command -v nix >/dev/null || die "Nix is installed but not found. Open a new terminal and run this script again."

# 2. Flakes (also needed later for 'nix profile upgrade')
conf="$HOME/.config/nix/nix.conf"
mkdir -p "$(dirname "$conf")"
if ! grep -qs '^experimental-features.*flakes' "$conf"; then
  say "Enabling flakes in $conf"
  echo 'experimental-features = nix-command flakes' >> "$conf"
fi
nixf=(nix --extra-experimental-features 'nix-command flakes')

# 3. asterope-cam (remove an older install first, so re-running works)
say "Installing asterope-cam from $repo"
"${nixf[@]}" profile remove asterope-cam >/dev/null 2>&1 || true
"${nixf[@]}" profile install "path:$repo"

# 4. Team key
key=${ASTEROPE_KEY:-$HOME/.ssh/rovers}
if [[ ! -f $key ]]; then
  say "No SSH key at $key: asterope-cam will ask for the rover password (once per rover computer)."
else
  chmod 600 "$key"
  # OpenSSH rejects the key ("invalid format") without a final newline.
  if [[ -n $(tail -c1 "$key") ]]; then echo >> "$key"; say "Added the missing final newline to $key"; fi
fi

say "Done. Run: asterope-cam all   (open a new terminal first if the command is not found)"
