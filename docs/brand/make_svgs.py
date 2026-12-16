#!/usr/bin/env python3
"""Makes TellMac's brand SVGs from one set of measurements (DECISIONS.md D-020).

The mark is two quote marks. Each is a ball of radius R with a tail: an outer arc (radius 2.1 R) from the
ball's right side down to the tip, an inner arc (radius 1.5 R) back up to the ball, then round the ball.
Coordinates are in Apple's 1024-point icon canvas, where the icon's shape fills 100…924.

    python3 docs/brand/make_svgs.py            # writes the SVGs next to this file
    python3 docs/brand/make_svgs.py --swift    # prints the mark as cubic Béziers for SetupViews.swift

Then docs/brand/make-icons.sh turns the SVGs into PNGs and AppIcon.icns.
"""
import math, os, sys

HERE = os.path.dirname(os.path.abspath(__file__))
BLACK, WHITE, SIGNAL = "#000000", "#F5F5F7", "#FF9F0A"
R = 102.0
GAP = 217.6  # distance between the two balls' centres

# --- one quote mark, as arcs ---
def points(cx, cy, r=R):
    p = lambda x, y: (cx + x * r, cy + y * r)
    return p(1, 0), p(-0.6, 1.95), p(-0.225, 0.974)  # start (ball's right side), tip, back on the ball

def arc_path(cx, cy, r=R):
    s, t, b = points(cx, cy, r)
    f = lambda q: f"{q[0]:.2f} {q[1]:.2f}"
    return (f"M{f(s)} A{2.1*r:.2f} {2.1*r:.2f} 0 0 1 {f(t)} "
            f"A{1.5*r:.2f} {1.5*r:.2f} 0 0 0 {f(b)} A{r:.2f} {r:.2f} 0 1 1 {f(s)} Z")

# --- the same arcs as cubic Béziers (SVG 1.1 implementation notes F.6.5, circles only) ---
def arc_beziers(p1, p2, rad, large, sweep):
    (x1, y1), (x2, y2) = p1, p2
    dx, dy = (x1 - x2) / 2, (y1 - y2) / 2
    q = dx * dx + dy * dy
    rr = max(rad, math.sqrt(q))
    co = (-1 if large == sweep else 1) * math.sqrt(max(0.0, (rr * rr - q) / q))
    cx, cy = co * dy + (x1 + x2) / 2, -co * dx + (y1 + y2) / 2
    a1, a2 = math.atan2(y1 - cy, x1 - cx), math.atan2(y2 - cy, x2 - cx)
    d = a2 - a1
    if sweep and d < 0: d += 2 * math.pi
    if not sweep and d > 0: d -= 2 * math.pi
    n = max(1, math.ceil(abs(d) / (math.pi / 2) - 1e-9))
    step, out, a = d / n, [], a1
    k = 4 / 3 * math.tan(step / 4)
    for _ in range(n):
        b = a + step
        out.append(((cx + rr * (math.cos(a) - k * math.sin(a)), cy + rr * (math.sin(a) + k * math.cos(a))),
                    (cx + rr * (math.cos(b) + k * math.sin(b)), cy + rr * (math.sin(b) - k * math.cos(b))),
                    (cx + rr * math.cos(b), cy + rr * math.sin(b))))
        a = b
    return out

def beziers(cx, cy, r=R):
    s, t, b = points(cx, cy, r)
    return s, arc_beziers(s, t, 2.1 * r, 0, 1) + arc_beziers(t, b, 1.5 * r, 0, 0) + arc_beziers(b, s, r, 1, 1)

# --- placing the pair: centred on the canvas by its true outline ---
def outline_box(centres):
    xs, ys = [], []
    for cx, cy in centres:
        s, segs = beziers(cx, cy)
        prev = s
        for c1, c2, e in segs:
            for i in range(41):
                u = i / 40
                x = (1-u)**3*prev[0] + 3*(1-u)**2*u*c1[0] + 3*(1-u)*u*u*c2[0] + u**3*e[0]
                y = (1-u)**3*prev[1] + 3*(1-u)**2*u*c1[1] + 3*(1-u)*u*u*c2[1] + u**3*e[1]
                xs.append(x); ys.append(y)
            prev = e
    return min(xs), min(ys), max(xs), max(ys)

def centred_marks():
    first = [(0.0, 0.0), (GAP, 0.0)]
    x0, y0, x1, y1 = outline_box(first)
    ox, oy = 512 - (x0 + x1) / 2, 512 - (y0 + y1) / 2
    return [(x + ox, y + oy) for x, y in first]

