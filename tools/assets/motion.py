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

def retarget(rec, first, last, length, head, bones, shoe, stretch=1., home=False, look=0., grip=22, sink=0., width=0., lean=0., rate=60):
    """Returns ([bone -> local rotation], [hip position]) per frame, the speed the clip was made for,
    and the moments at which the left and right foot come down."""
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
        free = n-len(order)
        for j in range(free): s = (j+1)/(free+1); s = s*s*(3-2*s); fix[(order[-1]+1+j) % n] = want[-1]*(1-s)+want[0]*s
        a += fix; a[:, 0] += sg*width; lowest, _ = ground(a); lift = np.maximum(-lowest, 0)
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
