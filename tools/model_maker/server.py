#!/usr/bin/env python3
"""Lets Claude make models for Food Wars out of photos. An MCP server over stdin and stdout.

Claude looks at a photo, works out the shapes, and says which piece of the photo goes where. Godot cuts, builds and
draws it (maker.gd). A full set of photos all round one thing can be scanned instead, on a Mac (scan.swift).
Needs nothing but Python 3.9 and Godot 4.8. Claude Code finds this through .mcp.json in the project folder.
"""
import base64
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import threading
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent
MODELS = ROOT / "models"
PHOTOS = {".jpg", ".jpeg", ".png", ".webp", ".heic", ".heif"}
VERSIONS = ["2025-11-25", "2025-06-18", "2025-03-26", "2024-11-05"]

INSTRUCTIONS = """Makes low-poly, photo-textured models for the game Food Wars, in the style of its customers: 100 to
2,000 triangles, one 512x512 picture cut from real photos, hard readable silhouettes, chunky rather than detailed.

With one to a few photos:
1. look_at_photo, then again with area to zoom in, to read off corners. If a photo shows people or number plates, leave them out of the cuts.
2. show_asset for the thing being replaced, for its size and which way it faces.
3. build_model with a recipe. Compare the views to the photo, fix what is off, and build again. Two to four rounds is normal.
4. Show the user, and use_in_game when they are happy (or straight away if they asked for that).
With 20 or more photos taken all the way round one thing: scan_photos, scan_progress until it is done, then use_in_game.
A file from Blender or a download: import_model."""

RECIPE = """Units are metres. x is right, y is up, and the FRONT faces +Z, towards the viewer.

{"pictures": [
   {"name": "front", "photo": "~/Pictures/bin.jpg", "corners": [[0.21,0.30],[0.78,0.31],[0.76,0.88],[0.23,0.87]], "flatten": 0.5},
   {"name": "lid", "color": "#2d4a33"}],
 "parts": [
   {"shape": "box", "size": [1.7,1.0,1.0], "at": [0,0.6,0], "front": "front", "picture": "lid"}],
 "shine": 0.1}

PICTURES. corners: top-left, top-right, bottom-right, bottom-left of the piece, 0 to 1 over the whole photo; a slanted piece is
straightened. Leave corners out for the whole photo. flatten 0 to 1 evens out light and shadow (0.3 to 0.6 is usual, since the
game adds its own). brightness multiplies. detail is its share of the sheet (default 1; 2 for a label, 0.3 for a plain side).
A color instead of a photo makes a plain picture. Anywhere a picture is named, a color like "#884422" also works.
Cut tightly, inside the edges, so no background shows. Reuse one picture on many parts.

PARTS. All take: at [x,y,z] (the middle of the part), turn [x,y,z] in degrees, scale, picture (the default for every side),
mirror "x" (also adds its mirror image; "xz" makes four, for legs and wheels), copies [{"at":..,"turn":..}],
smooth (degrees; edges sharper than this stay hard, default 45).
- box: size [w,h,d]; taper [x,z] scales the top; pictures front, back, left, right, sides, top, bottom.
- lathe: round things. rings [[height, radius, radius_front_to_back?, shift_x?, shift_z?], ...] bottom to top; segments 6 to 12;
  square 0 to 1 makes it boxier; axis "x" lays it down left to right (a sausage, rings then run left to right);
  pictures: picture (or sides), top, bottom. The picture is seen from the front, and again from the back.
  wrap "around" rolls it all the way round, for a label or a pattern.
- slab: outline [[u,v],...] traced over its picture (0 to 1, v DOWN), 6 to 24 points; size [w,h]; depth;
  round 0 to 1 puffs up the edges (food, cushions, leaves); pictures front, back, sides. The best shape for anything odd with a clear outline.
- tube: path [[x,y,z],...], radius (or a list, one per point), segments 3 to 8. Handles, hoses, straws, stalks.
- mesh: points [[x,y,z],...], faces [[a,b,c,d?],...] anticlockwise from outside; from "front", "side", "top" or "each".
shine 0 to 1 for the whole model: 0 cloth, 0.45 food, 0.55 metal."""


def text(what, required=()):
    return {"type": "object", "properties": what, "required": list(required)}


STR, NUM, YES = {"type": "string"}, {"type": "number"}, {"type": "boolean"}
NAME = {"type": "string", "description": "Short name for the model: small letters, digits and _."}
XYZ = {"type": "array", "items": {"type": "number"}, "minItems": 3, "maxItems": 3}

