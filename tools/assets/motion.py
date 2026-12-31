"""Puts recorded human movement (BVH files) onto the survivor's skeleton.

A stride is cut from a recording, closed into a loop and given to the skeleton bone by
bone. Feet that carry weight are then held still on the ground, because the survivor's
legs are not as long as those of the person who was recorded.
"""
import numpy as np

X, Y, Z = np.eye(3); unit = lambda v: v/(np.linalg.norm(v, axis=-1, keepdims=True)+1e-12)
CMU = dict(hips="Hips", Spine="LowerBack", Chest="Spine", UpperChest="Spine1", Neck="Neck1", Head="Head", Shoulder="{}Shoulder", UpperArm="{}Arm", LowerArm="{}ForeArm", Hand="{}Hand", UpperLeg="{}UpLeg", LowerLeg="{}Leg", Foot="{}Foot", Toes="{}ToeBase")
STYLE = dict(hips="Hips", Spine="Chest", Chest="Chest2", UpperChest="Chest4", Neck="Neck", Head="Head", Shoulder="{}Collar", UpperArm="{}Shoulder", LowerArm="{}Elbow", Hand="{}Wrist", UpperLeg="{}Hip", LowerLeg="{}Knee", Foot="{}Ankle", Toes="{}Toe")

def about(axis, angle):
    """Rotation matrices for arrays of angles in radians around one axis."""
    k = np.array([[0, -axis[2], axis[1]], [axis[2], 0, -axis[0]], [-axis[1], axis[0], 0]]); a = np.asarray(angle)[..., None, None]
    return np.eye(3)+np.sin(a)*k+(1-np.cos(a))*(k @ k)
def log(R):
    c = np.clip((np.trace(R, axis1=-2, axis2=-1)-1)/2, -1, 1); a = np.arccos(c); v = np.stack([R[..., 2, 1]-R[..., 1, 2], R[..., 0, 2]-R[..., 2, 0], R[..., 1, 0]-R[..., 0, 1]], -1)
    return v*(np.where(a < 1e-6, .5, a/(2*np.sin(a)+1e-12)))[..., None]
def exp(v):
    a = np.linalg.norm(v, axis=-1)[..., None, None]; n = v/(a[..., 0]+1e-12); k = np.zeros(v.shape[:-1]+(3, 3)); k[..., 0, 1], k[..., 0, 2], k[..., 1, 0], k[..., 1, 2], k[..., 2, 0], k[..., 2, 1] = -n[..., 2], n[..., 1], n[..., 2], -n[..., 0], -n[..., 1], n[..., 0]
    return np.eye(3)+np.sin(a)*k+(1-np.cos(a))*(k @ k)
def frame(d, pole): y = unit(d); z = unit(pole-y*(pole*y).sum(-1, keepdims=True)); return np.stack([np.cross(y, z), y, z], -1)
def aim(d0, p0, d1, p1): return frame(d1, p1) @ frame(d0, p0).T

class Recording:
    def __init__(self, path, names):
        bones, parent, offset, channels, stack, tip = [], [], [], [], [], False
        with open(path) as f:
            for line in f:
                t = line.split()
                if not t: continue
                if t[0] in ("ROOT", "JOINT"): parent.append(stack[-1] if stack else -1); bones.append(t[1]); offset.append(None); channels.append(None); stack.append(len(bones)-1); tip = False
                elif t[0] == "End": tip = True; stack.append(-9)
                elif t[0] == "OFFSET" and not tip: offset[stack[-1]] = [float(x) for x in t[1:]]
                elif t[0] == "CHANNELS": channels[stack[-1]] = t[2:]
                elif t[0] == "}": stack.pop(); tip = False
                elif t[0] == "Frame": self.dt = float(t[2]); break
            data = np.array([[float(x) for x in line.split()] for line in f if line.strip()])
        self.R, self.P, column = {}, {}, 0
        for i, b in enumerate(bones):
            local = np.tile(np.eye(3), (len(data), 1, 1)); at = np.tile(np.array(offset[i]), (len(data), 1))
            for c in channels[i]:
                if c.endswith("position"): at[:, "XYZ".index(c[0])] = data[:, column]
                else: local = local @ about(np.eye(3)["XYZ".index(c[0])], np.radians(data[:, column]))
                column += 1
            up = bones[parent[i]] if parent[i] >= 0 else None
            self.R[b] = local if up is None else self.R[up] @ local; self.P[b] = at if up is None else self.P[up]+(self.R[up] @ at[..., None])[..., 0]
        self.off = dict(zip(bones, map(np.array, offset))); self.names = names
    def bone(self, part, side=""): return self.names[part].format(side)

