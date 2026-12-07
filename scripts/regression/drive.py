#!/usr/bin/env python3
"""Walks through the app on a booted simulator with idb, like a person would.

Usage: drive.py <udid> <outdir> <scenario>
Scenarios: fresh (first launch), upgrade-before (1.1, collect and save), upgrade-after
(1.2 over that install), relaunch (persistence), dark.
Each step saves a screenshot and the accessibility labels on screen, and appends a
PASS/FAIL/INFO line to <outdir>/steps.log. Exits 0 even on FAIL: the log is the result.
"""
import json, os, subprocess, sys, time

UDID, OUT, SCENARIO = sys.argv[1], sys.argv[2], sys.argv[3]
BUNDLE = "it-is.intermezzo"
FACT = "capacitor-dram-invention"
os.makedirs(OUT, exist_ok=True)
LOG = open(os.path.join(OUT, "steps.log"), "a")
n = [0]


def log(kind, msg):
    line = f"{SCENARIO:15} {kind:4} {msg}"
    print(line, flush=True)
    LOG.write(line + "\n"); LOG.flush()


def run(*args, check=False):
    return subprocess.run(list(args), capture_output=True, text=True, timeout=120, check=check)


def describe():
    r = run("idb", "ui", "describe-all", "--udid", UDID, "--json")
    try:
        data = json.loads(r.stdout)
    except Exception:
        data = [json.loads(l) for l in r.stdout.splitlines() if l.strip().startswith("{")]
    return data if isinstance(data, list) else [data]


def labels():
    return [e.get("AXLabel") or "" for e in describe()]


def shot(name):
    n[0] += 1
    base = os.path.join(OUT, f"{n[0]:02d}-{name}")
    run("xcrun", "simctl", "io", UDID, "screenshot", base + ".png")
    with open(base + ".txt", "w") as f:
        f.write("\n".join(l for l in labels() if l))


TABS = {}


def tab_positions():
    """The tab bar is one element to idb: probe points along it to find each tab."""
    bar = next((e for e in describe() if (e.get("AXLabel") or "") == "Tab Bar"
                or e.get("type") == "TabBar" or e.get("role") == "AXTabGroup"), None)
    if not bar:
        return {}
    f = bar["frame"]
    found = {}
    x = f["x"] + 8
    while x < f["x"] + f["width"]:
        for y in (f["y"] + f["height"] * 0.35, f["y"] + f["height"] * 0.6):
            r = run("idb", "ui", "describe-point", "--udid", UDID, "--json", str(int(x)), str(int(y)))
            try:
                lab = (json.loads(r.stdout) or {}).get("AXLabel") or ""
            except Exception:
                lab = ""
            if lab and lab != "Tab Bar" and lab not in found:
                found[lab] = (int(x), int(y))
        x += 14
    log("INFO", f"tabs found: {sorted(found)}")
    return found


