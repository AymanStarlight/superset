#!/usr/bin/env python3
"""Turns the raw exercise drawings into the app's pictures.

Run from the repo root:  python3 design/exercises/generate.py [name ...]
Without names it draws every picture the library asks for. Needs resvg and ImageMagick
(brew install resvg imagemagick).

The drawings come from github.com/bryllim/workout-guide: white lines, 512 units wide, several poses
per exercise. They're fetched into build/ when needed. Each picture shows the start and end pose side
by side, as two layers that the app colors itself: the lines, and the body behind them. The body isn't
in the drawings. It's everything the lines close off from the outside, so some air gets filled too,
such as the space between two arms and a bar. AIR lists those spots by hand; look at a new picture
to find them. To look at all of them at once, see build/pictures-*.png afterwards.
"""
import json
import pathlib
import re
import subprocess
import sys
import tempfile
import urllib.request
from concurrent.futures import ThreadPoolExecutor

OUT = pathlib.Path("Superset/Assets.xcassets/Exercises")
LIBRARY = pathlib.Path("Superset/Models/ExerciseLibrary.json")
DRAWINGS = pathlib.Path("build/drawings")
# One fixed version, so a picture never changes by itself.
URL = "https://raw.githubusercontent.com/bryllim/workout-guide/aac599224bb9780305239607ef98540b7e0ce389/packages/workout-guide/assets"

