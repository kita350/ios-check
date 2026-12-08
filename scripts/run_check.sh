#!/bin/bash
# Открыть URL в Mobile Safari симулятора, записать видео, пролистать, снять кадры.
set -u
case "$URL" in http://*|https://*) ;; *) echo "URL должен начинаться с http(s)://"; exit 1;; esac

# Геометрия окна Simulator на экране Mac (для свайпа мышью: drag в окне = касание)
win() {
  osascript -e 'tell application "System Events" to tell process "Simulator" to get {position, size} of front window' 2>&1 | tr -d ' '
}

# Свайп: сначала idb, если не сработал — перетаскивание мышью через cliclick.
# $1..$4 — доли окна (0..1): x1 y1 x2 y2
swipe() {
  local g; g=$(win); IFS=',' read -r WX WY WW WH <<< "$g"
  if [[ -z "${WH:-}" || ! "$WH" =~ ^[0-9]+$ ]]; then echo "window geometry failed: $g"; return 1; fi
  local x1=$(python3 -c "print(int($WX+$WW*$1))") y1=$(python3 -c "print(int($WY+$WH*$2))")
  local x2=$(python3 -c "print(int($WX+$WW*$3))") y2=$(python3 -c "print(int($WY+$WH*$4))")
  cliclick -e 120 dd:$x1,$y1 m:$x1,$(( (y1*3+y2)/4 )) m:$x1,$(( (y1+y2)/2 )) m:$x2,$(( (y1+y2*3)/4 )) du:$x2,$y2 2>&1 || echo "cliclick failed"
}

tap() {  # доли окна
  local g; g=$(win); IFS=',' read -r WX WY WW WH <<< "$g"
  [[ "${WH:-}" =~ ^[0-9]+$ ]] || { echo "window geometry failed: $g"; return 1; }
  cliclick c:$(python3 -c "print(int($WX+$WW*$1))"),$(python3 -c "print(int($WY+$WH*$2))") 2>&1 || echo "cliclick tap failed"
}

osascript -e 'tell application "Simulator" to activate' || true
sleep 2
echo "== window: $(win)"

xcrun simctl io "$UDID" recordVideo --codec=h264 --force out/video.mp4 &
REC=$!
sleep 2
xcrun simctl openurl "$UDID" "$URL" || { sleep 5; xcrun simctl openurl "$UDID" "$URL"; }
sleep "$WAIT"
xcrun simctl io "$UDID" screenshot out/shot-00-load.png

# Подсказка Safari при первом запуске: крестик примерно в (0.90, 0.70) окна
tap 0.90 0.70; sleep 1.5
xcrun simctl io "$UDID" screenshot out/shot-00b-tip-closed.png

for i in $(seq 1 "$SWIPES"); do
  swipe 0.5 0.72 0.5 0.30
  sleep 1.6
  xcrun simctl io "$UDID" screenshot "out/shot-$(printf %02d "$i").png" >/dev/null 2>&1
done

# назад наверх
for i in 1 2 3; do swipe 0.5 0.25 0.5 0.80; sleep 0.4; done
sleep 2
xcrun simctl io "$UDID" screenshot out/shot-99-top.png

kill -INT "$REC"; wait "$REC" 2>/dev/null
ls -la out
