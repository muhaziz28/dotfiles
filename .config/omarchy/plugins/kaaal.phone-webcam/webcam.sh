#!/usr/bin/env bash
set -euo pipefail

export PATH="/home/kaaal/Android/Sdk/platform-tools:/usr/bin:/bin:$PATH"

SINK="/dev/video10"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/phone-webcam"
STATE_FILE="$STATE_DIR/config.env"
LOG_FILE="/tmp/phone-webcam-scrcpy.log"

mkdir -p "$STATE_DIR"

# Defaults
CAMERA_MODE="front"
RESOLUTION="2560x1440"
FPS="30"
ZOOM="1.0"
ROTATION="0"
TORCH="0"
BITRATE="16M"

if [[ -f "$STATE_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$STATE_FILE" || true
fi

save_state() {
  cat > "$STATE_FILE" <<EOF
CAMERA_MODE='$CAMERA_MODE'
RESOLUTION='$RESOLUTION'
FPS='$FPS'
ZOOM='$ZOOM'
ROTATION='$ROTATION'
TORCH='$TORCH'
BITRATE='$BITRATE'
EOF
}

is_running() {
  pgrep -f "scrcpy.*--v4l2-sink=$SINK" >/dev/null 2>&1
}

get_device() {
  local line
  line=$(adb devices -l 2>/dev/null | awk 'NR>1 && $2=="device" {print $0; exit}')
  if [[ -n "$line" ]]; then
    local model
    model=$(printf '%s\n' "$line" | sed -n 's/.*model:\([^ ]*\).*/\1/p')
    printf '%s' "${model:-Android}"
  fi
}

print_status() {
  local running="false"
  local v4l2="false"
  local device=""
  local torch_bool="false"
  is_running && running="true"
  [[ -e "$SINK" ]] && v4l2="true"
  device=$(get_device)
  [[ "$TORCH" == "1" ]] && torch_bool="true"

  printf '{"running":%s,"v4l2":%s,"device":"%s","cameraMode":"%s","resolution":"%s","fps":"%s","zoom":"%s","rotation":"%s","torch":%s}\n' \
    "$running" "$v4l2" "$device" "$CAMERA_MODE" "$RESOLUTION" "$FPS" "$ZOOM" "$ROTATION" "$torch_bool"
}

stop_stream() {
  pkill -f "scrcpy.*--v4l2-sink=$SINK" >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5; do
    is_running || break
    sleep 0.2
  done
}

start_stream() {
  stop_stream

  if [[ ! -e "$SINK" ]]; then
    print_status
    exit 1
  fi

  local cam_id="1"
  local eff_zoom="$ZOOM"
  local eff_res="$RESOLUTION"

  case "$CAMERA_MODE" in
    front)
      cam_id="1"
      # Front camera max 16:9 is 2560x1440; 4K not supported on front
      if [[ "$eff_res" == "3840x2160" ]]; then
        eff_res="2560x1440"
      fi
      if [[ "$eff_zoom" == "0.6" ]]; then
        eff_zoom="1.0"
      fi
      ;;
    back)
      cam_id="0"
      ;;
    wide)
      cam_id="0"
      eff_zoom="0.6"
      ;;
  esac

  local args=(
    --video-source=camera
    "--camera-id=$cam_id"
    "--camera-fps=$FPS"
    "-b" "$BITRATE"
    "--v4l2-sink=$SINK"
    --no-window
    --no-playback
  )

  if [[ "$FPS" == "120" ]]; then
    args+=(--camera-high-speed)
    if [[ "$cam_id" == "1" ]]; then
      args+=("--camera-size=1280x720")
    else
      args+=("--camera-size=1920x1080")
    fi
  else
    args+=("--camera-size=$eff_res")
  fi

  if [[ "$eff_zoom" != "1.0" ]]; then
    args+=("--camera-zoom=$eff_zoom")
  fi

  if [[ "$ROTATION" != "0" ]]; then
    args+=("--capture-orientation=$ROTATION")
  fi

  if [[ "$TORCH" == "1" && "$cam_id" != "1" ]]; then
    args+=(--camera-torch)
  fi

  nohup /usr/bin/scrcpy "${args[@]}" >"$LOG_FILE" 2>&1 </dev/null &
  disown || true

  # Wait briefly for scrcpy to bind /dev/video10
  for _ in 1 2 3 4 5 6 7 8; do
    sleep 0.25
    if is_running; then
      break
    fi
  done

  print_status
}

cmd="${1:-status}"
shift || true

case "$cmd" in
  status)
    print_status
    ;;
  start)
    CAMERA_MODE="${1:-$CAMERA_MODE}"
    RESOLUTION="${2:-$RESOLUTION}"
    FPS="${3:-$FPS}"
    ZOOM="${4:-$ZOOM}"
    ROTATION="${5:-$ROTATION}"
    TORCH="${6:-$TORCH}"
    save_state
    start_stream
    ;;
  set)
    CAMERA_MODE="${1:-$CAMERA_MODE}"
    RESOLUTION="${2:-$RESOLUTION}"
    FPS="${3:-$FPS}"
    ZOOM="${4:-$ZOOM}"
    ROTATION="${5:-$ROTATION}"
    TORCH="${6:-$TORCH}"
    save_state
    if is_running; then
      start_stream
    else
      print_status
    fi
    ;;
  stop)
    stop_stream
    print_status
    ;;
  toggle)
    if is_running; then
      stop_stream
    else
      start_stream
    fi
    print_status
    ;;
  *)
    echo "Unknown command: $cmd" >&2
    exit 2
    ;;
esac
