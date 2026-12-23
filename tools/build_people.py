"""Builds the people around the court: spectators, ball kids, line judges, umpire.

usage: python build_people.py <makehuman data folder> <game folder>
Uses the same CC0 data as build_players.py, plus MakeHuman's light body meshes.
Each person is one small mesh with the clothes painted on as colours, stored in
assets/people.bin. Spectators also carry a clapping and a cheering position.
"""
import os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_players as bp

SRC, OUT = sys.argv[1], sys.argv[2]
NAMES = [b[0] for b in bp.BONES]


def body(female, height):
    v = bp.BASE.copy()
    sex = "female" if female else "male"
    files = [(f"caucasian-{sex}-young", 1), (f"universal-{sex}-young-averagemuscle-averageweight", 1),
             (f"proportions/{sex}-young-averagemuscle-averageweight-idealproportions", .6)]
    for name, amount in files:
        i, d = bp.read_target("macrodetails/" + name)
        v[i] += d * amount
    ids = [c[0] for f in bp.GROUPS["body"] for c in f]
    low, high = v[ids, 1].min(), v[ids, 1].max()
    return (v - [0, low, 0]) * height / (high - low) * [-1, 1, -1]


def turn(a, b):
    """The smallest rotation that takes direction a to direction b."""
    a, b = a / np.linalg.norm(a), np.array(b, float) / np.linalg.norm(b)
    x = np.cross(a, b)
    c = a @ b
    k = np.array([[0, -x[2], x[1]], [x[2], 0, -x[0]], [-x[1], x[0], 0]])
    return np.eye(3) + k + k @ k / (1 + c)


NEXT = {"upperarm1": "forearm1", "forearm1": "hand", "thigh": "shin", "shin": "foot"}


def pose(v, w, J, aims, lean=0.0, sink=0.0):
    """aims: which way limbs point, for the right side; the left side is mirrored."""
    R = np.array([[1, 0, 0], [0, np.cos(lean), -np.sin(lean)], [0, np.sin(lean), np.cos(lean)]])
    G, P = {}, {}
    for name, parent, _, _ in bp.BONES:
        if parent is None:
            G[name], P[name] = np.eye(3), J[name] - [0, sink, 0]
            continue
        P[name] = P[parent] + G[parent] @ (J[name] - J[parent])
        part, _, side = name.partition(".")
        G[name] = R if name == "spine1" else G[parent]
        key = part + "." + side if part + "." + side in aims else part
        if key in aims and part in NEXT:
            rest = J[f"{NEXT[part]}.{side}"] - J[name]
            want = np.array(aims[key], float)
            if side == "L":
                want = want * [-1, 1, 1]
            G[name] = turn(rest, want)
        if part in ("foot", "toe"):
            G[name] = np.eye(3)
    out = np.zeros_like(v)
    for k, name in enumerate(NAMES):
        out += w[:, k:k + 1] * (P[name] + (v - J[name]) @ G[name].T)
    return out


SIT = {"thigh": (.14, -.10, -1), "shin": (.02, -1, .10)}
REST = {**SIT, "upperarm1": (.22, -1, -.22), "forearm1": (-.30, -.30, -1)}
CLAP = {**SIT, "upperarm1": (.30, -.80, -.42), "forearm1": (-.62, .45, -.80)}
CHEER = {**SIT, "upperarm1": (.42, .75, -.35), "forearm1": (-.10, 1, -.12)}
STAND = {"upperarm1": (.20, -1, .28), "forearm1": (-.55, -.85, .30)}
KNEEL = {"thigh.R": (.10, -1, -.05), "shin.R": (.02, -.12, 1), "thigh.L": (.10, -.05, -1), "shin.L": (.0, -1, .05),
         "upperarm1": (.15, -1, -.35), "forearm1": (-.20, -.55, -1)}
UMPIRE = {**SIT, "upperarm1": (.20, -1, -.10), "forearm1": (-.15, -.10, -1)}

# colour: 0 skin, 1 shirt, 2 trousers, 3 hair, 4 shoes. The game picks the real colours.


