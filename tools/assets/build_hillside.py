#!/usr/bin/env python3
"""Builds what houses on uneven ground need: the spade, the platform on posts with the posts under
it and under stairs, and the plank bridge. assets/items/hillside.glb

All shapes are our own; wood comes from the same scans as the houses. A platform is one cell of
2.4 m with its deck at y 0. Posts hang down from y 0 so far that they always end in the ground.
A bridge is made of pieces of 1.2 m along Z. The spade stands upright with its blade up, like all
tools in build_crafted.py, and the hand at y 0.11.
"""
import os, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
from build_nature import Mesh, OUT, end_grain, graded, merge, prim, rot, tex, unit
from build_crafted import HOLD, V, handle, moved, wrap
from build_building import PLANK, ROWS, beam, board, wound
from build_shore import line, normals, pole, turns
from glb import Builder
CELL, STEP = 2.4, 1.2
POSTS = 6.6         # how long they are
WIDE = 1.36         # of the bridge

def blade():
    """Cut out of a board, a little hollow, with square shoulders to push on and a thin edge."""
    rows, cols = 15, 9; f = np.linspace(0, 1, rows); half = np.interp(f, [0, .06, .10, .75, .93, 1], [.030, .040, .098, .092, .074, .040]); P, U = [], []
    for s in (1, -1):
        for i, y in enumerate(f):
            for w in np.linspace(-1, 1, cols): thick = np.interp(y, [0, .15, 1], [.017, .013, .0032])*(1-.35*abs(w)**3); P.append((w*half[i], .965+y*.315, HOLD+s*thick+.016*(w*w)*min(y*4, 1))); U.append((P[-1][1]/PLANK, ROWS[4][0]+(ROWS[4][1]-ROWS[4][0])*(.5+w*.46)))
    P, U = np.array(P), np.array(U); k = rows*cols; t = [(o+i*cols+j, o+i*cols+j+1, o+(i+1)*cols+j) for o in (0, k) for i in range(rows-1) for j in range(cols-1)]+[(o+i*cols+j+1, o+(i+1)*cols+j+1, o+(i+1)*cols+j) for o in (0, k) for i in range(rows-1) for j in range(cols-1)]
    rim = [i*cols for i in range(rows)]+[(rows-1)*cols+j for j in range(1, cols)]+[i*cols+cols-1 for i in range(rows-2, -1, -1)]; t += [(a, b, a+k) for a, b in zip(rim, rim[1:])]+[(b, b+k, a+k) for a, b in zip(rim, rim[1:])]
    side = np.repeat([1., -1.], k); up = np.tile(np.repeat(f, cols), 2); out = np.stack([P[:, 0]/.1, 1.5*up**8, side*30], 1); t = wound(P, unit(out+1e-9), np.array(t)); return Mesh().add(P, normals(P, t), U, t)

def brace(r, a, b, thick=.085):
    """A squared beam between two points."""
    a, b = np.array(a, float), np.array(b, float); d = b-a; L = np.linalg.norm(d); y = d/L; z = unit(np.cross(y, V(.3, .1, 1))); x = np.cross(y, z); turn = np.stack([x, y, z], 1); return moved(board(r, (thick, L, thick), (0, 0, 0), 1, .010, None, .5), turn, (a+b)/2)

