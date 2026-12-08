# asterope-cam

Live view of the Asterope rover cameras (3 on the secondary, the hazard camera on the primary) on any Linux laptop. The camera is encoded on the rover and piped over SSH into mpv. No ports to open, nothing to install on the rover.

## Requirements

- Nix with flakes. On any distribution (openSUSE, Ubuntu, Arch, ...): install Nix from https://nixos.org/download, then add `experimental-features = nix-command flakes` to `~/.config/nix/nix.conf`.
- The laptop is on the rover LAN (`192.168.178.0/24`) and either has the team SSH key at `~/.ssh/rovers` (or set `ASTEROPE_KEY`) or knows the rover password: without a key, `asterope-cam` asks for it, once per rover computer (also for `all`).

## Use

```sh
nix run . -- all              # all 4 cameras, one window each
nix run . -- secondary 0      # 0, 1 or 2
nix run . -- hazard
```

From another machine without cloning: `nix run git+ssh://git@github.com/Exotia/cams_test -- all` (needs a GitHub SSH key with access to the repo).

Install permanently: `nix profile install .` then run `asterope-cam all`.

Close a window to stop that camera on the rover.

## Install from a clone (any Linux)

```sh
git clone git@github.com:Exotia/cams_test.git && cd cams_test
./install.sh
asterope-cam all
```

`install.sh` installs Nix if it is missing (asks for sudo), enables flakes, installs `asterope-cam` into your user profile and checks the team key. Run it again after `git pull` to update.

## Install on openSUSE by hand (Leap or Tumbleweed)

```sh
# 1. Nix (multi-user, needs sudo once)
sudo zypper install curl xz
sh <(curl -L https://nixos.org/nix/install) --daemon
# open a new terminal afterwards

# 2. Flakes
mkdir -p ~/.config/nix
echo 'experimental-features = nix-command flakes' >> ~/.config/nix/nix.conf

# 3. Team key
cp rovers ~/.ssh/rovers && chmod 600 ~/.ssh/rovers   # needs a trailing newline after END OPENSSH PRIVATE KEY

# 4. Install and run
nix profile install git+ssh://git@github.com/Exotia/cams_test
asterope-cam all
```

Update later with `nix profile upgrade --all`.

If step 1 fails on Tumbleweed with SELinux errors (new Tumbleweed installs use SELinux by default): try the Determinate Systems installer (`curl -fsSL https://install.determinate.systems/nix | sh -s -- install`), or `sudo setenforce 0` for the install only. Immutable variants (Aeon, MicroOS) cannot create `/nix` the normal way.

## Settings

| Variable | Default |
|---|---|
| `ASTEROPE_SECONDARY` | `star@192.168.178.25` |
| `ASTEROPE_PRIMARY` | `star@192.168.178.26` |
| `ASTEROPE_KEY` | `~/.ssh/rovers` |

Stream: 1920×1080, 30 fps, 5 Mbit/s H.264, keyframe every second.

## Notes

- Outside NixOS, mpv may not find the host's GPU drivers; it then falls back to software output (`wlshm` on Wayland, `x11` on X11). That uses more CPU for 4 windows.
- This is a viewing tool. The SSH route adds some delay compared with the rover's UDP streams, so don't use it to measure latency.