MARKS = centred_marks()

def marks(first, second, transform=""):
    t = f' transform="{transform}"' if transform else ""
    return (f'<g{t}><path d="{arc_path(*MARKS[0])}" fill="{first}"/>'
            f'<path d="{arc_path(*MARKS[1])}" fill="{second}"/></g>')

# --- the icon's shape: a superellipse (n = 5), close to Apple's continuous-corner icon shape ---
def squircle(cx=512, cy=512, a=412, n=5, steps=720):
    pts = []
    for i in range(steps):
        t = 2 * math.pi * i / steps
        c, s = math.cos(t), math.sin(t)
        pts.append((cx + a * math.copysign(abs(c) ** (2 / n), c), cy + a * math.copysign(abs(s) ** (2 / n), s)))
    return "M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in pts) + " Z"

def svg(body, w=1024, h=1024, vb=None):
    vb = vb or f"0 0 {w} {h}"
    return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="{vb}">\n{body}\n</svg>\n'

def write(name, text):
    with open(os.path.join(HERE, name), "w") as f:
        f.write(text)
    print("wrote", name)

def main():
    shadow = ('<defs><filter id="shadow" x="-10%" y="-10%" width="120%" height="125%" color-interpolation-filters="sRGB">'
              '<feGaussianBlur in="SourceAlpha" stdDeviation="12"/><feOffset dy="10"/>'
              '<feComponentTransfer><feFuncA type="linear" slope="0.30"/></feComponentTransfer>'
              '<feMerge><feMergeNode/><feMergeNode in="SourceGraphic"/></feMerge></filter></defs>')
    write("icon.svg", svg(f'{shadow}<path d="{squircle()}" fill="{BLACK}" filter="url(#shadow)"/>\n{marks(WHITE, SIGNAL)}'))
    # The icon for use beside text (the README's heading): the shape only, cropped tight, without the shadow.
    write("icon-inline.svg", svg(f'<path d="{squircle()}" fill="{BLACK}"/>\n{marks(WHITE, SIGNAL)}', 824, 824, "100 100 824 824"))

    # Layers for Apple's Icon Composer (macOS 26 and later): full-bleed canvas, the system applies the shape.
    os.makedirs(os.path.join(HERE, "layers"), exist_ok=True)
    full = f"translate({-100 * 1024 / 824:.4f} {-100 * 1024 / 824:.4f}) scale({1024 / 824:.6f})"
    write("layers/background.svg", svg(f'<rect width="1024" height="1024" fill="{BLACK}"/>'))
    write("layers/foreground.svg", svg(marks(WHITE, SIGNAL, full)))

    x0, y0, x1, y1 = outline_box(MARKS)
    pad = 6
    vb = f"{x0 - pad:.2f} {y0 - pad:.2f} {x1 - x0 + 2 * pad:.2f} {y1 - y0 + 2 * pad:.2f}"
    w, h = x1 - x0 + 2 * pad, y1 - y0 + 2 * pad
    write("mark-dark.svg", svg(marks(WHITE, SIGNAL), round(w), round(h), vb))   # on dark backgrounds
    write("mark-light.svg", svg(marks(BLACK, SIGNAL), round(w), round(h), vb))    # on light backgrounds

    # Menu-bar template: one colour (black) on transparent, 18 × 18 points; macOS tints it.
    side = max(x1 - x0, y1 - y0) * 18 / 16  # the mark spans 16 of 18 points
    cx, cy = (x0 + x1) / 2, (y0 + y1) / 2
    write("menubar-template.svg", svg(marks("#000", "#000"), 18, 18, f"{cx - side/2:.2f} {cy - side/2:.2f} {side:.2f} {side:.2f}"))

def swift():
    """The two marks as Béziers, in units of the icon's shape (0…1 across 100…924)."""
    n = lambda q: f"(x: {(q[0] - 100) / 824:.5f}, y: {(q[1] - 100) / 824:.5f})"
    for i, (cx, cy) in enumerate(MARKS):
        s, segs = beziers(cx, cy)
        print(f"    // quote mark {i + 1}")
        print(f"    [{n(s)},")
        print(",\n".join(f"     {n(c1)}, {n(c2)}, {n(e)}" for c1, c2, e in segs) + "],")

if __name__ == "__main__":
    swift() if "--swift" in sys.argv else main()