def smoothed(v, width):
    """Rounds off a looping curve."""
    if width <= 0: return v
    n = len(v); r = min(int(width*3)+1, n//2); w = np.exp(-.5*(np.arange(-r, r+1)/width)**2); w /= w.sum()
    return sum(w[j+r]*np.roll(v, -j, 0) for j in range(-r, r+1))

def loop(rec, first, last, count, home=False):
    """Cuts frames out, turned so that travel goes towards +Z, and joins end to start."""
    T = np.linspace(first, last, count+1); i0 = np.clip(T.astype(int), 0, len(next(iter(rec.R.values())))-2); f = T-i0
    P = {b: p[i0]*(1-f[:, None])+p[i0+1]*f[:, None] for b, p in rec.P.items()}; R = {}
    for b, r in rec.R.items(): d = np.swapaxes(r[i0], 1, 2) @ r[i0+1]; R[b] = r[i0] @ exp(log(d)*f[:, None])
    hip = P["Hips"]; way = hip[-1]-hip[0]
    if home: q = R["Hips"][:, :, 2].mean(0); way = q
    H = about(Y, -np.arctan2(way[0], way[2])); start = hip.mean(0)*[1, 0, 1] if home else hip[0]*[1, 0, 1]
    for b in P: P[b] = (P[b]-start) @ H.T; R[b] = H @ R[b]
    s = np.linspace(.5, -.5, count+1); travel = P["Hips"][-1]-P["Hips"][0]; stride = 0. if home else travel[2]
    for b in P:
        gap = P[b][-1]-P[b][0]-np.array([0, 0, stride]); P[b] = P[b]+gap*s[:, None]; E = log(R[b][-1] @ R[b][0].T); R[b] = exp(E*s[:, None]) @ R[b]
        P[b] = P[b][:-1]; R[b] = R[b][:-1]
    return P, R, stride

def retarget(rec, first, last, length, head, bones, shoe, stretch=1., home=False, look=0., grip=22, sink=0., width=0., lean=0., clear=0., rate=60):
    """Returns ([bone -> local rotation], [hip position]) per frame, the speed the clip was made for,
    and the moments at which the left and right foot come down. clear: least height of a swinging foot."""
    count = int(round(length*rate)); P, R, stride = loop(rec, first, last, count, home); B = rec.bone; n = count
    mean_leg = lambda get: np.mean([np.linalg.norm(get(S, "LowerLeg"))+np.linalg.norm(get(S, "Foot")) for S in ("Left", "Right")])
    ours = np.mean([np.linalg.norm(head[S+"LowerLeg"]-head[S+"UpperLeg"])+np.linalg.norm(head[S+"Foot"]-head[S+"LowerLeg"]) for S in ("Left", "Right")])
    k = ours/mean_leg(lambda S, part: rec.off[B(part, S)]); t = np.arange(n)/n; speed = stride*k*stretch/length; travel = np.outer(t*stride*k, Z); G = {}
    mid = (P[B("UpperLeg", "Left")]+P[B("UpperLeg", "Right")])/2*k-travel; G["Hips"] = R["Hips"]
    tilt = about(X, np.full(n, np.radians(lean)))
    for part, amount in (("Spine", .4), ("Chest", .7), ("UpperChest", 1.)): G[part] = about(X, np.full(n, np.radians(lean*amount))) @ R[B(part)]
    # People who are recorded often watch the floor. Ours looks ahead.
    down = np.degrees(np.arcsin(np.clip(-R[B("Head")][:, 1, 2], -1, 1))).mean(); yaw = np.arctan2(R[B("Head")][:, 0, 2], R[B("Head")][:, 2, 2]).mean()
    G["Head"] = about(Y, np.full(n, -yaw)) @ about(X, np.full(n, np.radians(look-down))) @ R[B("Head")]; G["Neck"] = exp(log(G["Head"] @ np.swapaxes(G["UpperChest"], 1, 2))*.45) @ G["UpperChest"]
    rest_mid = (head["LeftUpperLeg"]+head["RightUpperLeg"])/2; heel, moments, legs = shoe, {}, {}
    for S, sg in (("Left", 1), ("Right", -1)):
        ankle = P[B("Foot", S)]*k-travel; toe = P[B("Toes", S)]*k-travel; ankle[:, 2] = mid[:, 2]+(ankle[:, 2]-mid[:, 2])*stretch; toe[:, 2] = mid[:, 2]+(toe[:, 2]-mid[:, 2])*stretch
        move = lambda p: np.linalg.norm(((np.roll(p, -1, 0)-np.roll(p, 1, 0))*rate/2+speed*Z), axis=1)
        slow = smoothed(np.minimum(move(ankle), move(toe)), 1.); low = np.minimum(ankle[:, 1]-ankle[:, 1].min(), toe[:, 1]-toe[:, 1].min())
        holds = np.ones(n, bool) if home else (slow < .30*speed+.15) & (low < .07)
        # The longest unbroken stretch is the step. Anything else is a moment of the swing.
        if not home:
            edge = np.roll(np.arange(n), -int(np.argmin(holds))); best, run = [], []
            for i in edge:
                run = run+[i] if holds[i] else []
                if len(run) > len(best): best = run
            holds = np.zeros(n, bool); holds[best] = True; moments[S] = best[0]/n; mids = best[len(best)*3//10:len(best)//2+1]
        else: best = list(range(n)); mids = best
        src = R[B("Foot", S)]; flat = src[mids[len(mids)//2]]; toe_way = (toe-ankle)[mids].mean(0); r = head[S+"Toes"]-head[S+"Foot"]
        turn = np.arctan2(toe_way[0], toe_way[2])-np.arctan2(r[0], r[2]); foot = src @ (flat.T @ about(Y, turn))
        if home: foot = np.tile(about(Y, turn), (n, 1, 1))
        pitch = np.degrees(np.arcsin(np.clip(-foot[:, 1, 2], -1, 1))); ahead = np.arctan2(foot[:, 0, 2], foot[:, 2, 2])
        ball0 = r.copy(); heel0 = np.array([0, -head[S+"Foot"][1], heel-head[S+"Foot"][2]]); tip = head[S+"Toes"][1]
        apply = lambda v: (foot @ v[None, :, None])[..., 0]
        def ground(a):  # height of the lowest part of the sole, and where the foot stands
            hp, bp = a+apply(heel0), a+apply(ball0); on_ball = (bp[:, 1]-tip) <= hp[:, 1]; level = (about(Y, ahead) @ (ball0-heel0)[None, :, None])[..., 0]
            return np.minimum(bp[:, 1]-tip, hp[:, 1]), np.where(on_ball[:, None], bp, hp+level)
        a = ankle.copy(); order = np.array(best); since = np.arange(len(order))/rate
        lowest, stands = ground(a); fix = np.zeros((n, 3)); goal = np.stack([np.full(len(order), stands[order, 0].mean()), np.zeros(len(order)), -speed*since], 1); goal[:, 2] += (stands[order, 2]+speed*since).mean()
        want = goal-stands[order]; want[:, 1] = -lowest[order]; fix[order] = want
        free = n-len(order); over_ground = np.zeros(n)
        for j in range(free): s = (j+1)/(free+1); over_ground[(order[-1]+1+j) % n] = clear*np.sin(np.pi*s)**.5; s = s*s*(3-2*s); fix[(order[-1]+1+j) % n] = want[-1]*(1-s)+want[0]*s
        a += fix; a[:, 0] += sg*width; lowest, _ = ground(a); lift = np.maximum(over_ground-lowest, 0)
        a[:, 1] += np.where(holds, -lowest, np.maximum(lift, smoothed(lift, 1.5)))
        legs[S] = (a, foot, pitch, ahead, holds)
    offset = np.array([0, -sink, 0]); mid = mid+offset
    # Hips follow the ground the feet found, and come down where a leg would not reach.
    reach = ours*.997; over = np.zeros(n)
    for S in legs:
        joint = mid+(G["Hips"] @ (head[S+"UpperLeg"]-rest_mid)[None, :, None])[..., 0]; d = legs[S][0]-joint; flat = np.hypot(d[:, 0], d[:, 2]); over = np.maximum(over, -d[:, 1]-np.sqrt(np.maximum(reach**2-flat**2, 0)))
    over = np.maximum(over, 0); wide = over
    for j in range(1, 4): wide = np.maximum(wide, np.maximum(np.roll(over, j), np.roll(over, -j)))
    mid[:, 1] -= np.maximum(smoothed(wide, 2.), over)
    for S, sg in (("Left", 1), ("Right", -1)):
        a, foot, pitch, ahead, holds = legs[S]; r0 = head[S+"LowerLeg"]-head[S+"UpperLeg"]; r1 = head[S+"Foot"]-head[S+"LowerLeg"]; L1, L2 = np.linalg.norm(r0), np.linalg.norm(r1)
        joint = mid+(G["Hips"] @ (head[S+"UpperLeg"]-rest_mid)[None, :, None])[..., 0]; d = a-joint; l = np.linalg.norm(d, axis=1, keepdims=True); u = d/l; l = np.minimum(l, (L1+L2)*.9985)
        rest = rec.off[B("LowerLeg", S)]; z = unit(Z-unit(rest)*(unit(rest)@Z)); pole = (R[B("UpperLeg", S)] @ z[None, :, None])[..., 0]; pole = unit(pole*[.7, 1, 1]+.15*Z)
        c = np.clip((L1**2+l**2-L2**2)/(2*L1*l), -1, 1); pr = unit(pole-u*(pole*u).sum(1, keepdims=True)); knee = u*L1*c+pr*L1*np.sqrt(1-c*c)
        G[S+"UpperLeg"] = aim(r0, Z, knee, pr); G[S+"LowerLeg"] = aim(r1, Z, u*l-knee, pr); G[S+"Foot"] = foot
        curl = np.where(pitch > 0, np.maximum(pitch-38, 0)*.7, pitch); air = smoothed((~holds).astype(float), 2.); curl = curl*(1-air)+(pitch*.8)*air; G[S+"Toes"] = about(Y, ahead) @ about(X, np.radians(curl))
        # Arms: the recorded rest pose is a T with the thumbs forward, ours hangs lower.
        thumb = unit(head[S+"Index1"]-head[S+"Little1"]); parts = ("UpperArm", "LowerArm", "Hand"); ends = (S+"LowerArm", S+"Hand", S+"Middle1")
        G[S+"Shoulder"] = exp(log(R[B("Shoulder", S)] @ np.swapaxes(R[B("UpperChest")], 1, 2))*.6) @ G["UpperChest"]
        for part, end, side in zip(parts, ends, (Z, thumb, thumb)): G[S+part] = tilt @ R[B(part, S)] @ aim(head[end]-head[S+part], side, sg*X, Z)
        # Wrists of recordings are unsteady. Keep half of what they do.
        G[S+"Hand"] = exp(log(G[S+"Hand"] @ np.swapaxes(G[S+"LowerArm"], 1, 2))*.5) @ G[S+"LowerArm"]
        across = -thumb; along = unit(head[S+"Middle1"]-head[S+"Hand"]); palm = unit(np.cross(across, along)); palm = palm if palm[2]-palm[1] > 0 else -palm
        for fi, F in enumerate(("Thumb", "Index", "Middle", "Ring", "Little")):
            d = unit(head[f"{S}{F}2"]-head[f"{S}{F}1"]); ax = unit(np.cross(d, unit(palm+.6*across) if fi == 0 else palm)); up = S+"Hand"
            for q in range(1, 4): G[f"{S}{F}{q}"] = G[up] @ about(ax, np.full(n, np.radians(grip*(.5 if fi == 0 else 1+.12*fi)))); up = f"{S}{F}{q}"
    hip = mid-(G["Hips"] @ (rest_mid-head["Hips"])[None, :, None])[..., 0]; hip[:, [0, 2]] -= hip[:, [0, 2]].mean(0)
    local = {b: (G[b] if up is None else np.swapaxes(G[up], 1, 2) @ G[b]) for b, (up, _) in bones.items()}; again = np.r_[np.arange(n), 0]
    return [{b: local[b][i] for b in local} for i in again], hip[again], speed, moments

# ---- one-off actions: chopping, picking up, jumping, lying down ----------------------------
def warp(keys, count):
    """Frame numbers for `count`+1 moments. keys: (second, frame); the pace changes without a jerk."""
    x, y = np.array(keys, float).T; d = np.diff(y)/np.diff(x); m = np.r_[d[0], [0 if a*b <= 0 else 2*a*b/(a+b) for a, b in zip(d, d[1:])], d[-1]]
    t = np.linspace(x[0], x[-1], count+1); i = np.clip(np.searchsorted(x, t, "right")-1, 0, len(d)-1); h = np.diff(x)[i]; s = (t-x[i])/h
    return (2*s**3-3*s**2+1)*y[i]+(s**3-2*s**2+s)*h*m[i]+(-2*s**3+3*s**2)*y[i+1]+(s**3-s**2)*h*m[i+1]

def follow(points, t, eased=True):
    """A path through (second, x, y, z, ...) with soft stops."""
    k = np.array(points, float); i = np.clip(np.searchsorted(k[:, 0], t, "right")-1, 0, len(k)-2); s = np.clip((t-k[i, 0])/(k[i+1, 0]-k[i, 0]), 0, 1); s = s*s*(3-2*s) if eased else s
    return k[i, 1:]*(1-s[:, None])+k[i+1, 1:]*s[:, None]

def reach(G, P, head, S, wrist, elbow, weight):
    """Bends one arm so that the wrist gets to a point. Everything per frame."""
    r0, r1 = head[S+"LowerArm"]-head[S+"UpperArm"], head[S+"Hand"]-head[S+"LowerArm"]; L1, L2 = np.linalg.norm(r0), np.linalg.norm(r1); joint = P[S+"UpperArm"]
    d = wrist-joint; l = np.linalg.norm(d, axis=1, keepdims=True); u = d/l; l = np.clip(l, abs(L1-L2)+.01, (L1+L2)*.998); c = np.clip((L1**2+l**2-L2**2)/(2*L1*l), -1, 1); pole = unit(elbow-u*(elbow*u).sum(1, keepdims=True)); bend = u*L1*c+pole*L1*np.sqrt(1-c*c)
    old = G[S+"UpperArm"] @ r0; new = turned(old, bend); G[S+"UpperArm"] = part_way(G[S+"UpperArm"], new @ G[S+"UpperArm"], weight)
    old = G[S+"LowerArm"] @ r1; new = turned(old, u*l-bend); G[S+"LowerArm"] = part_way(G[S+"LowerArm"], new @ G[S+"LowerArm"], weight)

def turned(a, b):
    """The smallest turns that take the directions a to the directions b."""
    a, b = unit(a), unit(b); axis = np.cross(a, b); s = np.linalg.norm(axis, axis=-1, keepdims=True); ang = np.arctan2(s[..., 0], (a*b).sum(-1)); return exp(axis/(s+1e-12)*ang[..., None])
def part_way(A, B, w): return exp(log(B @ np.swapaxes(A, -1, -2))*np.asarray(w).reshape(-1, 1)) @ A

def places(G, hip, head, bones):
    """Where every joint is, from the turns of all bones."""
    P = {}
    for b, (up, _) in bones.items():
        if b in G: P[b] = hip if up is None else P[up]+(G[up] @ (head[b]-head[up])[None, :, None])[..., 0]
    return P

LIES = .135                        # how high the middle of a lying body is
def act(rec, keys, head, bones, shoe, feet="pinned", facing=None, yaw=0., look=None, grip=26, arms=None, legs_up=0., height=None, close=False, base=0., rate=30, hands_calm=.5, prone=False, depth=1., floor_hands=False, upright=0., sway=False, stands=None, stance=0.):
    """An action. keys: (second, frame). feet: pinned (stand on the spot), air (a jump, whose
    height comes from the game) or free (swim, lie). height: that of the hips in the middle of a free one.
    prone: the head points ahead, not the chest. depth: share of a squat that is followed.
    facing: frame whose hips look ahead. arms(G, P, t, head): changes the arms at the end.
    upright: a swimmer is tipped up by so many degrees, while the arms go on as they did.
    stance: share of standing as at rest, with the weight on both legs, instead of as recorded.
    stands: a frame with both feet on the ground, where a recording has its floor elsewhere.
    sway: goes softly from the first of two frames to the second and back again."""
    count = int(round((keys[-1][0]-keys[0][0])*rate)); T = warp(keys, count) if not sway else keys[0][1]+(keys[1][1]-keys[0][1])*(.5-.5*np.cos(np.linspace(0, 2*np.pi, count+1))); n = count+1; t = np.linspace(keys[0][0], keys[-1][0], n); i0 = np.clip(T.astype(int), 0, len(rec.P["Hips"])-2); f = T-i0; B = rec.bone
    P = {b: p[i0]*(1-f[:, None])+p[i0+1]*f[:, None] for b, p in rec.P.items()}; R = {b: r[i0] @ exp(log(np.swapaxes(r[i0], 1, 2) @ r[i0+1])*f[:, None]) for b, r in rec.R.items()}
    q = rec.R["Hips"][int(keys[0][1] if facing is None else facing)][:, 1 if prone else 2]; H = about(Y, -np.arctan2(q[0], q[2])+np.radians(yaw)); start = P["Hips"][0]*[1, 0, 1]
    for b in P: P[b] = (P[b]-start) @ H.T; R[b] = H @ R[b]
    if upright:
        U_ = about(X, np.radians(-upright)); pull = {B(part, S) for part in ("UpperArm", "LowerArm", "Hand") for S in ("Left", "Right")}; hub = P["Hips"].copy()
        for b in P: P[b] = hub+(P[b]-hub) @ U_.T; R[b] = R[b] if b in pull else U_ @ R[b]
    ours = np.mean([np.linalg.norm(head[S+"LowerLeg"]-head[S+"UpperLeg"])+np.linalg.norm(head[S+"Foot"]-head[S+"LowerLeg"]) for S in ("Left", "Right")])
    k = ours/np.mean([np.linalg.norm(rec.off[B("LowerLeg", S)])+np.linalg.norm(rec.off[B("Foot", S)]) for S in ("Left", "Right")]); G = {"Hips": R["Hips"]}
    if close:  # the end runs into the beginning
        s = np.linspace(.5, -.5, n)
        for b in P: P[b] = P[b]+(P[b][-1]-P[b][0])*s[:, None]; R[b] = exp(log(R[b][-1] @ R[b][0].T)*s[:, None]) @ R[b]
    mid = (P[B("UpperLeg", "Left")]+P[B("UpperLeg", "Right")])/2*k
    for part in ("Spine", "Chest", "UpperChest"): G[part] = R[B(part)]
    G["Head"] = R[B("Head")]
    if upright: G["Head"] = part_way(G["Head"], np.tile(np.eye(3), (n, 1, 1)), np.full(n, .75))
    if look is not None: down = np.degrees(np.arcsin(np.clip(-G["Head"][:, 1, 2], -1, 1))); G["Head"] = exp(np.radians(look-down)[:, None]*G["Head"][:, :, 0]*.7) @ G["Head"]
    G["Neck"] = part_way(G["UpperChest"], G["Head"], np.full(n, .45)); rest_mid = (head["LeftUpperLeg"]+head["RightUpperLeg"])/2
    floor = np.mean([np.percentile(rec.P[B("Toes", S)][30:, 1], 30) for S in ("Left", "Right")])*k-np.mean([head[S+"Toes"][1] for S in ("Left", "Right")])
    if stands is not None: floor = np.mean([rec.P[B("Toes", S)][stands, 1]*k-head[S+"Toes"][1] for S in ("Left", "Right")])
    mid = mid-floor*Y; mid[:, 1] = rest_mid[1]-(rest_mid[1]-mid[:, 1])*depth; legs = {}
    for S, sg in (("Left", 1), ("Right", -1)):
        r = head[S+"Toes"]-head[S+"Foot"]; r_rec = rec.off[B("Toes", S)]; flat = np.arctan2(r_rec[0], r_rec[2])-np.arctan2(r[0], r[2])
        # The recorded foot at rest points down to the toes. Ours stands flat with the same heading.
        zero = rec.R[B("Foot", S)][0]; toe0 = zero @ r_rec; level = np.linalg.inv(zero) @ about(Y, np.arctan2(toe0[0], toe0[2])-np.arctan2(r[0], r[2])); foot = R[B("Foot", S)] @ level
        ankle = P[B("Foot", S)]*k-floor*Y
        if feet == "pinned":
            # Toes stay where they are, the lowest part of the sole touches the ground.
            pitch = np.degrees(np.arcsin(np.clip(-foot[:, 1, 2], -1, 1))); ahead = np.arctan2(foot[:, 0, 2], foot[:, 2, 2]); ahead = np.full(n, ahead.mean()*(1-stance)+stance*sg*.10); up = smoothed_open(np.clip(pitch-6, 0, 62), 1.5); foot = about(Y, ahead) @ about(X, np.radians(up))
            toe = ankle+(foot @ r[None, :, None])[..., 0]; spot = np.median(toe, 0)*(1-stance)+stance*(mid.mean(0)*[1, 0, 1]+head[S+"Toes"]-rest_mid+[sg*.012, 0, -sg*.035]); ankle = np.stack([np.full(n, spot[0]), np.full(n, head[S+"Toes"][1]), np.full(n, spot[2])], 1)-(foot @ r[None, :, None])[..., 0]
        else: pitch = np.zeros(n); ahead = None
        legs[S] = (ankle, foot, pitch, ahead)
    move = np.zeros((n, 3))
    if feet == "pinned": move = np.tile([0, base, 0]-(legs["Left"][0][0]+legs["Right"][0][0])/2*[1, 0, 1], (n, 1))
    elif feet == "air":
        low = np.minimum(*[P[B("Toes", S)][:, 1]*k-floor-head[S+"Toes"][1] for S in ("Left", "Right")]); up = np.flatnonzero(low > .025); g = np.setdiff1d(np.arange(n), up); move[:, 1] = np.interp(np.arange(n), g, mid[g, 1])-mid[:, 1] if len(g) else base+rest_mid[1]-mid[:, 1]; move[:, [0, 2]] = -mid[:, [0, 2]]
    elif stands is not None: move[:, 1] = smoothed_open(np.maximum(0, np.maximum(LIES-mid[:, 1], LIES-.015-(P[B("UpperChest")][:, 1]*k-floor))), 1.)  # nobody lies in the ground
    elif height is not None: move[:, 1] = height-mid[:, 1].mean(); move[:, [0, 2]] = -mid[:, [0, 2]]
    mid = mid+move
    for S in legs: legs[S] = (legs[S][0]+(move*[1, 0, 1] if feet == "pinned" else move),)+legs[S][1:]
    if legs_up:
        across = G["Hips"][:, :, 0]; U = exp(across*np.radians(legs_up))
        for S in legs: a, foot, pitch, ahead = legs[S]; legs[S] = (mid+(U @ (a-mid)[..., None])[..., 0], U @ foot, pitch, ahead)
    joints = {S: mid+(G["Hips"] @ (head[S+"UpperLeg"]-rest_mid)[None, :, None])[..., 0] for S in legs}
    if feet == "pinned":
        over = np.zeros(n)
        for S in legs: d = legs[S][0]-joints[S]; side = np.hypot(d[:, 0], d[:, 2]); over = np.maximum(over, -d[:, 1]-np.sqrt(np.maximum((ours*.997)**2-side**2, 0)))
        over = smoothed_open(np.maximum(over, 0), 2.); mid[:, 1] -= over; joints = {S: joints[S]-over[:, None]*Y for S in joints}
    for S, sg in (("Left", 1), ("Right", -1)):
        a, foot, pitch, ahead = legs[S]; r0 = head[S+"LowerLeg"]-head[S+"UpperLeg"]; r1 = head[S+"Foot"]-head[S+"LowerLeg"]; L1, L2 = np.linalg.norm(r0), np.linalg.norm(r1); d = a-joints[S]; l = np.linalg.norm(d, axis=1, keepdims=True); u = d/l; l = np.minimum(l, (L1+L2)*.9985)
        rest = rec.off[B("LowerLeg", S)]; z = unit(Z-unit(rest)*(unit(rest)@Z)); pole = (R[B("UpperLeg", S)] @ z[None, :, None])[..., 0]; knee_off = P[B("LowerLeg", S)]-(P[B("UpperLeg", S)]+P[B("Foot", S)])/2; pole = pole*.12+knee_off*k; pole = (U @ pole[..., None])[..., 0] if legs_up else pole+stance*.4*Z
        c = np.clip((L1**2+l**2-L2**2)/(2*L1*l), -1, 1); pr = unit(pole-u*(pole*u).sum(1, keepdims=True)); knee = u*L1*c+pr*L1*np.sqrt(1-c*c); G[S+"UpperLeg"] = aim(r0, Z, knee, pr); G[S+"LowerLeg"] = aim(r1, Z, u*l-knee, pr); G[S+"Foot"] = foot
        G[S+"Toes"] = about(Y, ahead) if feet == "pinned" else part_way(foot, foot, np.zeros(n))
        thumb = unit(head[S+"Index1"]-head[S+"Little1"]); G[S+"Shoulder"] = exp(log(R[B("Shoulder", S)] @ np.swapaxes(R[B("UpperChest")], 1, 2))*.6) @ G["UpperChest"]
        for part, end, side in zip(("UpperArm", "LowerArm", "Hand"), (S+"LowerArm", S+"Hand", S+"Middle1"), (Z, thumb, thumb)): G[S+part] = R[B(part, S)] @ aim(head[end]-head[S+part], side, sg*X, Z)
        G[S+"Hand"] = exp(log(G[S+"Hand"] @ np.swapaxes(G[S+"LowerArm"], 1, 2))*hands_calm) @ G[S+"LowerArm"]
    hip = mid-(G["Hips"] @ (rest_mid-head["Hips"])[None, :, None])[..., 0]; close_ = {"Left": np.full(n, float(grip)), "Right": np.full(n, float(grip))}
    if floor_hands:
        for S, sg in (("Left", 1), ("Right", -1)):
            Q = places(G, hip, head, bones); tip = Q[S+"Hand"]+(G[S+"Hand"] @ (head[S+"Middle1"]-head[S+"Hand"])[None, :, None])[..., 0]*1.7; low = np.minimum(Q[S+"Hand"][:, 1]-.05, tip[:, 1]-.02); up = smoothed_open(np.maximum(-low, 0), 1.); old = G[S+"Hand"].copy()
            reach(G, Q, head, S, Q[S+"Hand"]+up[:, None]*Y, (Q[S+"LowerArm"]-(Q[S+"UpperArm"]+Q[S+"Hand"])/2)+.02*Y-.02*Z, np.ones(n)); G[S+"Hand"] = old
    if arms: arms(G, lambda: places(G, hip, head, bones), t, close_)
    for S in ("Left", "Right"):
        thumb = unit(head[S+"Index1"]-head[S+"Little1"]); across = -thumb; along = unit(head[S+"Middle1"]-head[S+"Hand"]); palm = unit(np.cross(across, along)); palm = palm if palm[2]-palm[1] > 0 else -palm
        for fi, F in enumerate(("Thumb", "Index", "Middle", "Ring", "Little")):
            d = unit(head[f"{S}{F}2"]-head[f"{S}{F}1"]); ax = unit(np.cross(d, unit(palm+.6*across) if fi == 0 else palm)); up = S+"Hand"
            for q_ in range(1, 4): G[f"{S}{F}{q_}"] = G[up] @ about(ax, np.radians(close_[S]*(.55 if fi == 0 else 1+.06*fi))); up = f"{S}{F}{q_}"
    local = {b: (G[b] if up is None else np.swapaxes(G[up], 1, 2) @ G[b]) for b, (up, _) in bones.items()}
    return [{b: local[b][i] for b in local} for i in range(n)], hip, P, k

def smoothed_open(v, width):
    """Rounds off a curve that does not repeat."""
    r = int(width*3)+1; w = np.exp(-.5*(np.arange(-r, r+1)/width)**2); w /= w.sum(); return np.convolve(np.pad(v, r, "edge"), w, "valid")
