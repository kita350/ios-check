#!/bin/bash
# Настоящие касания (XCUITest): медленная прокрутка Safari пальцем + запись видео 60 fps.
set -u
case "$URL" in http://*|https://*) ;; *) echo "URL должен начинаться с http(s)://"; exit 1;; esac

brew install xcodegen >/dev/null 2>&1 || { echo "xcodegen install failed"; exit 1; }
(cd xcui && xcodegen generate) || exit 1

# Сначала сборка (долго), потом запись — чтобы видео не было пустым
xcodebuild build-for-testing -project xcui/IOSCheck.xcodeproj -scheme IOSCheck \
  -destination "id=$UDID" -derivedDataPath out/dd CODE_SIGNING_ALLOWED=NO -quiet || exit 1

xcrun simctl io "$UDID" recordVideo --codec=h264 --force out/raw.mp4 &
REC=$!
sleep 2

TEST_RUNNER_CHECK_URL="$URL" TEST_RUNNER_CHECK_STEPS="$STEPS" TEST_RUNNER_CHECK_PX="$PX" \
TEST_RUNNER_CHECK_SPEED="$SPEED" TEST_RUNNER_CHECK_PAUSE="$PAUSE" TEST_RUNNER_CHECK_WAIT="$WAIT" \
xcodebuild test-without-building -project xcui/IOSCheck.xcodeproj -scheme IOSCheck \
  -destination "id=$UDID" -derivedDataPath out/dd CODE_SIGNING_ALLOWED=NO 2>&1 | grep -E "ios-check:|error|failed|passed|Test Case"
RC=${PIPESTATUS[0]}

sleep 1
kill -INT "$REC"; wait "$REC" 2>/dev/null
xcrun simctl io "$UDID" screenshot out/shot-end.png >/dev/null 2>&1
rm -rf out/dd
# Видео: оставить исходные кадры (60 fps), только пережать, если слишком большое
SIZE=$(stat -f%z out/raw.mp4 2>/dev/null || echo 0)
if [ "$SIZE" -gt 150000000 ] && avconvert --source out/raw.mp4 --preset PresetHighestQuality --output out/video.mp4 --replace >/dev/null 2>&1; then
  rm -f out/raw.mp4
else
  mv out/raw.mp4 out/video.mp4
fi
ls -la out
exit $RC