def nav_tap(name, wait=1.5, press=True):
    """Navigation bar buttons are not listed either: probe the bar for `name`."""
    app = next((e for e in describe() if e.get("type") == "Application"), None)
    width = int(app["frame"]["width"]) if app else 440
    for y in (70, 79, 88, 60, 100):
        for x in range(width - 6, width // 2, -10):
            r = run("idb", "ui", "describe-point", "--udid", UDID, "--json", str(x), str(y))
            try:
                lab = (json.loads(r.stdout) or {}).get("AXLabel") or ""
            except Exception:
                lab = ""
            if lab == name:
                if press:
                    run("idb", "ui", "tap", "--udid", UDID, str(x), str(y))
                    time.sleep(wait)
                return True
    return False


def tab(name, wait=2.5):
    global TABS
    if name not in TABS:
        TABS = tab_positions()
    hit = next((v for k, v in TABS.items() if k == name or k.startswith(name)), None)
    if not hit:
        log("FAIL", f"no '{name}' tab")
        return False
    run("idb", "ui", "tap", "--udid", UDID, str(hit[0]), str(hit[1]))
    time.sleep(wait)
    return True


def clear_popups(settle=0):
    """The widget guide shows once on first launch (1.1 shows it late); a link asks to open the app.
    Returns False if an Open prompt would not go away and was cancelled."""
    ok = True
    deadline = time.time() + settle
    for _ in range(6):
        if find("Open in", exact=False) and find("Open", exact=True):
            log("INFO", "system asked to open the link in the app: Open")
            tap("Open", exact=True, wait=3)
            if find("Open in", exact=False):
                run("idb", "ui", "key", "--udid", UDID, "40")  # Return picks Open, the default
                time.sleep(3)
            if find("Open in", exact=False):
                log("INFO", "the Open prompt stayed up: Cancel")
                tap("Cancel", exact=True, wait=2, required=False)
                ok = False
        elif find("Add the Widget", exact=True) and find("Done", exact=True):
            log("INFO", "widget guide showed: Done")
            tap("Done", exact=True, wait=2)
        elif time.time() < deadline:
            time.sleep(2)
        else:
            return ok
    return ok


def find(text, exact=False):
    for e in describe():
        lab = e.get("AXLabel") or ""
        if (lab == text) if exact else (text.lower() in lab.lower()):
            return e
    return None


def tap(text, exact=False, wait=2.0, required=True):
    e = find(text, exact)
    if not e:
        if required:
            log("FAIL", f"no element '{text}' to tap")
        return False
    f = e["frame"]
    run("idb", "ui", "tap", "--udid", UDID, str(int(f["x"] + f["width"] / 2)), str(int(f["y"] + f["height"] / 2)))
    time.sleep(wait)
    return True


def expect(text, what):
    if find(text):
        log("PASS", what)
        return True
    log("FAIL", f"{what} (no '{text}' on screen)")
    return False


def launch(wait=9):
    run("xcrun", "simctl", "terminate", UDID, BUNDLE)
    r = run("xcrun", "simctl", "launch", UDID, BUNDLE)
    if r.returncode != 0:
        log("FAIL", f"launch: {r.stderr.strip()[:200]}")
    time.sleep(wait)
    alive = run("xcrun", "simctl", "spawn", UDID, "launchctl", "list").stdout
    log("PASS" if BUNDLE in alive else "FAIL", "app is running after launch")
    clear_popups()


def swipe_down():
    run("idb", "ui", "swipe", "--udid", UDID, "200", "300", "200", "900", "--duration", "0.3")
    time.sleep(1.5)


def today():
    """Gets past the face-down card and today's question, whichever shows."""
    clear_popups(settle=6)
    shot("today-first-look")
    for _ in range(6):
        card = find("Today's fact, face down")
        if not card:
            break
        log("INFO", "today's fact arrived face down")
        tap("Today's fact, face down", wait=2.5)
        shot("pack-open")
        for _ in range(4):  # taps advance the reveal until it is put away
            e = next((e for e in describe() if (e.get("AXLabel") or "").startswith("#")), None)
            if not e:
                break
            tap(e["AXLabel"], exact=True, wait=2.0, required=False)
        shot("pack-done")
    answers = [e for e in describe() if (e.get("AXLabel") or "").startswith("Answer: ")]
    if answers:
        log("INFO", f"today's question shows {len(answers)} answers")
        shot("question")
        tap(answers[0]["AXLabel"], exact=True, wait=4)
        shot("answered")
        if any(l.endswith(", the answer") or l.endswith(", your answer") or l.startswith("Answered: ")
               for l in labels()):
            log("PASS", "answering shows the result")
        else:
            log("FAIL", "no result after answering")
        today_rest()
    shot("today")


def today_rest():
    # 1.2 opens the card after answering: get past it again.
    for _ in range(3):
        if not find("Today's fact, face down"):
            return
        tap("Today's fact, face down", wait=3)
        for _ in range(4):
            e = next((e for e in describe() if (e.get("AXLabel") or "").startswith("#")), None)
            if not e:
                break
            tap(e["AXLabel"], exact=True, wait=2, required=False)
        shot("pack-after-answer")


def tabs():
    for name in ["Explore", "Saved", "Search"]:
        if tab(name):
            shot(f"tab-{name.lower()}")
            log("PASS", f"{name} tab opens")
    tab("Today", wait=2)


def past_and_about():
    if tap("Past facts", wait=2.5):
        shot("past-facts")
        log("PASS", "Past facts opens")
        tap("Back", wait=1.5, required=False) or tab("Today", wait=1.5)
    if tap("About Intermezzos", wait=2.5):
        shot("about")
        expect("Version", "About shows the version")
        expect("Daily fact", "About shows the reminder setting")
        if not tap("Done", exact=True, required=False):
            swipe_down()


def open_fact_and_save():
    clear_popups(settle=6)  # a sheet on top makes the link prompt stick
    for attempt in range(2):
        run("xcrun", "simctl", "openurl", UDID, f"intermezzo://fact/{FACT}")
        time.sleep(3)
        if clear_popups():
            break
        clear_popups(settle=4)
    time.sleep(2)
    shot("widget-link-fact")
    expect("What the source says", "a widget link opens the fact page") or expect("Source", "a widget link opens the fact page")
    if nav_tap("Remove from Saved", press=False):
        log("INFO", "the fact was already saved from an earlier run")
    elif nav_tap("Save"):
        log("PASS", "Save on the fact page")
    else:
        log("FAIL", "could not find Save on the fact page")
    shot("after-save")
    if not nav_tap("Remove from Saved", press=False):
        log("FAIL", "Save button did not turn into Remove from Saved")
    else:
        log("PASS", "Save button turned into Remove from Saved")
    run("idb", "ui", "key", "--udid", UDID, "41")  # escape closes a menu if one is open
    tab("Saved")
    shot("saved-after-save")
    saved_has_fact()


def saved_has_fact():
    labs = " ".join(labels()).lower()
    if "dram" in labs or "capacitor" in labs:
        log("PASS", "the saved fact is on Saved")
    else:
        log("FAIL", "the saved fact is not on Saved")


def explore_count():
    tab("Explore")
    shot("explore-collection")
    labs = labels()
    log("INFO", "Explore labels: " + " | ".join(l for l in labs if l)[:600])


def crashes():
    home = os.path.expanduser("~/Library/Logs/DiagnosticReports")
    found = [f for f in (os.listdir(home) if os.path.isdir(home) else []) if "intermezzo" in f.lower()]
    log("FAIL" if found else "PASS", f"crash reports: {found or 'none'}")


if SCENARIO == "fresh":
    launch(12); today(); tabs(); past_and_about(); open_fact_and_save(); explore_count()
elif SCENARIO == "upgrade-before":
    launch(12); today(); open_fact_and_save(); explore_count()
elif SCENARIO == "upgrade-after":
    launch(12); today(); explore_count(); tab("Saved"); shot("saved-after-upgrade"); saved_has_fact(); tabs(); past_and_about()
elif SCENARIO == "relaunch":
    launch(10); shot("relaunch"); tab("Saved"); shot("saved-after-relaunch"); saved_has_fact(); explore_count()
elif SCENARIO == "dark":
    launch(10); today(); shot("dark-today"); tabs(); open_fact_and_save()
crashes()