def build():
    b = Builder(); q = np.random.default_rng; wood_nor = tex("raw_plank_wall/nor_gl.jpg", 512); plank = tex("raw_plank_wall/diffuse.jpg", 1024); brown, brown_nor = tex("bark_brown_02/diffuse.jpg", 512), tex("bark_brown_02/nor_gl.jpg", 512)
    M = {"boards": b.material("boards", graded(plank, (.80, .74, .66), .62, .80), wood_nor, .86), "beam": b.material("beams", graded(plank, (.66, .58, .50), .60, .62), wood_nor, .9), "peeled": b.material("peeled_wood", graded(brown, (1.25, 1.02, .78), .45, 1.05), brown_nor, .82),
         "bark": b.material("bark", graded(tex("pine_bark/diffuse.jpg", 512), (.92, .86, .82), .55, .85), tex("pine_bark/nor_gl.jpg", 512), .95), "end": b.material("cut_end", end_grain(q(5)), rough=.9), "cord": b.material("cord", rough=.95, factor=(.30, .225, .115, 1))}
    P = lambda name, *parts: b.mesh(name, [prim(b, m, M[k]) for k, m in parts])

    # ---- the spade: a pole with a cross grip and a blade let into it
    path, shaft, ends = handle(1.02, .0180, .0165, 41, .004); grip = [V(-.062, .010, HOLD), V(0, .016, HOLD+.002), V(.062, .010, HOLD)]; cross = Mesh().tube(grip, [.0135, .0165, .0135], 12, (1, .35)); caps = Mesh().disc(grip[0], [-1, 0, 0], .0135, 12).disc(grip[-1], [1, 0, 0], .0135, 12)
    P("spade", ("peeled", merge(shaft, cross)), ("end", merge(caps, ends)), ("boards", blade()), ("cord", merge(wrap((0, .985, HOLD), .0215, .060, 11, (0, 1, 0), .0034), wrap((0, .046, HOLD), .0215, .026, 5, (0, 1, 0), .0034))))

    # ---- one cell of deck on beams, braced towards its posts, which stand at the corners
    def deck(r): return merge(*[board(r, (.2-.004, .042, CELL-.004), (-CELL/2+.1+i*.2, -.021+r.normal(0, .0012), 0), 2, .004) for i in range(12)])
    r = q(42); h = CELL/2; under = [beam(r, (CELL-.006, .16, .12), (0, -.122, z), 0) for z in (-h+.07, 0, h-.07)]+[beam(r, (.12, .14, CELL-.006), (x, -.272, 0), 2) for x in (-h+.07, h-.07)]
    knees = [brace(r, (sx*(h-.05), -1.02, sz*(h-.07)), (sx*(h-.74), -.21, sz*(h-.07))) for sx in (-1, 1) for sz in (-1, 1)]+[brace(r, (sx*(h-.07), -1.02, sz*(h-.05)), (sx*(h-.07), -.35, sz*(h-.62))) for sx in (-1, 1) for sz in (-1, 1)]
    P("platform", ("boards", deck(q(43))), ("beam", merge(*under, *knees)))
    r = q(44); post, top = pole(r, (.012, -POSTS, -.01), (0, -.20, 0), .108, .012, 14); P("post", ("bark", post), ("end", top))
    r = q(45); short = [pole(r, (x*h, -1.9, z*h), (x*h, -.20, z*h), .108, .006, 14) for x in (-1, 1) for z in (-1, 1)]
    P("platform_shown", ("boards", deck(q(43))), ("beam", merge(*under, *knees)), ("bark", merge(*[m for m, _ in short])), ("end", merge(*[e for _, e in short])))
    # Under stairs: a pair with a beam across, in the middle of the flight.
    r = q(46); legs = [pole(r, (x, -14., .02), (x*.97, STEP/2-.16, 0), .075, .012, 12) for x in (-.98, .98)]; P("stair_posts", ("bark", merge(*[m for m, _ in legs])), ("end", merge(*[e for _, e in legs])), ("beam", beam(r, (2.20, .10, .10), (0, STEP/2-.135, 0), 0)))

    # ---- a piece of bridge: planks across two trunks, a post on either side and ropes between them
    r = q(47); planks = merge(*[board(r, (WIDE+r.normal(0, .02), .040, .2-.010), (r.normal(0, .006), -.020+r.normal(0, .0016), -.5+i*.2), 0, .006, None, .3) for i in range(6)]); trunks = [pole(r, (x, -.125, -.602), (x+r.normal(0, .004), -.125, .602), .085, .0, 14) for x in (-.47, .47)]
    side = WIDE/2-.055; rail = lambda z: [pole(r, (x*side, -.20, z), (x*(side+.02), .96, z), .034, .006, 10) for x in (-1, 1)]
    def ropes(y, sag): f = np.linspace(-.5, .5, 13); return [line(np.stack([np.full(13, x*(side+.018)), y-sag*(1-(2*f)**2), f*STEP], 1), .0105) for x in (-1, 1)]
    knots = lambda z: [turns((x*(side+.018), y, z), .040, .034, 3, wire=.0075) for x in (-1, 1) for y in (.90, .50)]
    first = rail(.6); P("bridge", ("boards", planks), ("bark", merge(*[m for m, _ in trunks])), ("peeled", merge(*[m for m, _ in first])), ("end", merge(*[e for _, e in first])), ("cord", merge(*ropes(.90, .05), *ropes(.50, .06), *knots(.6))))
    last = rail(0); P("bridge_end", ("peeled", merge(*[m for m, _ in last])), ("end", merge(*[e for _, e in last]+[e for _, e in [pole(r, (x, -.125, .004), (x, -.125, 0), .085, 0, 14) for x in (-.47, .47)]])), ("cord", merge(*knots(0))))
    legs = [pole(r, (x, -POSTS, 0), (x, -.20, 0), .085, .010, 12) for x in (-.50, .50)]; P("bridge_posts", ("bark", merge(*[m for m, _ in legs])), ("end", merge(*[e for _, e in legs])), ("beam", beam(r, (1.22, .09, .10), (0, -.245, .085), 0)))
    far = rail(-.6); P("bridge_shown", ("boards", planks), ("bark", merge(*[m for m, _ in trunks])), ("peeled", merge(*[m for m, _ in first+far])), ("end", merge(*[e for _, e in first+far+trunks])), ("cord", merge(*ropes(.90, .05), *ropes(.50, .06), *knots(.6), *knots(-.6))))
    b.save(OUT+"items/hillside.glb"); print(os.path.getsize(OUT+"items/hillside.glb")//1024, "KB")

if __name__ == "__main__": build()
