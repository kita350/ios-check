#!/usr/bin/env python3
"""Open URL in real Mobile Safari (iOS Simulator) via safaridriver and scroll it step by step.

Env: URL, UDID, SWIPES (steps), WAIT (seconds after load), OUT (dir for shots).
Scrolling is done by JS (window.scrollBy smooth) inside Safari, so scroll-driven CSS,
IntersectionObserver and sticky headers behave as in Safari; a finger fling (momentum) is not simulated.
Screenshots are taken with `simctl io screenshot` (whole device screen incl. Safari UI).
"""
import json, os, subprocess, sys, time, urllib.request

WD = "http://127.0.0.1:4444"
URL = os.environ["URL"]; UDID = os.environ["UDID"]
STEPS = int(os.environ.get("SWIPES", "10")); WAIT = float(os.environ.get("WAIT", "6"))
OUT = os.environ.get("OUT", "out")


def call(method, path, body=None, timeout=120):
    data = None if body is None else json.dumps(body).encode()
    req = urllib.request.Request(WD + path, data=data, method=method,
                                 headers={"Content-Type": "application/json"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read() or b"{}")


def shot(name):
    subprocess.run(["xcrun", "simctl", "io", UDID, "screenshot", f"{OUT}/{name}.png"],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def js(sid, script):
    return call("POST", f"/session/{sid}/execute/sync", {"script": script, "args": []})["value"]


caps = {"capabilities": {"alwaysMatch": {
    "browserName": "safari", "platformName": "iOS",
    "safari:useSimulator": True, "safari:deviceUDID": UDID}}}
for attempt in range(3):
    try:
        sid = call("POST", "/session", caps, timeout=180)["value"]["sessionId"]
        break
    except Exception as e:  # simulator Safari may need a moment
        print("session attempt", attempt + 1, "failed:", e); time.sleep(10)
else:
    sys.exit("could not start safaridriver session")
print("session", sid)

try:
    call("POST", f"/session/{sid}/url", {"url": URL}, timeout=180)
    time.sleep(WAIT)
    shot("shot-00-load")
    total = js(sid, "return [document.documentElement.scrollHeight, window.innerHeight]")
    print("page height / viewport:", total)
    for i in range(1, STEPS + 1):
        js(sid, "window.scrollBy({top: Math.round(window.innerHeight*0.6), behavior: 'smooth'}); return 1")
        time.sleep(1.6)
        y = js(sid, "return Math.round(window.scrollY)")
        shot(f"shot-{i:02d}")
        print(f"step {i}: scrollY={y}")
    js(sid, "window.scrollTo({top: 0, behavior: 'smooth'}); return 1")
    time.sleep(2.5)
    shot("shot-99-top")
finally:
    try:
        call("DELETE", f"/session/{sid}")
    except Exception as e:
        print("close session:", e)
