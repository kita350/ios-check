"""Выбрать UDID симулятора: точное имя, иначе любой iPhone на самой новой iOS."""
import json, sys

want = sys.argv[1] if len(sys.argv) > 1 else "iPhone 16"
data = json.load(sys.stdin)["devices"]
cands = []
for runtime, devs in data.items():
    if "iOS" not in runtime:
        continue
    ver = runtime.rsplit("iOS-", 1)[-1]
    for d in devs:
        if d.get("isAvailable") and d["name"].startswith("iPhone"):
            cands.append((d["name"] == want, ver, d["name"], d["udid"]))
if not cands:
    sys.exit("нет симуляторов iPhone")
cands.sort(key=lambda c: (c[0], [int(x) for x in c[1].split("-") if x.isdigit()]), reverse=True)
print(f"device: {cands[0][2]} iOS {cands[0][1]}", file=sys.stderr)
print(cands[0][3])
