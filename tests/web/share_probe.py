"""Trophy share probe (roadmap A1): the real Web build in headless Chrome emulating an Android phone.

    python tests/web/share_probe.py [--build-dir DIR] [--tap X,Y]

Reaching the result screen with a kill would otherwise need either a real hunt or test code in the game, so the
probe never touches the project: it copies it to a scratch folder, makes that COPY boot into a tiny harness scene
(written here, never added to the repo) that builds a HuntResult with kills and opens res://src/ui/result/result.tscn,
and exports the copy as a Web build.  --build-dir reuses an already exported harness build.

Checks (exit code 0 only if all hold):
  a) navigator.share/canShare stubbed: one tap -> share called with ONE File, type image/png, 1080x1080, and the
     message text "Abati um javali de N kg no Mato Grosso. Duvido você bater! ..." with the page URL.
  b) navigator.share absent: one tap -> a download is started (<a download="trofeu-javali.png"> with a PNG blob).
Saves the result screen screenshot and the generated card PNG under SHOTS_DIR (phone.py).  Stdlib only.
"""
import base64
import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from phone import Phone, ROOT, SHOTS_DIR, SCRATCH  # noqa: E402

HARNESS_GD = """extends Node
## Probe harness (lives only in the scratch copy): a victory with three kills, the heaviest of the local hunter
## (slot 0) 118.4 kg, a heavier one of another slot that must not be picked.

func _ready() -> void:
	var r: HuntResult = HuntResult.new()
	r.outcome = HuntResult.Outcome.VICTORY
	r.map_id = &"mato_grosso"
	r.contract_index = 0
	r.boars_total = 9
	r.crop_health_pct = 83.0
	r.duration_s = 241.0
	var weights: Array = [[62.0, 0], [118.4, 0], [150.0, 1]]
	var type_id: StringName = Data.get_boar_type_ids()[0]
	for entry: Array in weights:
		var k: KillInfo = KillInfo.new()
		k.type_id = type_id
		k.weight_kg = float(entry[0])
		k.killer_slot = int(entry[1])
		k.reward_money = 100
		r.kills.append(k)
		r.money_from_kills += k.reward_money
	r.total_money = r.money_from_kills
	Router.last_result = r
	Router.goto(ScenePaths.RESULT)
"""
HARNESS_TSCN = """[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://share_harness.gd" id="1"]

[node name="ShareHarness" type="Node"]
script = ExtResource("1")
"""

# Default tap: the "Compartilhar troferu" button under the kill list (css px of the 844x390 phone).
DEFAULT_TAP = (190.0, 322.0)

STUB_SHARE_JS = r"""
(() => {
  window.__shareCalls = [];
  Object.defineProperty(navigator, 'canShare', {configurable: true, value: () => true});
  Object.defineProperty(navigator, 'share', {configurable: true, value: async (data) => {
    const f = data.files && data.files[0];
    const call = {nfiles: data.files ? data.files.length : 0, text: data.text || '', type: f ? f.type : '',
                  name: f ? f.name : '', size: f ? f.size : 0, b64: ''};
    if (f) {
      const buf = new Uint8Array(await f.arrayBuffer());
      let s = ''; for (let i = 0; i < buf.length; i += 0x8000) s += String.fromCharCode.apply(null, buf.subarray(i, i + 0x8000));
      call.b64 = btoa(s);
    }
    window.__shareCalls.push(call);
  }});
})()
"""
NO_SHARE_JS = r"""
(() => {
  window.__downloads = [];
  Object.defineProperty(navigator, 'share', {configurable: true, value: undefined});
  Object.defineProperty(navigator, 'canShare', {configurable: true, value: undefined});
  const orig = HTMLAnchorElement.prototype.click;
  HTMLAnchorElement.prototype.click = function () {
    if (this.download) {
      const rec = {download: this.download, href: this.href.slice(0, 5), size: 0};
      fetch(this.href).then(r => r.blob()).then(b => { rec.size = b.size; rec.type = b.type; window.__downloads.push(rec); });
      return;
    }
    return orig.call(this);
  };
})()
"""

sys.stdout.reconfigure(encoding="utf-8")
results = []


def record(name, ok, detail=""):
    results.append(ok)
    print(("PASS " if ok else "FAIL ") + name + ("  " + str(detail) if detail else ""), flush=True)


