#!/usr/bin/env python3
"""Draws the app icon: the superset link, as a layered icon for Icon Composer.

Run from the repo root:  python3 design/icons/app_icon.py

The parts are plain white shapes. iOS adds the light on the edges and the shadow, and
makes the dark, clear and tinted versions. Open Superset/AppIcon.icon in Icon Composer
to look at them; change the drawing here.
"""
import json
import pathlib

OUT = pathlib.Path("Superset/AppIcon.icon")
MIDDLE = 512  # of the 1024 canvas
# The same link as icon.superset.on (generate.py). Its lines are a bit further apart, or
# they'd run together at the size of the home screen.
STROKE = 72
RADIUS = 158    # of the half circles, to the middle of the stroke
CENTER = 128    # of the half circles, above and below the middle
FOOT = 58       # where the legs end, above and below the middle
BAR = 142       # half the length of the bar


def half(up):
    """Half a chain link: a half circle on two legs with round ends."""
    o, i, r = RADIUS + STROKE / 2, RADIUS - STROKE / 2, STROKE / 2
    y = lambda distance: MIDDLE - distance if up else MIDDLE + distance
    sweep = 1 if up else 0
    x = lambda distance: MIDDLE + distance
    return (
        f'<path d="M{x(-o)} {y(FOOT)}V{y(CENTER)}A{o} {o} 0 0 {sweep} {x(o)} {y(CENTER)}V{y(FOOT)}'
        f'A{r} {r} 0 0 {sweep} {x(i)} {y(FOOT)}V{y(CENTER)}A{i} {i} 0 0 {1 - sweep} {x(-i)} {y(CENTER)}V{y(FOOT)}'
        f'A{r} {r} 0 0 {sweep} {x(-o)} {y(FOOT)}Z"/>')


def bar():
    return (f'<rect x="{MIDDLE - STROKE / 2}" y="{MIDDLE - BAR}" width="{STROKE}" height="{2 * BAR}" rx="{STROKE / 2}"/>')


def gray(top, bottom):
    return {"linear-gradient": [f"extended-gray:{value:.5f},1.00000" for value in (top, bottom)]}


# From light at the top to a little darker at the bottom, as if lit from above.
LAYERS = [("top", half(True), gray(1, 0.95)), ("bar", bar(), gray(1, 0.9)), ("bottom", half(False), gray(0.93, 0.86))]

(OUT / "Assets").mkdir(parents=True, exist_ok=True)
for name, shape, _ in LAYERS:
    (OUT / "Assets" / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024" fill="#fff">{shape}</svg>\n')
(OUT / "icon.json").write_text(json.dumps({
    "fill": {"solid": "extended-gray:0.03500,1.00000"},
    "groups": [{
        "layers": [{"name": name, "image-name": f"{name}.svg", "fill": fill, "glass": True} for name, _, fill in LAYERS],
        "shadow": {"kind": "neutral", "opacity": 0.5},
        "specular": True,
        "translucency": {"enabled": False, "value": 0.5},
    }],
    "supported-platforms": {"squares": ["iOS"]},
}, indent=2) + "\n")
print("Drew", OUT)
