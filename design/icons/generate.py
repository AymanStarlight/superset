#!/usr/bin/env python3
"""Draws Superset's signature icons as custom SF Symbols.

Run from the repo root:  python3 design/icons/generate.py

Each icon is built from strokes, given as center lines on a 100-unit grid
(y points down, 0,0 is the middle). At 20pt text, 5 units = 1pt. Every icon is
drawn at three weights; iOS blends between them to match the text's weight.
"""
import json
import pathlib

OUT = pathlib.Path("Superset/Assets.xcassets/Icons")
WEIGHTS = {"Ultralight": 4, "Regular": 8.5, "Black": 16}  # stroke widths
COLUMNS = {"Ultralight": 560, "Regular": 1400, "Black": 2240}
BASELINE, CAPLINE = 696, 625.541
MIDDLE = (BASELINE + CAPLINE) / 2
# We draw only the small size, and iOS enlarges it by this much for the default
# (medium) size. Shrinking by the same amount keeps 5 units = 1pt.
MEDIUM = 1.27
K = 0.5523  # how far a Bezier handle sits to draw a quarter circle


def line(x1, y1, x2, y2, flat_start=False):
    """A straight stroke with round ends. flat_start cuts the first end square."""
    def draw(w):
        r = w / 2
        length = ((x2 - x1) ** 2 + (y2 - y1) ** 2) ** 0.5
        ux, uy = (x2 - x1) / length, (y2 - y1) / length  # along the line
        nx, ny = -uy, ux  # across it
        def p(x, y, a, n):
            return (x + (a * ux + n * nx) * r, y + (a * uy + n * ny) * r)
        s, e = (x1, y1), (x2, y2)
        path = [
            ("M", p(*s, 0, -1)), ("L", p(*e, 0, -1)),
            ("C", p(*e, K, -1), p(*e, 1, -K), p(*e, 1, 0)),
            ("C", p(*e, 1, K), p(*e, K, 1), p(*e, 0, 1)),
            ("L", p(*s, 0, 1)),
        ]
        return path if flat_start else path + [
            ("C", p(*s, -K, 1), p(*s, -1, K), p(*s, -1, 0)),
            ("C", p(*s, -1, -K), p(*s, -K, -1), p(*s, 0, -1)),
        ]
    return draw


def arch(radius, top, foot, flip=1):
    """Half a chain link: a half circle on two legs. flip=-1 turns it over."""
    def draw(w):
        r, o, i = w / 2, radius + w / 2, radius - w / 2
        c = top + radius  # center of the half circle
        path = [
            ("M", (-o, foot)), ("L", (-o, c)),
            ("C", (-o, c - K * o), (-K * o, c - o), (0, c - o)),
            ("C", (K * o, c - o), (o, c - K * o), (o, c)),
            ("L", (o, foot)),
            ("C", (o, foot + K * r), (radius + K * r, foot + r), (radius, foot + r)),
            ("C", (radius - K * r, foot + r), (i, foot + K * r), (i, foot)),
            ("L", (i, c)),
            ("C", (i, c - K * i), (K * i, c - i), (0, c - i)),
            ("C", (-K * i, c - i), (-i, c - K * i), (-i, c)),
            ("L", (-i, foot)),
            ("C", (-i, foot + K * r), (-radius + K * r, foot + r), (-radius, foot + r)),
            ("C", (-radius - K * r, foot + r), (-o, foot + K * r), (-o, foot)),
        ]
        return [(cmd, *[(x, y * flip) for x, y in pts]) for cmd, *pts in path]
    return draw


def bracket(half, closed, open, radius):
    """Three sides of a box with round corners, from y=closed to flat ends at y=open."""
    def draw(w):
        h, d = w / 2, 1 if open > closed else -1
        turn = closed + d * radius  # where the sides end and the corners begin
        def side(offset, back):
            reach, x = radius + offset, half - radius
            quarter = [(reach, 0), (reach, K * reach), (K * reach, reach), (0, reach)]
            left = [(-x - a, turn - d * b) for a, b in quarter]
            right = [(x + a, turn - d * b) for a, b in reversed(quarter)]
            points = [(-half - offset, open), *left, *right, (half + offset, open)]
            return points[::-1] if back else points
        def draw_side(points, start):
            a, l0, l1, l2, l3, r0, r1, r2, r3, b = points
            return [(start, a), ("L", l0), ("C", l1, l2, l3), ("L", r0), ("C", r1, r2, r3), ("L", b)]
        path = draw_side(side(h, False), "M") + draw_side(side(-h, True), "L")
        # Overlapping shapes must all run clockwise, or iOS cuts a hole where they meet.
        return [(cmd, *[(x * d, y) for x, y in pts]) for cmd, *pts in path]
    return draw


def ring(radius, x=0, y=0):
    """A circle. The inside runs the other way round, which cuts it out."""
    def draw(w):
        def circle(r, d):
            k = K * r
            return [("M", (r, 0)), ("C", (r, d * k), (k, d * r), (0, d * r)), ("C", (-k, d * r), (-r, d * k), (-r, 0)),
                    ("C", (-r, -d * k), (-k, -d * r), (0, -d * r)), ("C", (k, -d * r), (r, -d * k), (r, 0))]
        path = circle(radius + w / 2, 1) + [("Z",)] + circle(radius - w / 2, -1)
        return [(cmd, *[(px + x, py + y) for px, py in pts]) for cmd, *pts in path]
    return draw


