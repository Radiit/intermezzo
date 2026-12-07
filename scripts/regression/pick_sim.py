import json, os, sys
want = os.environ["WANT"]
for runtime, devices in sorted(json.load(sys.stdin)["devices"].items(), reverse=True):
    if want == "ios18" and "iOS-18" not in runtime:
        continue
    for d in sorted(devices, key=lambda d: d["name"], reverse=True):
        if d["isAvailable"] and d["name"].startswith("iPhone") and "Pro" in d["name"]:
            print(d["udid"]); sys.exit()
    for d in devices:
        if d["isAvailable"] and d["name"].startswith("iPhone"):
            print(d["udid"]); sys.exit()
sys.exit("No iPhone simulator for " + want)