TOOLS = [
    {"name": "list_assets", "description": "Everything in the game that a model can take the place of, with its size, and whether it already has been. Also lists the models made so far.",
     "inputSchema": text({}), "annotations": {"readOnlyHint": True}},
    {"name": "show_asset", "description": "Pictures of something in the game as it looks now, from five sides and next to a customer.",
     "inputSchema": text({"asset": STR, "original": {"type": "boolean", "description": "Show the built-in one, even if it has been replaced."}}, ["asset"]), "annotations": {"readOnlyHint": True}},
    {"name": "look_at_photo", "description": "Shows a photo from the user's disk the right way up (jpg, png, webp, and HEIC on a Mac), with a grid of positions from 0 to 1 for cutting pieces out. Use area to zoom in: the grid keeps counting over the whole photo.",
     "inputSchema": text({"photo": {"type": "string", "description": "Path to the photo. ~ works."}, "area": {"type": "array", "items": {"type": "number"}, "minItems": 4, "maxItems": 4, "description": "left, top, right, bottom, 0 to 1"}, "grid": {"type": "boolean", "description": "Default true."}}, ["photo"]), "annotations": {"readOnlyHint": True}},
    {"name": "build_model", "description": "Builds a model from a recipe and shows it in the game's light. Building the same name again replaces it. Nothing in the game changes until use_in_game.\n\n" + RECIPE,
     "inputSchema": text({"name": NAME, "recipe": text({"pictures": {"type": "array", "items": {"type": "object"}}, "parts": {"type": "array", "items": {"type": "object"}, "minItems": 1}, "shine": NUM}, ["parts"])}, ["name", "recipe"])},
    {"name": "read_recipe", "description": "The recipe a model was built from, to change it.", "inputSchema": text({"name": NAME}, ["name"]), "annotations": {"readOnlyHint": True}},
    {"name": "scan_photos", "description": "Mac only. Turns 20 to 100 photos, taken all the way round ONE thing that does not move, into a model. Takes one to ten minutes in the background: follow it with scan_progress. Good photos overlap a lot, are sharp and evenly lit, and go round at two or three heights. Shiny, see-through and plain things scan badly: use build_model for those.",
     "inputSchema": text({"name": NAME, "folder": {"type": "string", "description": "Folder with only those photos in it."}, "triangles": {"type": "integer", "description": "Default 1500."}, "background": {"type": "boolean", "description": "Keep what is around it as well. Default false. Try true if the scan comes out with pieces missing."}}, ["name", "folder"])},
    {"name": "scan_progress", "description": "How far a scan is. Waits up to 45 seconds for news. When the scan is done, this builds the model and shows it.",
     "inputSchema": text({"name": NAME}, ["name"])},
    {"name": "import_model", "description": "Brings in a model made elsewhere (glb, gltf or obj; from Blender, export as glb), thins it out and puts its pictures on one 512x512 sheet.",
     "inputSchema": text({"name": NAME, "file": STR, "triangles": {"type": "integer", "description": "Default 1500. Only ever made fewer."}, "shine": NUM}, ["name", "file"])},
    {"name": "use_in_game", "description": "Puts a model in the place of an asset, scaled to fit where the old one was. Its front ends up facing the way the asset's front did. Can be undone with remove_from_game.",
     "inputSchema": text({"name": NAME, "asset": STR, "turn": {**XYZ, "description": "Degrees, if it faces the wrong way. [0,90,0] is a quarter turn, [90,0,0] tips it over."}, "scale": {"type": "number", "description": "Default 1, which just fits."}, "stretch": {"type": "boolean", "description": "Fill the old one's size exactly, even if that changes the proportions."}}, ["name", "asset"])},
    {"name": "remove_from_game", "description": "Brings back the built-in version of an asset. The model itself is kept.", "inputSchema": text({"asset": STR}, ["asset"])},
]


class Problem(Exception):
    """Something to tell Claude about, rather than a crash."""


# --- Helpers ---