# Most exercises start with drawing 3 and end with drawing 1. These go the other way:
STARTS_WITH_1 = set("""
    back-extension bench-dip bench-press burpee chest-dip close-grip-bench-press decline-bench-press
    decline-dumbbell-press dip dumbbell-bench-press dumbbell-fly dumbbell-overhead-tricep-extension dumbbell-skull-crusher
    front-squat hack-squat hip-adduction-machine incline-bench-press incline-cable-fly incline-dumbbell-press
    incline-push-up leg-press lying-hamstring-walkout overhead-tricep-extension pallof-press pec-deck push-up
    reverse-curl romanian-deadlift shrug single-arm-cable-row skull-crusher smith-machine-bench-press
    smith-machine-squat squat stability-ball-hamstring-curl sumo-deadlift trap-bar-deadlift wall-push-up
    wall-walk wide-push-up wrist-curl wrist-extension
""".split())
# Positions you hold.
ONE_POSE = set("copenhagen-plank dead-hang hollow-body-hold l-sit-hold plank side-plank wall-sit".split())
# Lined up at the bar instead of the floor.
HANGING = set("chin-up neutral-grip-pull-up pull-up towel-pull-up".split())
AIR = {
    "assisted-pistol-squat-1": [(339, 237), (242, 230)],
    "assisted-pistol-squat-3": [(343, 379), (344, 254), (274, 240)],
    "assisted-pull-up-3": [(244, 76)],
    "banded-donkey-kick-1": [(189, 280)],
    "banded-kickback-1": [(368, 293), (188, 299)],
    "banded-kickback-3": [(378, 273)],
    "banded-lat-pulldown-1": [(252, 102)],
    "banded-lat-pulldown-3": [(256, 102)],
    "banded-lateral-walk-1": [(228, 368)],
    "banded-lateral-walk-3": [(262, 348)],
    "banded-squat-1": [(234, 374)],
    "banded-squat-3": [(258, 404), (190, 370)],
    "banded-standing-hip-abduction-1": [(314, 341)],
    "belt-squat-1": [(204, 352)],
    "belt-squat-3": [(201, 377)],
    "bench-press-1": [(223, 145)],
    "cable-kickback-1": [(220, 383)],
    "cable-lateral-raise-1": [(201, 273), (372, 273)],
    "cable-lateral-raise-3": [(217, 266), (349, 272)],
    "cable-standing-hip-abduction-1": [(322, 284), (178, 334)],
    "cable-standing-hip-abduction-3": [(348, 273)],
    "calf-raise-1": [(186, 352), (336, 363)],
    "calf-raise-3": [(186, 354), (334, 362)],
    "captains-chair-knee-raise-1": [(225, 316), (231, 407)],
    "captains-chair-knee-raise-3": [(200, 305), (212, 401), (298, 271)],
    "chest-supported-row-1": [(300, 211), (274, 317), (203, 335)],
    "chest-supported-row-3": [(304, 235), (203, 336), (267, 330)],
    "dead-hang-1": [(259, 68)],
    "decline-bench-press-1": [(292, 202), (189, 326)],
    "decline-dumbbell-press-1": [(191, 328)],
    "diamond-push-up-1": [(333, 310)],
    "diamond-push-up-3": [(361, 302)],
    "dumbbell-bench-press-1": [(215, 145)],
    "hanging-knee-raise-1": [(252, 85)],
    "hanging-knee-raise-3": [(256, 85)],
    "hanging-leg-raise-1": [(252, 85), (379, 205)],
    "hanging-leg-raise-3": [(252, 85)],
    "incline-bench-press-1": [(218, 119)],
    "inverted-row-3": [(252, 102)],
    "l-sit-pull-up-1": [(205, 102), (136, 222)],
    "l-sit-pull-up-3": [(256, 119), (170, 239)],
    "lat-pulldown-3": [(250, 118), (206, 241)],
    "machine-chest-press-1": [(192, 176)],
    "machine-glute-kickback-1": [(230, 318), (351, 320), (168, 307)],
    "machine-glute-kickback-3": [(230, 320), (168, 307)],
    "negative-pull-up-1": [(270, 72)],
    "one-arm-dumbbell-row-1": [(309, 224)],
    "one-arm-dumbbell-row-3": [(319, 234)],
    "overhead-press-1": [(252, 78)],
    "pec-deck-1": [(191, 119), (354, 106)],
    "pec-deck-3": [(219, 102)],
    "pull-up-3": [(225, 90)],
    "push-press-1": [(252, 95)],
    "single-arm-cable-row-1": [(311, 203)],
    "single-leg-calf-raise-1": [(290, 375)],
    "single-leg-calf-raise-3": [(297, 341)],
    "smith-machine-bench-press-1": [(244, 152), (310, 218)],
    "smith-machine-bulgarian-split-squat-1": [(259, 101), (309, 260), (134, 305), (387, 275), (176, 263), (388, 382), (386, 83)],
    "smith-machine-bulgarian-split-squat-3": [(262, 96), (308, 258), (134, 305), (387, 271), (174, 273), (388, 384), (386, 79)],
    "smith-machine-reverse-lunge-1": [(254, 122), (136, 325), (392, 350), (132, 144), (185, 304)],
    "smith-machine-reverse-lunge-3": [(275, 85), (136, 300), (393, 324), (131, 104)],
    "smith-machine-romanian-deadlift-1": [(219, 132), (280, 279), (330, 250), (234, 396)],
    "smith-machine-romanian-deadlift-3": [(188, 85)],
    "smith-machine-split-squat-1": [(261, 119), (391, 327), (149, 300)],
    "smith-machine-split-squat-3": [(263, 92), (390, 304), (147, 304)],
    "step-down-1": [(248, 318)],
    "step-up-1": [(244, 289)],
    "t-bar-row-1": [(307, 315)],
    "t-bar-row-3": [(171, 204), (311, 343)],
    "towel-pull-up-3": [(256, 89)],
    "tricep-kickback-1": [(278, 232)],
    "tricep-kickback-3": [(290, 244)],
    "wall-handstand-push-up-1": [(181, 185)],
    "wide-grip-lat-pulldown-1": [(248, 100), (171, 190), (252, 190)],
    "wide-grip-lat-pulldown-3": [(210, 153), (247, 75)],
}
# Drawings with specks around the lines. Shapes smaller than this many units are left out.
SPECKS = {"arnold-press-3": 7, "cable-front-raise-3": 7, "front-raise-3": 7}
WIDTH, GAP = 343, 16           # points: the narrowest page, without its margins
POSE = (163.5, 200)            # the most room for one pose
# Drawings with bigger gaps in their lines.
GAPS = {"smith-machine-hip-thrust-3": 14}
CLOSES = 9                     # gaps in the lines up to about this many units still count as closed
SCALE = 3                      # pixels per point


def magick(*args):
    return subprocess.run(["magick", *map(str, args)], check=True, capture_output=True, text=True).stdout


