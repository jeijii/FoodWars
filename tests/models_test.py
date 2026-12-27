#!/usr/bin/env python3
"""Drives the model maker the way Claude does: python3 tests/models_test.py. Leaves nothing behind."""
import base64
import json
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
NAME, ASSET = "zz_test", "clipboard"
PHOTO = str(ROOT / "assets/textures/crate.webp")
failed = 0
count = 0


def check(what, fine):
    global failed
    print("PASS" if fine else "FAIL", what, flush=True)
    failed += not fine


server = subprocess.Popen([sys.executable, str(ROOT / "tools/model_maker/server.py")], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, encoding="utf-8")


def ask(method, params=None):
    global count
    count += 1
    server.stdin.write(json.dumps({"jsonrpc": "2.0", "id": count, "method": method, "params": params or {}}) + "\n")
    server.stdin.flush()
    return json.loads(server.stdout.readline())


def call(tool, **given):
    r = ask("tools/call", {"name": tool, "arguments": given})["result"]
    words = "\n".join(c["text"] for c in r["content"] if c["type"] == "text")
    return not r.get("isError"), words, [base64.b64decode(c["data"]) for c in r["content"] if c["type"] == "image"]


made = [ROOT / f"assets/models/{ASSET}.res", ROOT / f"assets/textures/model_{ASSET}.webp"]
if made[0].exists() or (ROOT / "models" / NAME).exists():
    sys.exit(f"{ASSET} already has a model of its own, or models/{NAME} exists. Not touching those.")
try:
    hello = ask("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "test", "version": "1"}})["result"]
    check("says hello", hello["protocolVersion"] == "2025-06-18" and "build_model" in hello["instructions"])
    server.stdin.write('{"jsonrpc":"2.0","method":"notifications/initialized"}\nnot json\n')
    check("lists its tools", len(ask("tools/list")["result"]["tools"]) == 10)
    check("turns down methods it does not know", ask("resources/list")["error"]["code"] == -32601)
    fine, words, pictures = call("look_at_photo", photo=PHOTO, area=[0, 0, 0.5, 0.5])
    check("shows a photo", fine and len(pictures) == 1 and pictures[0][:2] == b"\xff\xd8")
    fine, words, _ = call("look_at_photo", photo="/etc/hosts")
    check("only opens pictures", not fine and "not one of" in words)
    check("names cannot leave the folder", not call("build_model", name="../up", recipe={"parts": [{"shape": "box"}]})[0])
    recipe = {"pictures": [{"name": "wood", "photo": PHOTO, "corners": [[0.1, 0.1], [0.9, 0.15], [0.9, 0.9], [0.1, 0.85]], "flatten": 0.5}],
              "parts": [{"shape": "box", "size": [1, 2, 0.2], "at": [0, 1, 0], "picture": "wood"},
                        {"shape": "lathe", "rings": [[0, 0.1], [0.3, 0.05]], "segments": 6, "at": [0.3, 2, 0], "picture": "#ff0000", "mirror": "x"},
                        {"shape": "slab", "outline": [[0, 0], [1, 0], [1, 1], [0.5, 0.6], [0, 1]], "size": [0.5, 0.5], "depth": 0.1, "round": 0.5, "at": [0, 1, 0.2], "picture": "wood"}]}
    fine, words, pictures = call("build_model", name=NAME, recipe=recipe)
    check("builds a model", fine and "1.00 wide, 2.30 tall" in words and "no picture" not in words and len(pictures) == 2)
    folder = ROOT / "models" / NAME
    check("keeps the recipe and a copy for Blender", json.loads(call("read_recipe", name=NAME)[1])["parts"] == recipe["parts"] and (folder / "model.glb").read_bytes()[:4] == b"glTF")
    fine, words, _ = call("build_model", name=NAME, recipe={"parts": [{"shape": "blob"}]})
    check("explains what is wrong with a recipe", not fine and "blob" in words)
    fine, words, _ = call("use_in_game", name=NAME, asset=ASSET)
    check("puts it in the game", fine and all(f.exists() for f in made) and Path(str(made[1]) + ".import").exists())
    fine, words, _ = call("list_assets")
    check("knows what has been replaced", fine and any(line.startswith(ASSET) and "REPLACED" in line for line in words.splitlines()))
    fine, words, _ = call("import_model", name=NAME, file=str(folder / "model.glb"))
    check("reads a glb back in", fine and "1.00 wide, 2.30 tall" in words)
    fine, words, _ = call("remove_from_game", asset=ASSET)
    check("takes it out again", fine and not any(f.exists() for f in made))
finally:
    for f in [*made, Path(str(made[1]) + ".import")]:
        f.unlink(missing_ok=True)
    shutil.rmtree(ROOT / "models" / NAME, ignore_errors=True)
    server.stdin.close()
    server.wait(10)
print(f"{failed} failed")
sys.exit(failed > 0)