def person(mesh, female, height, poses, sleeves="short", legs="long", hat=False, sink=0.0, lean=0.0):
    v = body(female, height)
    J = {b[0]: bp.joint(v, b[2]) for b in bp.BONES}
    folder = f"{SRC}/proxymeshes/{mesh}"
    refs, rw, off, scale, _ = bp.read_fit(f"{folder}/{mesh}.proxy")
    p = bp.fit(v, refs, rw, off, scale)
    w = bp.cloth_weights(refs, rw)
    _, _, groups = bp.read_obj(f"{folder}/{mesh}.obj")
    faces = [[c[0] for c in f] for g in groups.values() for f in g]
    n = bp.normals(p, [[(i, 0) for i in f] for f in faces])
    main = np.array(NAMES)[w.argmax(1)]
    kind = np.zeros(len(p), int)
    for i, name in enumerate(main):
        part = name.split(".")[0]
        if part in ("spine1", "spine2", "chest", "clavicle", "upperarm1") or (part == "neck" and p[i, 1] < J["neck"][1]):
            kind[i] = 1
        elif part == "upperarm2" or (sleeves == "long" and part.startswith("forearm")):
            kind[i] = 1 if sleeves == "long" or part == "upperarm2" else 0
        elif part in ("hips", "thigh") or (part == "shin" and legs == "long"):
            kind[i] = 2
        elif part in ("foot", "toe"):
            kind[i] = 4
        elif part == "head":
            skull = p[i] - (J["head"] + [0, height * .055, 0])
            top = skull[1] > height * .030 and skull[2] > -height * .042
            back = skull[2] > height * (.004 if female else .022) and skull[1] > -height * (.055 if female else .012)
            kind[i] = 3 if top or back or skull[1] > height * .052 else 0
    if legs == "short":
        kind[(kind == 2) & (p[:, 1] < J["shin.L"][1] + .09 * height)] = 0
    puff = np.array([0.0, .012, .012, .016, .008])[kind]
    if hat:
        puff[kind == 3] = .022
    p = p + n * puff[:, None]
    made = [pose(p, w, J, a, lean, sink) for a in poses]
    q = made[0]
    if hat:  # a peak
        front = J["head"] + [0, height * .088, -height * .075]
        shift = q[np.argmax(p[:, 1])] - p[np.argmax(p[:, 1])]
        base = len(p)
        rim = np.array([[-.075, 0, 0], [.075, 0, 0], [.055, -.014, -.075], [-.055, -.014, -.075]]) + front + shift
        made = [np.vstack([m, rim]) for m in made]
        kind = np.concatenate([kind, [3] * 4])
        faces = faces + [[base, base + 1, base + 2, base + 3], [base + 3, base + 2, base + 1, base]]
    # split where colours change, so clothes have clean edges
    index, pick, colour, tri = {}, [], [], []
    for f in faces:
        c = np.bincount(kind[f], minlength=5).argmax()
        for a in range(1, len(f) - 1):
            for i in (f[0], f[a], f[a + 1]):
                if (i, c) not in index:
                    index[(i, c)] = len(pick)
                    pick.append(i)
                    colour.append(c)
                tri.append(index[(i, c)])
    nn = bp.normals(made[0], [[(i, 0) for i in f] for f in faces])[pick]
    layers = [m[pick] for m in made]
    return layers, nn, np.array(colour), np.array(tri)


PEOPLE = {
    "man": person("proxy741", False, 1.78, [REST, CLAP, CHEER], lean=-.10),
    "woman": person("proxy741", True, 1.67, [REST, CLAP, CHEER], lean=-.08),
    "judge": person("male1591", False, 1.80, [STAND], sleeves="long"),
    "kid": person("male1591", False, 1.55, [KNEEL], legs="short", hat=True, sink=.36, lean=-.22),
    "umpire": person("male1591", False, 1.78, [UMPIRE], sleeves="long", hat=True),
}
with open(f"{OUT}/assets/people.bin", "wb") as f:
    f.write(struct.pack("<i", len(PEOPLE)))
    for name, (layers, n, colour, tri) in PEOPLE.items():
        seat = layers[0][:, 1].min() if name in ("judge", "kid") else 0.0
        f.write(name.encode().ljust(16, b"\0"))
        f.write(struct.pack("<iii", len(n), len(tri), len(layers)))
        for part in [layers[0] - [0, seat, 0], n] + [m - layers[0] for m in layers[1:]]:
            f.write(part.astype("<f4").tobytes())
        f.write(colour.astype("<i4").tobytes())
        f.write(tri.astype("<i4").tobytes())
        print(name, len(n), "vertices", len(tri) // 3, "triangles", np.round([layers[0].min(0), layers[0].max(0)], 2).tolist(), np.bincount(colour).tolist())