def without_specks(path, smallest):
    """Splits the path into its shapes and drops the tiny ones."""
    number = r"-?(?:\d+\.?\d*|\.\d+)(?:e-?\d+)?"
    counts = {"m": 2, "l": 2, "h": 1, "v": 1, "c": 6, "s": 4, "q": 4, "t": 2, "a": 7, "z": 0}
    x = y = start_x = start_y = 0.0
    shapes = []
    for command, rest in re.findall(r"([a-df-zA-Z])([^a-df-zA-Z]*)", path):
        kind, relative = command.lower(), command.islower()
        # An arc's two flags can be glued to the number after them.
        pattern = rf"({number})[\s,]*({number})[\s,]*({number})[\s,]*([01])[\s,]*([01])[\s,]*({number})[\s,]*({number})"
        values = [v for arc in re.findall(pattern, rest) for v in arc] if kind == "a" else re.findall(number, rest)
        if kind == "z":
            x, y = start_x, start_y
            shapes[-1][0].append("z")
        for i in range(0, len(values), counts[kind] or 1):
            v = values[i:i + counts[kind]]
            if kind == "h": x = float(v[0]) + x * relative
            elif kind == "v": y = float(v[0]) + y * relative
            else: x, y = float(v[-2]) + x * relative, float(v[-1]) + y * relative
            if kind == "m" and i == 0:
                start_x, start_y = x, y
                # Absolute, so it doesn't depend on the shape before it.
                shapes.append(([f"M{x:.3f} {y:.3f}"], [], []))
            else:
                shapes[-1][0].append((command if kind != "m" else "l" if relative else "L") + " ".join(v))
            shapes[-1][1].append(x)
            shapes[-1][2].append(y)
    return "".join("".join(d) for d, xs, ys in shapes if max(max(xs) - min(xs), max(ys) - min(ys)) >= smallest)


def fetch(pose):
    file = DRAWINGS / f"{pose}.svg"
    if not file.exists():
        name, number = pose.rsplit("-", 1)
        with urllib.request.urlopen(f"{URL}/{name}/frame-{number}.svg", timeout=30) as answer:
            file.write_bytes(answer.read())
    return file.read_text()


def read(pose, folder):
    """The pose's path, where it sits in its drawing, and a mask of its body. All 1 px per unit."""
    source, lines, mask = folder / f"{pose}.svg", folder / f"{pose}.png", folder / f"{pose}-body.png"
    drawing = fetch(pose)
    path = re.search(r'<path[^>]* d="([^"]+)"', drawing).group(1)
    if pose in SPECKS:
        path = without_specks(path, SPECKS[pose])
    source.write_text(re.sub(r' d="[^"]+"', lambda _: f' d="{path}"', drawing))
    subprocess.run(["resvg", "-w", "512", "-h", "512", source, lines], check=True)
    size, x, y = magick(lines, "-alpha", "extract", "-format", "%@", "info:").split("+")
    box = [int(v) for v in (x, y, *size.split("x"))]
    closes = GAPS.get(pose, CLOSES)
    closed = ["-alpha", "extract", "-bordercolor", "black", "-border", 30,
              "-morphology", "Dilate", f"Disk:{closes / 2}", "-threshold", "50%"]
    outside = ["-draw", "color 0,0 floodfill"]
    air = AIR.get(pose, [])
    # On a line, a spot would empty the whole body.
    if air:
        colors = magick(lines, *closed, "-format", " ".join(f"%[fx:p{{{x + 30},{y + 30}}}]" for x, y in air), "info:")
        on_lines = [spot for spot, color in zip(air, colors.split()) if color != "0"]
        if on_lines:
            sys.exit(f"{pose}: these AIR spots are on a line: {on_lines}")
    for ax, ay in air:
        outside += ["-draw", f"color {ax + 30},{ay + 30} floodfill"]
    magick(lines, *closed, "-fill", "red", *outside,
           "-fill", "white", "+opaque", "red", "-fill", "black", "-opaque", "red", "-colorspace", "gray",
           # A little smaller, so its edge hides under the lines.
           "-morphology", "Erode", f"Disk:{closes / 2 + 0.5}", "-shave", "30x30", "+repage", "-blur", "0x0.6",
           "-alpha", "off", mask)
    return path, box, mask


