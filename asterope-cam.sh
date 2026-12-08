# View Asterope rover cameras: H.264 is piped over SSH into mpv.
# No UDP ports are opened, so the laptop's firewall does not matter.
# Close a window to stop that camera on the rover.

usage() {
  cat >&2 <<'USAGE'
usage: asterope-cam secondary 0|1|2   one secondary camera (top front, top back, PTFZ)
       asterope-cam hazard            hazard camera on the primary
       asterope-cam all               all four at once

environment (optional):
  ASTEROPE_SECONDARY  ssh target of the secondary  (default star@192.168.178.25)
  ASTEROPE_PRIMARY    ssh target of the primary    (default star@192.168.178.26)
USAGE
  exit 1
}

SECONDARY=${ASTEROPE_SECONDARY:-star@192.168.178.25}
PRIMARY=${ASTEROPE_PRIMARY:-star@192.168.178.26}
# Password login only (no SSH keys, no agent). One shared connection per host
# (ControlMaster) means it asks once per host per run, also for 'all'.
ctl_dir=${XDG_RUNTIME_DIR:-/tmp}/asterope-cam-$UID
[[ -d $ctl_dir ]] || mkdir -m 700 "$ctl_dir"
ssh_opts=(-o StrictHostKeyChecking=accept-new -o PubkeyAuthentication=no
          -o PreferredAuthentications=password
          -o ControlMaster=auto -o "ControlPath=$ctl_dir/%C" -o ControlPersist=60)
opened=()
close_all() { for h in "${opened[@]}"; do ssh "${ssh_opts[@]}" -O exit "$h" 2>/dev/null; done; }
trap close_all EXIT
trap 'exit 130' INT TERM

connect() { # open the shared connection first, so a password prompt is not mixed with video
  ssh "${ssh_opts[@]}" -fN "$1" 2> >(grep -v -E 'post-quantum|store now|pq.html' >&2)
  opened+=("$1")
}

# gpu output needs the host's GL drivers, which a Nix-built mpv cannot always
# find outside NixOS (openSUSE, Ubuntu, ...); wlshm (Wayland) and x11 are software fallbacks.
mpv_opts=(--no-cache --untimed --profile=low-latency --demuxer-lavf-format=h264 "--vo=gpu,wlshm,x11" --hwdec=auto-safe)

# shellcheck disable=SC2029 # the remote command is built locally on purpose
view() { # host remote-command title
  ssh "${ssh_opts[@]}" "$1" "$2" 2> >(grep -v -E 'post-quantum|store now|pq.html' >&2) \
    | mpv "${mpv_opts[@]}" --title="$3" -
}

secondary() {
  local id=$1
  [[ $id =~ ^[0-2]$ ]] || usage
  connect "$SECONDARY"
  # fd 3 carries the video; gst/argus chatter on stdout is discarded so it cannot corrupt the stream
  view "$SECONDARY" "gst-launch-1.0 -q -e nvarguscamerasrc sensor-id=$id ! 'video/x-raw(memory:NVMM),width=1920,height=1080,framerate=30/1' ! nvv4l2h264enc bitrate=5000000 insert-sps-pps=true iframeinterval=30 idrinterval=30 ! h264parse ! 'video/x-h264,stream-format=byte-stream' ! fdsink fd=3 3>&1 1>/dev/null 2>/dev/null" "secondary cam $id"
}

hazard() {
  connect "$PRIMARY"
  view "$PRIMARY" "rpicam-vid -n -t 0 --width 1920 --height 1080 --framerate 30 -b 5000000 --codec h264 --inline --intra 30 -o - 2>/dev/null" "hazard cam"
}

case "${1:-}" in
  secondary) secondary "${2:-}" ;;
  hazard) hazard ;;
  all)
    connect "$SECONDARY"; connect "$PRIMARY"   # both prompts (if any) one after another
    for i in 0 1 2; do secondary "$i" & done
    hazard &
    wait ;;
  *) usage ;;
esac
