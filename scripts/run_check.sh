#!/bin/bash
# Открыть URL в Mobile Safari симулятора, записать видео, пролистать (safaridriver + JS), снять кадры.
set -u
case "$URL" in http://*|https://*) ;; *) echo "URL должен начинаться с http(s)://"; exit 1;; esac
export OUT=out

sudo safaridriver --enable || echo "safaridriver --enable failed"
safaridriver -p 4444 > out/safaridriver.log 2>&1 &
SD=$!
sleep 3

xcrun simctl io "$UDID" recordVideo --codec=h264 --force out/raw.mp4 &
REC=$!
sleep 2

python3 scripts/wd_scroll.py
RC=$?

sleep 1
kill -INT "$REC"; wait "$REC" 2>/dev/null
kill "$SD" 2>/dev/null

# Пережать видео (оригинал весит сотни МБ): avconvert есть в macOS
if avconvert --source out/raw.mp4 --preset PresetMediumQuality --output out/video.mp4 --replace >/dev/null 2>&1; then
  rm -f out/raw.mp4
else
  mv out/raw.mp4 out/video.mp4
fi
ls -la out
exit $RC
