#!/bin/bash
# Открыть URL в Mobile Safari симулятора, записать видео, пролистать, снять кадры.
set -u
case "$URL" in http://*|https://*) ;; *) echo "URL должен начинаться с http(s)://"; exit 1;; esac

echo "== idb targets"; idb list-targets 2>&1 | head -5

# Первый запуск Safari показывает подсказку внизу — открываем, закрываем её тапом по крестику, потом пишем видео
xcrun simctl openurl "$UDID" "about:blank"; sleep 5
idb ui tap --udid "$UDID" 355 598 2>&1 || echo "tap tip failed"
sleep 1

xcrun simctl io "$UDID" recordVideo --codec=h264 --force out/video.mp4 &
REC=$!
sleep 2
xcrun simctl openurl "$UDID" "$URL"
sleep "$WAIT"
xcrun simctl io "$UDID" screenshot out/shot-00-load.png

# Размер экрана в точках для свайпа (idb работает в точках)
read W H < <(idb describe --udid "$UDID" --json 2>/dev/null | python3 -c "
import json,sys
try:
    d=json.load(sys.stdin); s=d.get('screen_dimensions') or {}
    print(int(s.get('width_points',393)), int(s.get('height_points',852)))
except Exception: print(393, 852)")
X=$((W/2)); Y1=$((H*3/4)); Y2=$((H/4))
echo "screen ${W}x${H}"

for i in $(seq 1 "$SWIPES"); do
  idb ui swipe --udid "$UDID" --duration 0.35 "$X" "$Y1" "$X" "$Y2" 2>&1 || echo "swipe $i failed"
  sleep 1.6
  xcrun simctl io "$UDID" screenshot "out/shot-$(printf %02d "$i").png" >/dev/null 2>&1
done

# назад наверх — проверить, что шапка/герой возвращаются
for i in 1 2 3; do idb ui swipe --udid "$UDID" --duration 0.2 "$X" "$Y2" "$X" "$Y1" || true; sleep 0.4; done
sleep 2
xcrun simctl io "$UDID" screenshot out/shot-99-top.png

kill -INT "$REC"; wait "$REC" 2>/dev/null
ls -la out