def save(name, layer, filename, extra):
    folder = OUT / f"{name}.{layer}.imageset"
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "Contents.json").write_text(json.dumps({
        "images": [{"filename": filename, "idiom": "universal", **extra}],
        "info": {"author": "xcode", "version": 1},
        "properties": {"template-rendering-intent": "template"},
    }, indent=2) + "\n")
    return folder / filename


def draw(name, folder):
    numbers = [1] if name in ONE_POSE else [1, 3] if name in STARTS_WITH_1 else [3, 1]
    poses = [read(f"{name}-{n}", folder) for n in numbers]
    widest, tallest = max(b[2] for _, b, _ in poses), max(b[3] for _, b, _ in poses)
    room = POSE[0] if len(poses) > 1 else 230
    scale = min(room / widest, POSE[1] / tallest)
    height = round(tallest * scale)
    step = widest * scale + GAP
    middle = WIDTH / 2 - step * (len(poses) - 1) / 2
    paths, layers = [], []
    for i, (path, (x, y, w, h), mask) in enumerate(poses):
        left = middle + i * step - (x + w / 2) * scale
        top = -y * scale if name in HANGING else height - (y + h) * scale
        paths.append(f'<path fill="#fff" fill-rule="evenodd" transform="translate({left:.2f} {top:.2f}) scale({scale:.4f})" d="{path}"/>')
        size = round(512 * scale * SCALE)
        layers += ["(", mask, "-resize", f"{size}x{size}!", ")", "-geometry",
                   f"{round(left * SCALE):+d}{round(top * SCALE):+d}", "-compose", "Lighten", "-composite"]
    save(name, "lines", "lines.svg", {}).write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{WIDTH}" height="{height}" viewBox="0 0 {WIDTH} {height}">{"".join(paths)}</svg>\n')
    canvas = f"{WIDTH * SCALE}x{height * SCALE}"
    bodies = folder / f"{name}.png"
    magick("-size", canvas, "xc:black", *layers, "-alpha", "off", "-colorspace", "gray", bodies)
    magick("-size", canvas, "xc:white", bodies, "-alpha", "off", "-compose", "CopyOpacity", "-composite",
           "-define", "png:color-type=4", "-strip", save(name, "body", "body.png", {"scale": f"{SCALE}x"}))


def overview(names):
    """All pictures with their names, 40 to a sheet."""
    font = "Superset/DesignSystem/Fonts/Outfit.ttf"
    def tile(name):
        lines, picture = folder / f"{name}-lines.png", folder / f"{name}-tile.png"
        svg = OUT / f"{name}.lines.imageset/lines.svg"
        subprocess.run(["resvg", "-z", "3", svg, lines], check=True)
        magick("(", OUT / f"{name}.body.imageset/body.png", "-fill", "#46474c", "-colorize", "100", ")", lines, "-composite",
               "-background", "#0a0a0d", "-flatten", "-resize", "340x200", "-gravity", "center", "-extent", "360x215",
               "-gravity", "south", "-splice", "0x20", "-font", font, "-pointsize", "15", "-fill", "white",
               "-annotate", "+0+4", name, "-bordercolor", "#333", "-border", "1", picture)
        return picture
    with ThreadPoolExecutor(6) as pool:
        tiles = list(pool.map(tile, names))
    for i in range(0, len(tiles), 40):
        magick("montage", "-font", font, *tiles[i:i + 40], "-tile", "5x", "-geometry", "+0+0", "-background", "#0a0a0d",
               f"build/pictures-{i // 40 + 1}.png")


names = sys.argv[1:] or sorted({e["picture"] for e in json.loads(LIBRARY.read_text()) if "picture" in e})
OUT.mkdir(parents=True, exist_ok=True)
DRAWINGS.mkdir(parents=True, exist_ok=True)
(OUT / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
with tempfile.TemporaryDirectory() as temporary:
    folder = pathlib.Path(temporary)
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(lambda name: draw(name, folder), names))
    overview(names)
print("Drew", len(names), "pictures")