# Our arrow, pointing down. The other directions are this one, turned.
ARROW = [(0, -40, 0, 40), (-43, -3, 0, 40), (0, 40, 43, -3)]
HALVES = [arch(23, -46, -9), arch(23, -46, -9, flip=-1)]
# name: (strokes, line thickness compared to the other icons)
ICONS = {
    "icon.arrow.right": ([line(y1, x1, y2, x2) for x1, y1, x2, y2 in ARROW], 1.3),
    "icon.arrow.up": ([line(x1, -y1, x2, -y2) for x1, y1, x2, y2 in ARROW], 1.3),
    # The two halves of the box overlap a little, so no seam shows.
    "icon.bars": ([line(-30, 38, -30, 4), line(0, 38, 0, -45), line(30, 38, 30, -16)], 1),
    "icon.calendar": ([
        bracket(38, -32, 7, 10), bracket(38, 42, 3, 10), line(-38, -7, 38, -7),
        line(-17, -44, -17, -22), line(17, -44, 17, -22),
    ], 0.87),
    "icon.check": ([line(-40, 2, -13, 29), line(-13, 29, 40, -29)], 1),
    "icon.clock": ([ring(46), line(0, 1, 0, -28), line(0, 1, 20, 11)], 0.87),
    # The dot is a line that goes nowhere: only its round ends.
    "icon.info": ([ring(46), line(0, -2, 0, 21), line(0, -20, 0, -19.9)], 0.87),
    "icon.search": ([ring(37, -5, -5), line(22, 22, 43, 43)], 1),
    "icon.close": ([line(*stroke) for stroke in ARROW], 1.3),
    "icon.sliders": ([
        line(-40, -20, -14, -20), line(-14, -36, -14, -4), line(6, -20, 40, -20),
        line(-40, 20, -6, 20), line(14, 4, 14, 36), line(14, 20, 40, 20),
    ], 1),
    "icon.trash": ([
        line(-41, -27, 41, -27), bracket(18, -45.5, -27, 8), bracket(32.5, 46, -27, 8.5),
    ], 0.87),
    "icon.replace": ([
        line(-23, -22.7, 41, -22.7, flat_start=True), line(22.3, -41.4, 41, -22.7), line(41, -22.7, 22.3, -4),
        line(23, 22.7, -41, 22.7, flat_start=True), line(-22.3, 4, -41, 22.7), line(-41, 22.7, -22.3, 41.4),
    ], 0.87),
    # An outlined pencil, pointing down to the left.
    "icon.pencil": ([
        line(-40.8, 40.8, -34.85, 14.45), line(-34.85, 14.45, 17.85, -38.25), line(17.85, -38.25, 38.25, -17.85),
        line(38.25, -17.85, -14.45, 34.85), line(-14.45, 34.85, -40.8, 40.8),
    ], 0.87),
    "icon.superset.off": (HALVES, 1),
    "icon.superset.on": (HALVES + [line(0, -23, 0, 23)], 1),
}


def svg(strokes, thickness):
    shapes, margins = [], []
    for weight, width in WEIGHTS.items():
        w = width * thickness
        d, xs = [], []
        for stroke in strokes:
            for cmd, *points in stroke(w):
                points = [(x / MEDIUM, y / MEDIUM) for x, y in points]
                xs += [x for x, _ in points]
                d.append(cmd + " ".join(f"{x:.3f} {y:.3f}" for x, y in points))
            d.append("Z")
        x0 = COLUMNS[weight]
        shapes.append(f'<g id="{weight}-S" transform="matrix(1 0 0 1 {x0} {MIDDLE:.3f})"><path d="{"".join(d)}"/></g>')
        for side, x in (("left", min(xs) - 6), ("right", max(xs) + 6)):
            margins.append(f'<line id="{side}-margin-{weight}-S" style="fill:none;stroke:#00AEEF;stroke-width:0.5;" x1="{x0 + x:.3f}" x2="{x0 + x:.3f}" y1="600" y2="720"/>')
    guides = "".join(
        f'<line id="{name}-{size}" style="fill:none;stroke:#27AAE1;stroke-width:0.5;" x1="263" x2="3036" y1="{y + dy}" y2="{y + dy}"/>'
        for size, dy in (("S", 0), ("M", 430), ("L", 860)) for name, y in (("Baseline", BASELINE), ("Capline", CAPLINE)))
    return (
        '<?xml version="1.0" encoding="UTF-8"?>\n<svg version="1.1" xmlns="http://www.w3.org/2000/svg" width="3300" height="2200">\n'
        '<g id="Notes"><rect id="artboard" style="fill:white;opacity:1" width="3300" height="2200"/>'
        '<text id="template-version" style="font-size:13;text-anchor:end;" transform="matrix(1 0 0 1 3036 1933)">Template v.3.0</text></g>\n'
        f'<g id="Guides">{guides}{"".join(margins)}</g>\n<g id="Symbols">{"".join(reversed(shapes))}</g>\n</svg>\n')


INFO = {"author": "xcode", "version": 1}
OUT.mkdir(parents=True, exist_ok=True)
(OUT / "Contents.json").write_text(json.dumps({"info": INFO}, indent=2) + "\n")
for name, (strokes, thickness) in ICONS.items():
    folder = OUT / f"{name}.symbolset"
    folder.mkdir(exist_ok=True)
    (folder / f"{name}.svg").write_text(svg(strokes, thickness))
    (folder / "Contents.json").write_text(json.dumps({"info": INFO, "symbols": [{"filename": f"{name}.svg", "idiom": "universal"}]}, indent=2) + "\n")
print("Drew", ", ".join(ICONS))
