#!/usr/bin/env python3
"""Builds what opens a house: assets/building/openings.glb with small and wide windows of timber
and stone, their shutters, panes of thin hide, the window for a roof, the open frame of a porch,
the railing, and the gables for steep roofs.

Walls are made as in build_building.py: along X, outside at +Z, each board with its own number.
The sizes of the windows are written down once more in the parts (data/building, `window`).
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, merge, prim, rot, tex, unit
from build_crafted import V, moved, rope, wound, wrap
from build_building import C, S, STONE, beam, block, board, cladding, pole, sawn
from build_home import mirrored
from glb import Builder

q = np.random.default_rng
T = .30
# Width, lower and upper end of the hole.
WIDE, SMALL, USUAL = (1.72, 1.0, 1.8), (.52, 1.35, 1.75), (.84, 1.0, 1.8)
STONE_WIDE, STONE_SMALL = (1.72, .97, 1.85), (.52, 1.30, 1.75)
# Half the hole in a roof, across and along its slope.
SKY = (.36, .42)


def stretched():
    """Hide scraped so thin that the light comes through: pale, with veins and thicker spots."""
    r = q(77); n = lambda k, soft: np.asarray(Image.fromarray((r.random((k, k))*255).astype(np.uint8)).resize((512, 512), Image.BICUBIC).filter(ImageFilter.GaussianBlur(soft)), float)/255; y, x = np.mgrid[0:512, 0:512]/512
    veins = np.clip(1-np.abs(np.sin((x*1.1+y*.5+n(6, 3)*.55)*9+n(14, 2)*2.4))*9, 0, 1)*np.clip(n(9, 4)*2.6-1., 0, 1); a = .80+.16*(n(5, 8)-.5)+.09*(n(60, 1)-.5)-.10*veins; rim = np.clip(np.maximum(np.abs(x-.5), np.abs(y-.5))*2-.86, 0, 1)*1.6
    return Image.fromarray(((V(.92, .80, .58)*(a-rim*.35)[..., None]+V(-.02, -.05, -.07)*veins[..., None])*255).clip(0, 255).astype(np.uint8))


def sheet(w, h, y, z, sag=.012, n=7):
    """One skin of hide, a little loose in the middle. Seen from both sides."""
    m = Mesh(); u = np.linspace(0, 1, n); P = np.array([(-w/2+w*i, y-h/2+h*j, z-sag*np.sin(i*np.pi)*np.sin(j*np.pi)) for j in u for i in u]); U = np.array([(i, 1-j) for j in u for i in u]); t = np.array([f for j in range(n-1) for i in range(n-1) for f in ((j*n+i, j*n+i+1, (j+1)*n+i), (j*n+i+1, (j+1)*n+i+1, (j+1)*n+i))]); dx = sag*np.pi*np.array([np.cos(i*np.pi)*np.sin(j*np.pi)/w for j in u for i in u]); dy = sag*np.pi*np.array([np.sin(i*np.pi)*np.cos(j*np.pi)/h for j in u for i in u]); N = unit(np.column_stack([dx, dy, np.ones(len(P))])); return m.add(P, N, U, wound(P, N, t))


def pane(r, w, low, high, z=-.035, bars=0):
    """A frame that sits in the hole from the room's side, with hide laced into it."""
    h, y = high-low, (low+high)/2; b = .045; wood = merge(*[board(r, (w, b, .034), (0, y+s*(h/2-b/2), z), 0, .004, None, .5) for s in (-1, 1)], *[board(r, (b, h-2*b, .034), (s*(w/2-b/2), y, z), 1, .004, None, .5) for s in (-1, 1)], *[board(r, (.03, h-2*b, .026), (x, y, z), 1, .004, None, .5) for x in np.linspace(-w/2, w/2, bars+2)[1:-1]])
    # The lacing goes round the frame, over the edge of the hide.
    lace = []
    for s in (-1, 1):
        for x in np.arange(-w/2+.05, w/2-.02, .075): lace.append(rope([(x, y+s*(h/2-b-.012), z+.004), (x+.012, y+s*(h/2-b+.006), z+.021), (x+.03, y+s*(h/2-.012), z+.022)], .0028))
        for yy in np.arange(low+.05, high-.02, .075): lace.append(rope([(s*(w/2-b-.012), yy, z+.004), (s*(w/2-b+.006), yy+.012, z+.021), (s*(w/2-.012), yy+.03, z+.022)], .0028))
    return wood, sheet(w-2*b+.012, h-2*b+.012, y, z), merge(*lace)