def godot():
    found = os.environ.get("GODOT") or shutil.which("godot") or shutil.which("godot4")
    places = ["/Applications/Godot.app/Contents/MacOS/Godot", str(Path.home() / "Applications/Godot.app/Contents/MacOS/Godot")]
    local = os.environ.get("LOCALAPPDATA")
    if local:
        places += [str(p) for p in sorted(Path(local, "Microsoft/WinGet/Packages").glob("GodotEngine.GodotEngine_*/Godot_v4*_win64.exe"), reverse=True)]
    for place in [found, *places]:
        if place and Path(place).exists():
            return place
    raise Problem("Cannot find Godot. Install it, or set the environment variable GODOT to where it is.")


def named(name):
    if not re.fullmatch(r"[a-z0-9_]{1,40}", str(name)):
        raise Problem("Names are small letters, digits and _, such as street_bin.")
    return name


def existing(path, kinds=None):
    p = Path(str(path)).expanduser()
    if not p.is_absolute():
        p = ROOT / p
    if not p.exists():
        raise Problem(f"There is nothing at {p}.")
    if kinds and p.suffix.lower() not in kinds:
        raise Problem(f"{p.name} is not one of: {', '.join(sorted(kinds))}.")
    return p


def orientation(path):
    """Phones store photos as the sensor saw them, with a note about which way up it was held. This reads the note."""
    try:
        data = Path(path).read_bytes()[:200000]
        if data[:2] != b"\xff\xd8":
            return 1
        at = 2
        while at + 4 < len(data) and data[at] == 0xFF:
            kind, size = data[at + 1], struct.unpack(">H", data[at + 2:at + 4])[0]
            if kind == 0xE1 and data[at + 4:at + 10] == b"Exif\0\0":
                t = data[at + 10:at + 2 + size]
                e = "<" if t[:2] == b"II" else ">"
                start = struct.unpack(e + "I", t[4:8])[0]
                for i in range(struct.unpack(e + "H", t[start:start + 2])[0]):
                    entry = start + 2 + i * 12
                    if struct.unpack(e + "H", t[entry:entry + 2])[0] == 0x0112:
                        value = struct.unpack(e + "H", t[entry + 8:entry + 10])[0]
                        return value if 1 <= value <= 8 else 1
            if kind == 0xDA:
                break
            at += 2 + size
    except (OSError, struct.error, IndexError):
        pass
    return 1