def build_harness_build() -> str:
    """Copies the project to scratch, patches the COPY's main scene and exports it. Returns the build dir."""
    work = os.path.join(SCRATCH, "share_harness_project")
    out = os.path.join(SCRATCH, "share_harness_build")
    shutil.rmtree(work, ignore_errors=True)
    shutil.rmtree(out, ignore_errors=True)
    os.makedirs(out)
    skip = shutil.ignore_patterns(".git", "build", "docs", "tests", "tools", "server", "*.mp4")
    shutil.copytree(ROOT, work, ignore=skip, dirs_exist_ok=True)
    with open(os.path.join(work, "share_harness.gd"), "w", encoding="utf-8") as f:
        f.write(HARNESS_GD)
    with open(os.path.join(work, "share_harness.tscn"), "w", encoding="utf-8") as f:
        f.write(HARNESS_TSCN)
    proj = os.path.join(work, "project.godot")
    text = open(proj, encoding="utf-8").read()
    text = text.replace('run/main_scene="res://src/ui/boot/boot.tscn"', 'run/main_scene="res://share_harness.tscn"')
    open(proj, "w", encoding="utf-8").write(text)
    cmd = ["sh", os.path.join(ROOT, "tools", "godot.sh"), "--headless", "--path", work,
           "--export-release", "Web", os.path.join(out, "index.html")]
    print("exporting harness build ...", flush=True)
    subprocess.run(cmd, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return out


def png_size(data: bytes):
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        return None
    return struct.unpack(">II", data[16:24])


def wait_for(p: Phone, expr: str, timeout: float = 20.0):
    end = time.time() + timeout
    while time.time() < end:
        v = p.js(expr)
        if v:
            return v
        time.sleep(0.25)
    return None


def run(tap):
    results_dir = os.path.join(SHOTS_DIR)
    os.makedirs(results_dir, exist_ok=True)
    for case in ("share", "download"):
        p = Phone("share_" + case, query="")
        try:
            p.start()
            record(f"[{case}] game loaded", p.wait_game_loaded())
            time.sleep(9.0)  # result screen + the card pre-render (prerender_delay_s plus a few frames)
            p.js(STUB_SHARE_JS if case == "share" else NO_SHARE_JS)
            ready = wait_for(p, "!!(window.__trophyShare && window.__trophyShare.file)", 30.0)
            record(f"[{case}] File staged in the page before any tap", bool(ready))
            info = p.js("window.__trophyShare ? JSON.stringify({type: window.__trophyShare.file.type, name: window.__trophyShare.file.name, size: window.__trophyShare.file.size, text: window.__trophyShare.text}) : null")
            print("   staged:", info)
            print("   screenshot:", p.shot(f"result_{case}"))
            p.tap(*tap)
            time.sleep(2.0)
            if case == "share":
                calls = p.js("JSON.stringify(window.__shareCalls)") or "[]"
                calls = json.loads(calls)
                record("[share] navigator.share called once", len(calls) == 1, f"calls={len(calls)}")
                if calls:
                    c = calls[0]
                    png = base64.b64decode(c["b64"]) if c["b64"] else b""
                    dims = png_size(png)
                    record("[share] exactly 1 file, image/png", c["nfiles"] == 1 and c["type"] == "image/png", f"{c['nfiles']} {c['type']}")
                    record("[share] file name trofeu-javali.png", c["name"] == "trofeu-javali.png", c["name"])
                    record("[share] PNG is 1080x1080", dims == (1080, 1080), f"{dims}, {len(png)} bytes")
                    url = p.js("window.location.origin + window.location.pathname")
                    expect = f"Abati um javali de 118 kg no Mato Grosso. Duvido você bater! \U0001F417 Jogue: {url}"
                    record("[share] message text", c["text"] == expect, repr(c["text"]))
                    card = os.path.join(results_dir, "trophy_card_generated.png")
                    with open(card, "wb") as f:
                        f.write(png)
                    print("   card saved:", card)
            else:
                downs = json.loads(p.js("JSON.stringify(window.__downloads)") or "[]")
                record("[download] one download started", len(downs) == 1, f"downloads={downs}")
                if downs:
                    record("[download] trofeu-javali.png, blob PNG", downs[0]["download"] == "trofeu-javali.png"
                           and downs[0].get("type") == "image/png" and downs[0]["size"] > 1000, downs[0])
            print("   after tap:", p.shot(f"after_{case}"))
        finally:
            p.stop()


def main():
    build = None
    tap = DEFAULT_TAP
    args = sys.argv[1:]
    while args:
        a = args.pop(0)
        if a == "--build-dir":
            build = args.pop(0)
        elif a == "--tap":
            x, y = args.pop(0).split(",")
            tap = (float(x), float(y))
    if build is None:
        build = build_harness_build()
    os.environ["JAVALI_BUILD_DIR"] = build
    import phone  # phone.BUILD_DIR was read at import: patch the module value
    phone.BUILD_DIR = build
    run(tap)
    ok = all(results)
    print("RESULT:", sum(results), "passed,", len(results) - sum(results), "failed")
    sys.exit(0 if ok else 1)


if __name__ == "__main__":
    main()