def leaf(r, w, h):
    """A shutter like the one in build_home.py, for another size of window."""
    n = max(round(w/.148), 2); each = w/n
    return [("plank", merge(*[board(r, (each-.003, h, .026), (.004+each*(i+.5), 0, 0), 1, .004) for i in range(n)])), ("beam", merge(*[board(r, (w-.01, .075 if h > .7 else .05, .022), (w/2, y, -.023), 0, .004, None, .5) for y in (-h*.34, h*.34)])), ("cord", merge(*[wrap((.006, y, -.012), .017, .05, 5, (0, 1, 0), .0042) for y in (-h*.34, h*.34)]))]


def build():
    b = Builder(); wood_nor = tex("raw_plank_wall/nor_gl.jpg", 1024); plank = tex("raw_plank_wall/diffuse.jpg", 1024); stone_nor = tex("rustic_stone_wall_02/nor_gl.jpg", 1024)
    M = {"plank": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "beam": b.material("beams", graded(plank, (.66, .58, .50), .60, .62), wood_nor, .9),
         "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "end": b.material("cut_end", end_grain(q(3)), rough=.9),
         "stone": b.material("masonry", graded(tex("rustic_stone_wall_02/diffuse.jpg", 1024), (.94, .97, 1.02), .55, .86), stone_nor, .92),
         "hide": b.material("stretched_hide", stretched(), rough=.6, double=True), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1))}
    WALLS = ("wide_window_wall", "small_window_wall", "gable_steep", "gable_steep_peak")
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k], numbers=k == "plank" and name in WALLS) for k, m in parts])
    def frame(r, high, posts): return [beam(r, (C-.02, .09, .10), (0, .045, -.035), 0), beam(r, (C-.02, .09, .10), (0, high-.045, -.035), 0)]+[beam(r, (.08, high-.18, .08), (x, high/2, -.035), 1) for x in posts]
    # ---- windows in boards
    for name, seed, (w, low, high), posts, bars in (("wide_window_wall", 105, WIDE, (), (-.29, .29)), ("small_window_wall", 106, SMALL, (-.6, .6), (0.,))):
        r = q(seed); h, y = high-low, (low+high)/2; jamb = w/2+.03
        P(name, ("plank", cladding(r, 2*S, [(-w/2, w/2, low, high)])), ("beam", merge(*frame(r, 2*S, posts), *[beam(r, (.07, h+.14, .15), (s*jamb, y, .0), 1) for s in (-1, 1)], *[beam(r, (w+.22, .07, .17), (0, yy, .005), 0) for yy in (low-.035, high+.035)], *[beam(r, (.035, h, .035), (x, y, .0), 1) for x in bars], *([beam(r, (w, .035, .035), (0, y, .001), 0)] if h > .6 else []), *([beam(r, (.08, low-.19, .08), (x, low/2+.045, -.035), 1) for x in (-.45, .45)] if not posts else []))))
    # ---- windows in stone
    def pierced(x, y0, y1): return merge(*[block(*a) for a in [((C/2-x, 2*S, T), (-(x+C/2)/2, S, 0)), ((C/2-x, 2*S, T), ((x+C/2)/2, S, 0)), ((2*x, 2*S-y1, T), (0, (2*S+y1)/2, 0)), ((2*x, y0, T), (0, y0/2, 0))]])
    for name, seed, (w, low, high), bars in (("stone_wide_window_wall", 112, STONE_WIDE, (-.29, .29)), ("stone_small_window_wall", 113, STONE_SMALL, (0.,))):
        r = q(seed); x = w/2+.03; h, y = high-low, (low+high)/2
        P(name, ("stone", pierced(x, low, high)), ("beam", merge(beam(r, (w+.46, .13, T+.03), (0, high+.05, 0), 0), beam(r, (w+.14, .05, T+.10), (0, low, 0), 0), *[beam(r, (.05, h-.06, .08), (xx, y, 0), 1) for xx in (-w/2, *bars, w/2)], *([beam(r, (w, .04, .05), (0, y, .001), 0)] if h > .6 else []))))
    # ---- their shutters, for the hinge at X 0, and as pairs for pictures
    for name, seed, (w, low, high) in (("wide", 121, WIDE), ("small", 122, SMALL)):
        parts = leaf(q(seed), w/2+.02, high-low+.12); P("shutter_"+name, *parts); P("shutters_"+name, *[(k, moved(m if s < 0 else mirrored(m), at=(s*(w/2+.03), (low+high)/2, 0))) for k, m in parts for s in (-1, 1)])
    # ---- panes. One size fits timber and stone, a little is left at the sides.
    for name, seed, (w, low, high), bars in (("pane", 131, USUAL, 0), ("pane_wide", 132, WIDE, 2), ("pane_small", 133, SMALL, 0)): P(name, *zip(("beam", "hide", "cord"), pane(q(seed), w, low, high, bars=bars)))
    # ---- a window in a roof, lying flat: X across, Z along the slope, Y out of it. The roof below it has a hole.
    r = q(141); x, z = SKY; low, high = -.085, .225; wall = .032
    curb = merge(*[board(r, (2*x+2*wall, high-low, wall), (0, (low+high)/2, s*(z+wall/2)), 0, .005, None, .4) for s in (-1, 1)], *[board(r, (wall, high-low, 2*z), (s*(x+wall/2), (low+high)/2, 0), 2, .005, None, .4) for s in (-1, 1)])
    rim = merge(*[board(r, (2*x+.16, .026, .075), (0, high+.012, s*(z+.012)), 0, .005) for s in (-1, 1)], *[board(r, (.075, .026, 2*z-.05), (s*(x+.012), high+.012, 0), 2, .005) for s in (-1, 1)])
    flat = rot([1, 0, 0], -np.pi/2); wood, skin, lace = pane(r, 2*x-.01, -z+.005, z-.005, z=high-.03, bars=1)
    P("roof_window", ("plank", rim), ("beam", merge(curb, moved(wood, flat))), ("hide", moved(skin, flat)), ("cord", moved(lace, flat)))
    # ---- the open frame of a porch: a beam on its posts, held by two braces
    r = q(151); lean = np.arctan2(.62, .56); long = np.hypot(.62, .56); top = merge(beam(r, (C-.02, .15, .13), (0, 2*S-.075, 0), 0), *[board(r, (long, .075, .06), (s*.86, 2*S-.15-.29, 0), 0, .008, rot([0, 0, 1], -s*lean), .5) for s in (-1, 1)]); P("open_frame", ("beam", top)); P("open_frame_shown", ("beam", merge(top, *[board(r, (.15, 2*S, .15), (s*C/2, S, 0), 1, .014, None, .5) for s in (-1, 1)])))
    # ---- a railing of peeled poles between posts, with a rail for the hand
    r = q(152); rail = board(r, (C-.02, .045, .105), (0, .965, 0), 0, .010, None, .4); poles = [pole(r, (x, .16, 0), (x+r.normal(0, .012), .945, 0), .021, .006, 7) for x in np.linspace(-C/2, C/2, 10)[1:-1]]; low = merge(rail, beam(r, (C-.06, .06, .06), (0, .14, 0), 0)); bark = merge(*[p[0] for p in poles]); P("railing", ("beam", low), ("bark", bark))
    r = q(153); post = board(r, (.10, 1.02, .10), (0, .51, 0), 1, .012, None, .5); P("railing_post", ("beam", post)); P("railing_shown", ("beam", merge(low, *[moved(post, at=(s*C/2, 0, 0)) for s in (-1, 1)])), ("bark", bark))
    # Both in one, for a porch that nobody falls off.
    posts = [board(q(154+s), (.15, 2*S, .15), (s*C/2, S, 0), 1, .014, None, .5) for s in (-1, 1)]; P("railed_frame", ("beam", merge(top, low)), ("bark", bark)); P("railed_frame_shown", ("beam", merge(top, low, *posts)), ("bark", bark))
    # ---- gables for steep roofs: one side rises two steps, and a peak in the middle one
    r = q(161); high = 2*S; L = np.hypot(high, C); lean = rot([0, 0, 1], np.arctan2(high, C)); raf = board(r, (L-.05, .09, .09), (0, high/2-.066, -.03), 0, .01, lean, .5)
    P("gable_steep", ("plank", sawn(cladding(r, high, top=lambda y: -C/2+max(y/high-.62/12, 0)*C), (0, high/2-.012, 0), (-high, C, 0))), ("beam", merge(raf, beam(r, (C-.16, .09, .09), (.05, .045, -.035), 0), beam(r, (.08, high*.72, .08), (.62, high*.40, -.035), 1), beam(r, (.08, high*.34, .08), (-.22, high*.20, -.035), 1))))
    r = q(162); high = S; half = np.arctan2(high, C/2); L = np.hypot(high, C/2)
    P("gable_steep_peak", ("plank", sawn(sawn(cladding(r, high, top=lambda y: -C/2+max(y/high-.62/6, 0)*C/2, end=lambda y: C/2-max(y/high-.62/6, 0)*C/2), (0, high-.012, 0), (-high, C/2, 0)), (0, high-.012, 0), (high, C/2, 0))), ("beam", merge(*[board(r, (L-.04, .09, .09), (s*C/4, high/2-.066, -.03), 0, .01, rot([0, 0, 1], -s*half), .5) for s in (-1, 1)], beam(r, (C-.16, .09, .09), (0, .045, -.035), 0), beam(r, (.08, high*.84, .08), (0, high*.45, -.035), 1))))
    def slab(points):
        """A flat stone wall with this outline in X and Y."""
        m = Mesh(); o = np.array(points, float); h = T/2; mid = o.mean(0)
        for s in (-1, 1): p = np.column_stack([o, np.full(len(o), s*h)]); n = np.tile([0, 0, float(s)], (len(o), 1)); m.add(p, n, np.column_stack([o[:, 0], -o[:, 1]])/STONE, wound(p, n, np.array([(0, i, i+1) for i in range(1, len(o)-1)])))
        for a, c in zip(o, np.roll(o, -1, 0)):
            d = c-a; n = unit(V(d[1], -d[0], 0)); n = n if n[:2]@((a+c)/2-mid) > 0 else -n; p = np.array([(*a, -h), (*a, h), (*c, h), (*c, -h)]); m.add(p, np.tile(n, (4, 1)), (p[:, [0, 2]] if abs(n[1]) > .5 else np.column_stack([p[:, 2], -p[:, 1]]))/STONE, wound(p, np.tile(n, (4, 1)), np.array([(0, 1, 2), (0, 2, 3)])))
        return m
    P("stone_gable_steep", ("stone", slab([(-C/2, 0), (C/2, 0), (C/2, 2*S)]))); P("stone_gable_steep_peak", ("stone", slab([(-C/2, 0), (C/2, 0), (0, S)])))
    os.makedirs(OUT+"building", exist_ok=True); b.save(OUT+"building/openings.glb")


if __name__ == "__main__": build()