def readable(photo, folder):
    """A file Godot can open, and which way up it is."""
    p = existing(photo, PHOTOS)
    if p.suffix.lower() in (".heic", ".heif"):
        if not shutil.which("sips"):
            raise Problem("HEIC photos can only be read on a Mac. Save it as JPG first.")
        out = Path(folder) / (p.stem + ".jpg")
        done = subprocess.run(["sips", "-s", "format", "jpeg", str(p), "--out", str(out)], capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if done.returncode or not out.exists():
            raise Problem(f"Could not convert {p.name}: {done.stderr.strip()[:200]}")
        p = out
    return str(p), orientation(p)


def run(args, seconds):
    try:
        return subprocess.run(args, capture_output=True, text=True, errors="replace", timeout=seconds, stdin=subprocess.DEVNULL)
    except subprocess.TimeoutExpired:
        raise Problem(f"Godot took more than {seconds} seconds, so it was stopped.")


def take_in():
    """Godot has to import new files once before the game can use them."""
    run([godot(), "--headless", "--path", str(ROOT), "--import"], 180)


def work(job):
    """Has maker.gd do something. Returns what it said and the pictures it took."""
    if not (ROOT / ".godot" / "global_script_class_cache.cfg").exists():
        take_in()
    MODELS.mkdir(exist_ok=True)
    (MODELS / ".gdignore").touch()  # Godot need not import what is in there
    with tempfile.TemporaryDirectory() as folder:
        if job["do"] == "photo":
            job["file"], job["orientation"] = readable(job["file"], folder)
        ready = {}
        for i, picture in enumerate(job.get("recipe", {}).get("pictures", [])):
            if "photo" in picture:
                if picture["photo"] not in ready:
                    sub = Path(folder, str(i))
                    sub.mkdir()
                    ready[picture["photo"]] = readable(picture["photo"], sub)
                picture["file"], picture["orientation"] = ready[picture["photo"]]
        job["answer"] = str(Path(folder, "answer.json"))
        note = Path(folder, "job.json")
        note.write_text(json.dumps(job), encoding="utf-8")
        done = run([godot(), "--path", str(ROOT), "--resolution", "64x64", "--audio-driver", "Dummy", "res://tools/model_maker/maker.tscn", "--", str(note)], 120)
        if not Path(job["answer"]).exists():
            wrong = [line for line in (done.stdout + done.stderr).splitlines() if "ERROR" in line or "at:" in line]
            raise Problem("Godot could not finish that.\n" + "\n".join(wrong[:8]))
        said = json.loads(Path(job["answer"]).read_text(encoding="utf-8"))
        if not said["ok"]:
            raise Problem(said["text"])
        return [said["text"]] + [Path(p).read_bytes() for p in said["images"]]


# --- Tools ---

def list_assets(_):
    out = work({"do": "list"})
    made = sorted(p.parent.name for p in MODELS.glob("*/model.res"))
    return ["Sizes in metres.\n" + out[0] + "\n\nModels made so far: " + (", ".join(made) or "none")]


def show_asset(a):
    return work({"do": "show", "asset": named(a["asset"]), "original": bool(a.get("original"))})


def look_at_photo(a):
    return work({"do": "photo", "file": a["photo"], "area": a.get("area", [0, 0, 1, 1]), "grid": a.get("grid", True)})


def build_model(a):
    name, recipe = named(a["name"]), a["recipe"]
    if isinstance(recipe, str):
        recipe = json.loads(recipe)
    for picture in recipe.get("pictures", []):
        if "photo" not in picture and "color" not in picture:
            raise Problem(f"Picture \"{picture.get('name')}\" needs a photo or a color.")
        if "corners" in picture and (len(picture["corners"]) != 4 or any(len(c) != 2 for c in picture["corners"])):
            raise Problem(f"Picture \"{picture.get('name')}\" needs four corners, each [x, y].")
    keep = json.dumps(recipe, indent=1)  # before the paths to temporary files go in
    out = work({"do": "build", "name": name, "recipe": recipe})
    home = str(Path.home())
    (MODELS / name / "recipe.json").write_text(keep.replace(home, "~"), encoding="utf-8")
    return out


def read_recipe(a):
    p = MODELS / named(a["name"]) / "recipe.json"
    if not p.exists():
        raise Problem("There is no recipe for that. Scanned and imported models do not have one.")
    return [p.read_text(encoding="utf-8")]


def import_model(a):
    file = existing(a["file"], {".glb", ".gltf", ".obj"})
    out = work({"do": "import", "name": named(a["name"]), "file": str(file), "triangles": a.get("triangles", 1500), "shine": a.get("shine", 0)})
    (MODELS / a["name"] / "recipe.json").unlink(missing_ok=True)
    return out


def use_in_game(a):
    asset = named(a["asset"])
    out = work({"do": "install", "name": named(a["name"]), "asset": asset, "turn": a.get("turn", [0, 0, 0]), "scale": a.get("scale", 1), "stretch": bool(a.get("stretch"))})
    take_in()
    out[0] += f"\nSaved as assets/models/{asset}.res and assets/textures/model_{asset}.webp. Commit both, and everyone who pulls sees it. The next start of the game shows it."
    return out


def remove_from_game(a):
    asset = named(a["asset"])
    files = [ROOT / f"assets/models/{asset}.res", ROOT / f"assets/textures/model_{asset}.webp", ROOT / f"assets/textures/model_{asset}.webp.import"]
    if not files[0].exists():
        raise Problem(f"{asset} has not been replaced.")
    for f in files:
        f.unlink(missing_ok=True)
    take_in()
    return [f"{asset} looks like it used to again."]


# --- Scanning ---

scans = {}  # name -> {process, folder, lines, news}


def scanner():
    if sys.platform != "darwin" or not shutil.which("swiftc"):
        raise Problem("Scanning needs a Mac with Apple's command line tools (xcode-select --install). Use build_model with a few of the photos instead.")
    source = HERE / "scan.swift"
    program = ROOT / ".godot" / "model_maker_scan"
    if not program.exists() or program.stat().st_mtime < source.stat().st_mtime:
        program.parent.mkdir(exist_ok=True)
        done = subprocess.run(["swiftc", "-parse-as-library", "-O", str(source), "-o", str(program)], capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if done.returncode:
            raise Problem("Could not build the scanner:\n" + done.stderr[-800:])
    return program


def scan_photos(a):
    name = named(a["name"])
    folder = existing(a["folder"])
    photos = [p for p in folder.iterdir() if p.suffix.lower() in PHOTOS] if folder.is_dir() else []
    if len(photos) < 10:
        raise Problem(f"There are {len(photos)} photos in there. A scan needs at least 10, better 20 to 100. With fewer, use build_model.")
    if name in scans and scans[name]["process"].poll() is None:
        raise Problem("That one is still being scanned.")
    out = tempfile.mkdtemp(prefix="food_wars_scan_")
    process = subprocess.Popen([str(scanner()), str(folder), out, str(int(a.get("triangles", 1500))), "all" if a.get("background") else "mask"],
                               stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, stdin=subprocess.DEVNULL, text=True)
    scan = {"process": process, "folder": out, "lines": [], "ended": threading.Event(), "triangles": int(a.get("triangles", 1500))}

    def listen():
        for line in process.stdout:
            scan["lines"].append(line.strip())
        process.wait()
        scan["ended"].set()

    threading.Thread(target=listen, daemon=True).start()
    scans[name] = scan
    return [f"Scanning {len(photos)} photos. Ask scan_progress for {name}."]


def scan_progress(a):
    name = named(a["name"])
    if name not in scans:
        raise Problem("There is no scan with that name going on. They stop when Claude is closed.")
    scan = scans[name]
    ended = scan["ended"].wait(45)
    notes = [line[5:] for line in scan["lines"] if line.startswith("note ")]
    if not ended:
        done = [line[9:] for line in scan["lines"] if line.startswith("progress ")]
        return [f"{done[-1] if done else 0}% done."]
    files = list(Path(scan["folder"]).glob("*.obj"))
    wrong = [line[6:] for line in scan["lines"] if line.startswith("error ")]
    try:
        if not files:
            raise Problem("The scan did not work out: " + ("; ".join(wrong) or "no reason given") + "\n" + "\n".join(notes[:10])
                          + "\nMore photos with more overlap help, or background true. Otherwise use build_model with the best few photos.")
        out = import_model({"name": name, "file": str(files[0]), "triangles": scan["triangles"]})
        out[0] += "\nA scan does not know its real size or which side is the front: use_in_game fits it to the asset, and turn sets the direction."
        if notes:
            out[0] += f"\n{len(notes)} notes about photos, the first: {notes[0]}"
        return out
    finally:
        shutil.rmtree(scan["folder"], ignore_errors=True)
        del scans[name]


# --- MCP ---

def answer(message):
    method, params = message.get("method"), message.get("params") or {}
    if method == "initialize":
        asked = params.get("protocolVersion")
        return {"protocolVersion": asked if asked in VERSIONS else VERSIONS[0], "capabilities": {"tools": {}},
                "serverInfo": {"name": "food-wars-models", "version": "1.0"}, "instructions": INSTRUCTIONS}
    if method == "ping":
        return {}
    if method == "tools/list":
        return {"tools": TOOLS}
    if method == "tools/call":
        tool = next((t for t in TOOLS if t["name"] == params.get("name")), None)
        if tool is None:
            raise LookupError(f"No tool called {params.get('name')}")
        given = params.get("arguments") or {}
        missing = [k for k in tool["inputSchema"]["required"] if k not in given]
        try:
            if missing:
                raise Problem("Missing: " + ", ".join(missing))
            out = globals()[tool["name"]](given)
        except Problem as why:
            return {"content": [{"type": "text", "text": str(why)}], "isError": True}
        except Exception as why:  # a mistake in here should not take the whole server down
            return {"content": [{"type": "text", "text": f"{type(why).__name__}: {why}"}], "isError": True}
        return {"content": [{"type": "text", "text": part} if isinstance(part, str) else
                            {"type": "image", "data": base64.b64encode(part).decode(), "mimeType": "image/jpeg"} for part in out]}
    raise NotImplementedError(method)


def main():
    out = open(os.dup(1), "w", encoding="utf-8", newline="\n")
    os.dup2(2, 1)  # nothing else may write there
    for line in open(0, encoding="utf-8"):
        try:
            message = json.loads(line)
        except ValueError:
            continue
        if not isinstance(message, dict) or "id" not in message or "method" not in message:
            continue  # only a notification
        reply = {"jsonrpc": "2.0", "id": message["id"]}
        try:
            reply["result"] = answer(message)
        except NotImplementedError:
            reply["error"] = {"code": -32601, "message": "Method not found"}
        except LookupError as why:
            reply["error"] = {"code": -32602, "message": str(why)}
        out.write(json.dumps(reply) + "\n")
        out.flush()
    for scan in scans.values():
        scan["process"].kill()


if __name__ == "__main__":
    main()
