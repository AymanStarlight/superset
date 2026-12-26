#!/usr/bin/env python3
"""Turns the raw exercise drawings into the app's pictures.

Run from the repo root:  python3 design/exercises/generate.py [name ...]
Needs resvg and ImageMagick (brew install resvg imagemagick).

The drawings in source/ come from github.com/bryllim/workout-guide: white lines, 512 units wide,
several poses per exercise. Each picture shows the start and end pose side by side, as two layers
that the app colors itself: the lines, and the body behind them. The body isn't in the drawings.
It's everything the lines close off from the outside, so some air gets filled too, such as the
space between two arms and a bar. AIR lists those spots by hand; look at a new picture to find them.
"""
import json
import pathlib
import re
import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor

HERE = pathlib.Path(__file__).parent
OUT = pathlib.Path("Superset/Assets.xcassets/Exercises")

# Start and end pose. "top" lines them up at the bar instead of the floor.
PICTURES = {
    "arnold-press": ([3, 1], "floor"),
    "incline-bench-press": ([1, 3], "floor"),
    "lat-pulldown": ([3, 1], "floor"),
    "leg-press": ([1, 3], "floor"),
    "plank": ([1], "floor"),
    "pull-up": ([3, 1], "top"),
    "push-up": ([1, 3], "floor"),
    "romanian-deadlift": ([1, 3], "floor"),
    "squat": ([1, 3], "floor"),
}
AIR = {
    "incline-bench-press-1": [(215, 158)],
    "lat-pulldown-3": [(250, 115), (198, 165), (179, 150)],
    "pull-up-3": [(225, 90)],
}
# Drawings with specks around the lines. Shapes smaller than this many units are left out.
SPECKS = {"arnold-press-3": 7}
WIDTH, GAP = 343, 16           # points: the narrowest page, without its margins
POSE = (163.5, 200)            # the most room for one pose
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


def read(pose, folder):
    """The pose's path, where it sits in its drawing, and a mask of its body (2 px per unit)."""
    source, lines, mask = folder / f"{pose}.svg", folder / f"{pose}.png", folder / f"{pose}-body.png"
    drawing = (HERE / f"source/{pose}.svg").read_text()
    path = re.search(r'<path[^>]* d="([^"]+)"', drawing).group(1)
    if pose in SPECKS:
        path = without_specks(path, SPECKS[pose])
    source.write_text(re.sub(r' d="[^"]+"', f' d="{path}"', drawing))
    subprocess.run(["resvg", "-w", "1024", "-h", "1024", source, lines], check=True)
    size, x, y = magick(lines, "-alpha", "extract", "-format", "%@", "info:").split("+")
    box = [int(v) / 2 for v in (x, y, *size.split("x"))]
    outside = ["-draw", "color 0,0 floodfill"]
    for ax, ay in AIR.get(pose, []):
        outside += ["-draw", f"color {ax * 2 + 60},{ay * 2 + 60} floodfill"]
    magick(lines, "-alpha", "extract", "-bordercolor", "black", "-border", 60,
           "-morphology", "Dilate", f"Disk:{CLOSES}", "-threshold", "50%", "-fill", "red", *outside,
           "-fill", "white", "+opaque", "red", "-fill", "black", "-opaque", "red", "-colorspace", "gray",
           # A little smaller, so its edge hides under the lines.
           "-morphology", "Erode", f"Disk:{CLOSES + 1}", "-shave", "60x60", "+repage", "-blur", "0x1", "-alpha", "off", mask)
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
    numbers, align = PICTURES[name]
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
        top = -y * scale if align == "top" else height - (y + h) * scale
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
    print("Drew", name)


OUT.mkdir(parents=True, exist_ok=True)
(OUT / "Contents.json").write_text(json.dumps({"info": {"author": "xcode", "version": 1}}, indent=2) + "\n")
with tempfile.TemporaryDirectory() as temporary:
    with ThreadPoolExecutor(6) as pool:
        list(pool.map(lambda name: draw(name, pathlib.Path(temporary)), sys.argv[1:] or PICTURES))
