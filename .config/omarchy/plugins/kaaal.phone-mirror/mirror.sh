#!/usr/bin/env bash
set -euo pipefail

export PATH="/home/kaaal/Android/Sdk/platform-tools:/usr/bin:/bin:$PATH"

WIN_TITLE="Phone Mirror"
STATE_DIR="${XDG_STATE_HOME:-$HOME/.local/state}/phone-mirror"
STATE_FILE="$STATE_DIR/config.env"
LOG_FILE="/tmp/phone-mirror-scrcpy.log"

mkdir -p "$STATE_DIR"

# Defaults
MAX_SIZE="1080"
SCREEN_OFF="1"
STAY_AWAKE="1"
AUDIO="1"
ALWAYS_ON_TOP="0"
BITRATE="16M"

if [[ -f "$STATE_FILE" ]]; then
  # shellcheck disable=SC1090
  source "$STATE_FILE" || true
fi

save_state() {
  cat > "$STATE_FILE" <<EOF
MAX_SIZE='$MAX_SIZE'
SCREEN_OFF='$SCREEN_OFF'
STAY_AWAKE='$STAY_AWAKE'
AUDIO='$AUDIO'
ALWAYS_ON_TOP='$ALWAYS_ON_TOP'
BITRATE='$BITRATE'
EOF
}

is_running() {
  pgrep -f "scrcpy.*--window-title=$WIN_TITLE" >/dev/null 2>&1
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
  local device=""
  local screen_off_bool="false"
  local stay_awake_bool="false"
  local audio_bool="false"
  local top_bool="false"

  is_running && running="true"
  device=$(get_device)
  [[ "$SCREEN_OFF" == "1" ]] && screen_off_bool="true"
  [[ "$STAY_AWAKE" == "1" ]] && stay_awake_bool="true"
  [[ "$AUDIO" == "1" ]] && audio_bool="true"
  [[ "$ALWAYS_ON_TOP" == "1" ]] && top_bool="true"

  printf '{"running":%s,"device":"%s","maxSize":"%s","screenOff":%s,"stayAwake":%s,"audio":%s,"alwaysOnTop":%s}\n' \
    "$running" "$device" "$MAX_SIZE" "$screen_off_bool" "$stay_awake_bool" "$audio_bool" "$top_bool"
}

stop_mirror() {
  pkill -f "scrcpy.*--window-title=$WIN_TITLE" >/dev/null 2>&1 || true
  for _ in 1 2 3 4 5; do
    is_running || break
    sleep 0.2
  done
}

start_mirror() {
  stop_mirror

  local args=(
    "--window-title=$WIN_TITLE"
    "-b" "$BITRATE"
    "--power-off-on-close"
  )

  if [[ "$MAX_SIZE" != "0" ]]; then
    args+=("-m" "$MAX_SIZE")
  fi

  if [[ "$SCREEN_OFF" == "1" ]]; then
    args+=(--turn-screen-off)
  fi

  if [[ "$STAY_AWAKE" == "1" ]]; then
    args+=(--stay-awake)
  fi

  if [[ "$AUDIO" == "0" ]]; then
    args+=(--no-audio)
  fi

  if [[ "$ALWAYS_ON_TOP" == "1" ]]; then
    args+=(--always-on-top)
  fi

  nohup /usr/bin/scrcpy "${args[@]}" >"$LOG_FILE" 2>&1 </dev/null &
  disown || true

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
    MAX_SIZE="${1:-$MAX_SIZE}"
    SCREEN_OFF="${2:-$SCREEN_OFF}"
    STAY_AWAKE="${3:-$STAY_AWAKE}"
    AUDIO="${4:-$AUDIO}"
    ALWAYS_ON_TOP="${5:-$ALWAYS_ON_TOP}"
    save_state
    start_mirror
    ;;
  set)
    MAX_SIZE="${1:-$MAX_SIZE}"
    SCREEN_OFF="${2:-$SCREEN_OFF}"
    STAY_AWAKE="${3:-$STAY_AWAKE}"
    AUDIO="${4:-$AUDIO}"
    ALWAYS_ON_TOP="${5:-$ALWAYS_ON_TOP}"
    save_state
    if is_running; then
      start_mirror
    else
      print_status
    fi
    ;;
  stop)
    stop_mirror
    print_status
    ;;
  toggle)
    if is_running; then
      stop_mirror
    else
      start_mirror
    fi
    print_status
    ;;
  *)
    echo "Unknown command: $cmd" >&2
    exit 2
    ;;
esac
