#!/usr/bin/env bash
# Records the trips of integration_test/trips_video_test.dart on the
# emulator, one video each, into videos/ (kept out of git).
#
#   bash scripts/record_trip_videos.sh [trips: 1 2 3 4 5] [--speed 15]
#
# Needs the emulator running and the local OTP on port 8080. Start the
# emulator with enough memory and the GPU, or Android kills processes while
# the app is installed and recorded (and the video is choppy):
#
#   emulator -avd bondi_api35 -memory 4096 -gpu host
#
# The emulator records at most 3 minutes at a time, so each trip is recorded
# in pieces that are joined with ffmpeg at the end, cut to start when the app
# appears. A trip that fails (the test's connection to the app is sometimes
# lost) is tried again; each attempt leaves its test log and device log in
# videos/. --no-dds: on this machine the Dart Development Service fails to
# start and the test never connects.

set -u
cd "$(dirname "$0")/.."
# Git Bash would turn /sdcard/... into a Windows path.
export MSYS_NO_PATHCONV=1
ADB="${LOCALAPPDATA:-/c/Users/$USERNAME/AppData/Local}/Android/Sdk/platform-tools/adb.exe"
SPEED=15
TRIPS=()
while [ $# -gt 0 ]; do
  case "$1" in
    --speed) SPEED="$2"; shift 2 ;;
    *) TRIPS+=("$1"); shift ;;
  esac
done
[ ${#TRIPS[@]} -eq 0 ] && TRIPS=(1 2 3 4 5)
mkdir -p videos

# A cut run must not leave the recorder or the test running behind.
cleanup() {
  trap - EXIT INT TERM
  "$ADB" emu screenrecord stop >/dev/null 2>&1
  kill $(jobs -p) 2>/dev/null
}
trap cleanup EXIT INT TERM

now() { date +%s.%N; }

# Records one attempt of trip $1 into $tmp. Returns the test's exit status.
attempt() {
  local n="$1" log="$2" stop="$tmp/stop" logcat test rec status
  "$ADB" wait-for-device
  "$ADB" logcat -c
  "$ADB" logcat -v time >"${log%.log}.logcat" 2>&1 &
  logcat=$!
  : >"$log"
  timeout 600 flutter test integration_test/trips_video_test.dart -d emulator-5554 --no-dds \
    --dart-define=VIDEO_TRIP="$n" --dart-define=VIDEO_SPEED="$SPEED" >"$log" 2>&1 &
  test=$!
  # The test builds and installs the app first: no need to record that.
  until grep -q "Installing" "$log" 2>/dev/null || ! kill -0 $test 2>/dev/null; do
    sleep 0.5
  done
  # The emulator records on the host side (the device's own screenrecord
  # made it drop offline while the test installed the app).
  (
    i=0
    while [ ! -f "$stop" ]; do
      i=$((i + 1))
      part="$tmp/part_$(printf %02d $i).webm"
      "$ADB" emu screenrecord start --time-limit 180 "$part" >/dev/null
      [ $i -eq 1 ] && now >"$tmp/t0"
      for _ in $(seq 178); do
        [ -f "$stop" ] && break
        sleep 1
      done
      "$ADB" emu screenrecord stop >/dev/null 2>&1
      sleep 1
    done
  ) &
  rec=$!
  until grep -q "VIDEO ready" "$log" || ! kill -0 $test 2>/dev/null; do
    sleep 0.2
  done
  now >"$tmp/ready"
  # A failed test can stay running; the failure is already in the log.
  while kill -0 $test 2>/dev/null; do
    [ ! -f "$tmp/end" ] && grep -q "VIDEO end" "$log" && now >"$tmp/end"
    if grep -q "\[E\]" "$log"; then
      sleep 10
      kill $test 2>/dev/null
    fi
    sleep 1
  done
  wait $test
  status=$?
  touch "$stop"
  wait $rec 2>/dev/null
  kill $logcat 2>/dev/null
  sleep 2
  grep -q "All tests passed" "$log" && return 0
  return $((status == 0 ? 1 : status))
}

failed=0
for n in "${TRIPS[@]}"; do
  echo "== trip $n"
  ok=0
  for try in 1 2 3; do
    tmp=$(cygpath -m "$(mktemp -d)")
    log="videos/trip_${n}_try$try.log"
    if attempt "$n" "$log"; then
      ok=1
      break
    fi
    echo "   try $try failed: $(grep -m1 -oE "Instance of '[A-Za-z]+'|TimeoutException.*|not in time:.*|Expected:.*" "$log")"
  done
  if [ $ok -eq 0 ]; then
    failed=$((failed + 1))
    continue
  fi
  ls "$tmp"/part_*.webm | sed "s#^#file '#; s#\$#'#" >"$tmp/list.txt"
  name=$(grep -o "trip [a-z-]*" "$log" | head -1 | cut -d' ' -f2)
  out="videos/$n-${name:-trip}.mp4"
  # Start half a second before the app is ready.
  skip=$(awk -v a="$(cat "$tmp/t0")" -v b="$(cat "$tmp/ready")" 'BEGIN { s = b - a - 0.5; print (s > 0 ? s : 0) }')
  # And stop before the app closes.
  length=$(awk -v a="$(cat "$tmp/ready")" -v b="$(cat "$tmp/end" 2>/dev/null || echo 0)" 'BEGIN { s = b - a + 0.5; print (s > 1 ? s : 600) }')
  # Half size (540x1200) is plenty to watch on a screen and keeps files small.
  ffmpeg -y -loglevel error -f concat -safe 0 -i "$tmp/list.txt" -ss "$skip" -t "$length" \
    -vf scale=540:-2 -c:v libx264 -preset veryfast -crf 24 -pix_fmt yuv420p -movflags +faststart "$out"
  echo "   ok, video $out ($(ffprobe -v error -show_entries format=duration -of csv=p=0 "$out" | cut -d. -f1) s)"
  grep "VIDEO options" "$log"
done
echo "$failed trips failed"
