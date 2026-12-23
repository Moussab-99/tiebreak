"""Builds the game's player models from MakeHuman's CC0 data.

usage: python build_players.py <makehuman data folder> <game folder>
Needs numpy and pillow. Only needed again to change how the players look;
the finished models are in assets/players.
"""
import json, os, struct, sys
import numpy as np
from PIL import Image

SRC, OUT = sys.argv[1], sys.argv[2]

# ------------------------------------------------------------------ the players
# muscle and weight run 0..1 with 0.5 average. face lists shape files and amounts.
PLAYERS = {
    "alcaraz": dict(height=1.83, muscle=.80, weight=.50, skin="olive", hair="short01", eyes="brown", brow="eyebrow001", face={
        "head/head-oval": .5, "nose/nose-scale-vert-incr": .25, "chin/chin-width-decr": .2, "mouth/mouth-scale-horiz-incr": .25, "forehead/forehead-scale-vert-decr": .2}),
    "sinner": dict(height=1.91, muscle=.58, weight=.30, skin="fair", hair="short02", eyes="brownlight", brow="eyebrow006", cap=True, face={
        "head/head-rectangular": .45, "head/head-fat-decr": .5, "nose/nose-scale-vert-incr": .3, "nose/nose-point-width-decr": .3, "chin/chin-height-incr": .25}),
    "djokovic": dict(height=1.88, muscle=.64, weight=.36, skin="light", hair="short04", eyes="brown", brow="eyebrow002", face={
        "head/head-invertedtriangular": .4, "head/head-fat-decr": .4, "chin/chin-prominent-incr": .3, "head/head-age-incr": .25, "forehead/forehead-scale-vert-incr": .15}),
    "zverev": dict(height=1.98, muscle=.68, weight=.44, skin="light", hair="short03", eyes="brownlight", brow="eyebrow003", band=True, face={
        "head/head-rectangular": .5, "nose/nose-scale-vert-incr": .35, "cheek/l-cheek-bones-incr": .4, "cheek/r-cheek-bones-incr": .4}),
    "shelton": dict(height=1.93, muscle=.84, weight=.52, skin="brown", hair="afro01", eyes="brown", brow="eyebrow004", african=.55, face={
        "head/head-oval": .5, "chin/chin-width-incr": .2}),
    "medvedev": dict(height=1.98, muscle=.50, weight=.28, skin="fair", hair="short04", eyes="bluegreen", brow="eyebrow006", face={
        "head/head-diamond": .4, "nose/nose-scale-depth-incr": .3, "head/head-fat-decr": .5, "forehead/forehead-scale-vert-incr": .35}),
    "fritz": dict(height=1.96, muscle=.74, weight=.50, skin="olive", hair="short02", eyes="green", brow="eyebrow001", band=True, face={
        "head/head-square": .5, "chin/chin-width-incr": .35, "chin/chin-jaw-drop-incr": .15}),
    "musetti": dict(height=1.85, muscle=.62, weight=.40, skin="light", hair="short02", eyes="brown", brow="eyebrow002", face={
        "head/head-oval": .6, "nose/nose-hump-incr": .25, "mouth/mouth-scale-vert-incr": .2}),
}
GENERAL = {"torso/torso-vshape-incr": .35, "stomach/stomach-tone-incr": .5, "torso/torso-muscle-dorsi-incr": .25}


# ------------------------------------------------------------------ reading files
def read_obj(path):
    v, vt, groups, name = [], [], {}, "all"
    for line in open(path, encoding="utf8", errors="replace"):
        p = line.split()
        if not p:
            continue
        if p[0] == "v":
            v.append([float(x) for x in p[1:4]])
        elif p[0] == "vt":
            vt.append([float(x) for x in p[1:3]])
        elif p[0] == "g":
            name = p[1] if len(p) > 1 else "all"
        elif p[0] == "f":
            c = [q.split("/") for q in p[1:]]
            groups.setdefault(name, []).append([(int(q[0]) - 1, int(q[1]) - 1 if len(q) > 1 and q[1] else 0) for q in c])
    return np.array(v), np.array(vt if vt else [[0, 0]]), groups


def read_target(name):
    i, d = [], []
    for line in open(f"{SRC}/targets/{name}.target"):
        p = line.split()
        if len(p) == 4 and p[0].isdigit():
            i.append(int(p[0]))
            d.append([float(x) for x in p[1:]])
    return np.array(i, int), np.array(d).reshape(-1, 3)


def read_fit(path):
    """mhclo: how each clothing vertex hangs on three body vertices."""
    refs, w, off, scale, gone, part = [], [], [], {}, set(), None
    for line in open(path, encoding="utf8", errors="replace"):
        p = line.split()
        if not p or p[0].startswith("#"):
            continue
        if p[0] in ("x_scale", "y_scale", "z_scale"):
            scale[p[0][0]] = (int(p[1]), int(p[2]), float(p[3]))
        elif p[0] == "verts":
            part = "v"
        elif p[0] == "delete_verts":
            part = "d"
        elif part == "v" and p[0].lstrip("-").isdigit():
            if len(p) == 1:
                refs.append([int(p[0])] * 3); w.append([1, 0, 0]); off.append([0, 0, 0])
            else:
                refs.append([int(x) for x in p[:3]]); w.append([float(x) for x in p[3:6]])
                off.append([float(x) for x in p[6:9]] if len(p) >= 9 else [0, 0, 0])
        elif part == "d":
            q = [x for x in p]
            k = 0
            while k < len(q):
                if k + 2 < len(q) and q[k + 1] == "-":
                    gone.update(range(int(q[k]), int(q[k + 2]) + 1)); k += 3
                else:
                    gone.add(int(q[k])); k += 1
    return np.array(refs), np.array(w), np.array(off), scale, gone


BASE, BASE_UV, GROUPS = read_obj(f"{SRC}/3dobjs/base.obj")
RIG = json.load(open(f"{SRC}/rigs/default.mhskel"))
WEIGHTS = json.load(open(f"{SRC}/rigs/default_weights.mhw"))["weights"]

# ------------------------------------------------------------------ skeleton
# game bone: (parent, joint it starts at, MakeHuman bones it takes over)
BONES = [("hips", None, "root", ["root", "pelvis.L", "pelvis.R"]),
         ("spine1", "hips", "spine05", ["spine05", "spine04"]),
         ("spine2", "spine1", "spine03", ["spine03"]),
         ("chest", "spine2", "spine02", ["spine02", "spine01", "breast.L", "breast.R"]),
         ("neck", "chest", "neck01", ["neck01", "neck02"]),
         ("head", "neck", "neck03", ["neck03", "head"])]
for s in "LR":
    BONES += [(f"clavicle.{s}", "chest", f"clavicle.{s}", [f"clavicle.{s}", f"shoulder01.{s}"]),
              (f"upperarm1.{s}", f"clavicle.{s}", f"upperarm01.{s}", [f"upperarm01.{s}"]),
              (f"upperarm2.{s}", f"upperarm1.{s}", f"upperarm02.{s}", [f"upperarm02.{s}"]),
              (f"forearm1.{s}", f"upperarm2.{s}", f"lowerarm01.{s}", [f"lowerarm01.{s}"]),
              (f"forearm2.{s}", f"forearm1.{s}", f"lowerarm02.{s}", [f"lowerarm02.{s}"]),
              (f"hand.{s}", f"forearm2.{s}", f"wrist.{s}", [f"wrist.{s}"] + [f"metacarpal{k}.{s}" for k in range(1, 5)])]
    for f in range(1, 6):
        for k in range(1, 4):
            BONES.append((f"finger{f}{k}.{s}", f"hand.{s}" if k == 1 else f"finger{f}{k-1}.{s}", f"finger{f}-{k}.{s}", [f"finger{f}-{k}.{s}"]))
    BONES += [(f"thigh.{s}", "hips", f"upperleg01.{s}", [f"upperleg01.{s}", f"upperleg02.{s}"]),
              (f"shin.{s}", f"thigh.{s}", f"lowerleg01.{s}", [f"lowerleg01.{s}", f"lowerleg02.{s}"]),
              (f"foot.{s}", f"shin.{s}", f"foot.{s}", [f"foot.{s}"]),
              (f"toe.{s}", f"foot.{s}", f"toe2-1.{s}", [])]
INDEX = {b[0]: i for i, b in enumerate(BONES)}
OWNER = {m: b[0] for b in BONES for m in b[3]}
for name in RIG["bones"]:
    if name in OWNER:
        continue
    OWNER[name] = ("toe." + name[-1]) if name.startswith("toe") else "head"

BODY_W = np.zeros((len(BASE), len(BONES)))
for name, pairs in WEIGHTS.items():
    if name in OWNER:
        for i, w in pairs:
            BODY_W[i, INDEX[OWNER[name]]] += w
bare = BODY_W.sum(1) < 1e-6
if bare.any():  # helper geometry without weights copies the nearest body vertex
    have = np.where(~bare)[0]
    for i in np.where(bare)[0]:
        BODY_W[i] = BODY_W[have[np.argmin(((BASE[have] - BASE[i]) ** 2).sum(1))]]
BODY_W /= BODY_W.sum(1, keepdims=True)


# ------------------------------------------------------------------ shaping
def shape(p):
    v = BASE.copy()

    def add(name, amount):
        if amount > 1e-4:
            i, d = read_target(name)
            v[i] += d * amount
    african = p.get("african", 0.0)
    add("macrodetails/caucasian-male-young", 1 - african)
    add("macrodetails/african-male-young", african)
    m, w = p["muscle"], p["weight"]
    ms = {"maxmuscle": max(0, m * 2 - 1), "minmuscle": max(0, 1 - m * 2)}
    ms["averagemuscle"] = 1 - sum(ms.values())
    ws = {"maxweight": max(0, w * 2 - 1), "minweight": max(0, 1 - w * 2)}
    ws["averageweight"] = 1 - sum(ws.values())
    tall = np.clip((p["height"] - 1.75) / 0.45, 0, 1)
    for a, x in ms.items():
        for b, y in ws.items():
            add(f"macrodetails/universal-male-young-{a}-{b}", x * y)
            add(f"macrodetails/height/male-young-{a}-{b}-maxheight", x * y * tall)
            add(f"macrodetails/proportions/male-young-{a}-{b}-idealproportions", x * y * .7)
    for name, amount in {**GENERAL, **p["face"]}.items():
        add(name, amount)
    return v


def fit(v, refs, w, off, scale):
    out = np.einsum("ijk,ij->ik", v[refs], w)
    s = [abs(v[scale[a][0], k] - v[scale[a][1], k]) / scale[a][2] if a in scale else 1.0 for k, a in enumerate("xyz")]
    return out + off * np.array(s) * [-1, 1, -1]  # bodies face -z here, the files face +z


def cloth_weights(refs, w):
    x = np.einsum("ijk,ij->ik", BODY_W[refs], np.clip(w, 0, None))
    return x / x.sum(1, keepdims=True)


# ------------------------------------------------------------------ meshes
def normals(v, faces):
    n = np.zeros_like(v)
    for f in faces:
        i = [c[0] for c in f]
        a = np.cross(v[i[1]] - v[i[0]], v[i[2]] - v[i[0]])
        if len(i) == 4:
            a = a + np.cross(v[i[2]] - v[i[0]], v[i[3]] - v[i[0]])
        for k in i:
            n[k] += a
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)


def subdivide(v, uv, w, faces):
    """One smoothing step (Catmull-Clark) that keeps open edges in place."""
    edge, fp = {}, []
    for k, f in enumerate(faces):
        ids = [c[0] for c in f]
        fp.append(v[ids].mean(0))
        for a, b in zip(ids, ids[1:] + ids[:1]):
            edge.setdefault((min(a, b), max(a, b)), []).append(k)
    fp = np.array(fp)
    n = len(v)
    nv, nw, eid = list(v), list(w), {}
    acc_f, acc_e, cnt, rim = np.zeros_like(v), np.zeros_like(v), np.zeros(n), {}
    for (a, b), fs in edge.items():
        mid = (v[a] + v[b]) / 2
        eid[(a, b)] = len(nv)
        nv.append(mid if len(fs) == 1 else (v[a] + v[b] + fp[fs[0]] + fp[fs[1]]) / 4)
        nw.append((w[a] + w[b]) / 2)
        for x in (a, b):
            acc_e[x] += mid
            cnt[x] += 1
        if len(fs) == 1:
            rim.setdefault(a, []).append(b)
            rim.setdefault(b, []).append(a)
    fc = np.zeros(n)
    for k, f in enumerate(faces):
        for c in f:
            acc_f[c[0]] += fp[k]
            fc[c[0]] += 1
    for i in range(n):
        if i in rim:
            if len(rim[i]) == 2:
                nv[i] = v[i] * .75 + (v[rim[i][0]] + v[rim[i][1]]) * .125
        elif fc[i] >= 3:
            nv[i] = (acc_f[i] / fc[i] + 2 * acc_e[i] / cnt[i] + (fc[i] - 3) * v[i]) / fc[i]
    nuv, nf, uvkey = list(uv), [], {}

    def uvmid(a, b):
        key = (min(a, b), max(a, b))
        if key not in uvkey:
            uvkey[key] = len(nuv)
            nuv.append((uv[a] + uv[b]) / 2)
        return uvkey[key]
    for k, f in enumerate(faces):
        c = len(nv)
        nv.append(fp[k])
        nw.append(w[[q[0] for q in f]].mean(0))
        cu = len(nuv)
        nuv.append(uv[[q[1] for q in f]].mean(0))
        m = len(f)
        for j in range(m):
            a, b, z = f[j], f[(j + 1) % m], f[j - 1]
            nf.append([a, (eid[(min(a[0], b[0]), max(a[0], b[0]))], uvmid(a[1], b[1])), (c, cu),
                       (eid[(min(a[0], z[0]), max(a[0], z[0]))], uvmid(a[1], z[1]))])
    return np.array(nv), np.array(nuv), np.array(nw), nf


class Part:
    def __init__(self, name, v, uv, w, faces, rest=None):
        self.name = name
        n = normals(v, faces)
        seen, p, nn, t, ww, r, tri = {}, [], [], [], [], [], []
        rest = v if rest is None else rest
        for f in faces:
            ids = []
            for i, u in f:
                if (i, u) not in seen:
                    seen[(i, u)] = len(p)
                    p.append(v[i]); nn.append(n[i]); ww.append(w[i]); r.append(rest[i][:2])
                    t.append([uv[u][0], 1 - uv[u][1]])
                ids.append(seen[(i, u)])
            for k in range(1, len(ids) - 1):
                tri.append([ids[0], ids[k], ids[k + 1]])
        self.p, self.n, self.t, self.r = (np.array(x, np.float32) for x in (p, nn, t, r))
        self.tri = np.array(tri, np.uint32)
        ww = np.array(ww)
        top = np.argsort(-ww, axis=1)[:, :4]
        val = np.take_along_axis(ww, top, 1)
        self.j = top.astype(np.uint8)
        self.w = (val / val.sum(1, keepdims=True)).astype(np.float32)


def write_glb(path, parts, joints):
    blob, views, acc = bytearray(), [], []

    def put(a, kind, comp, target=None, bounds=False):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": a.nbytes, **({"target": target} if target else {})})
        blob.extend(a.tobytes())
        x = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a), "type": kind}
        if bounds:
            x["min"], x["max"] = a.min(0).tolist(), a.max(0).tolist()
        acc.append(x)
        return len(acc) - 1
    prims, mats = [], []
    for q in parts:
        mats.append({"name": q.name})
        prims.append({"attributes": {"POSITION": put(q.p, "VEC3", 5126, 34962, True), "NORMAL": put(q.n, "VEC3", 5126, 34962),
                      "TEXCOORD_0": put(q.t, "VEC2", 5126, 34962), "TEXCOORD_1": put(q.r, "VEC2", 5126, 34962),
                      "JOINTS_0": put(q.j, "VEC4", 5121, 34962), "WEIGHTS_0": put(q.w, "VEC4", 5126, 34962)},
                      "indices": put(q.tri.reshape(-1, 1), "SCALAR", 5125, 34963), "material": len(mats) - 1})
    nodes = []
    for i, (name, parent, _, _) in enumerate(BONES):
        at = joints[i] - (joints[INDEX[parent]] if parent else 0)
        nodes.append({"name": name.replace(".", "_"), "translation": [float(x) for x in at]})
        kids = [k for k, b in enumerate(BONES) if b[1] == name]
        if kids:
            nodes[-1]["children"] = kids
    inv = np.tile(np.eye(4, dtype=np.float32), (len(BONES), 1, 1))
    inv[:, 3, :3] = -joints  # column-major translation
    skin = {"joints": list(range(len(BONES))), "skeleton": 0, "inverseBindMatrices": put(inv.reshape(-1, 16), "MAT4", 5126)}
    nodes.append({"name": "body", "mesh": 0, "skin": 0})
    doc = {"asset": {"version": "2.0", "generator": "build_players.py, from MakeHuman CC0 data"}, "scene": 0,
           "scenes": [{"nodes": [0, len(nodes) - 1]}], "nodes": nodes, "meshes": [{"name": "body", "primitives": prims}],
           "skins": [skin], "materials": mats, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(blob)}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    blob.extend(b"\0" * (-len(blob) % 4))
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob)))
        f.write(struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob), 0x004E4942) + blob)


# ------------------------------------------------------------------ one player
def joint(v, name, end="head"):
    return v[RIG["joints"][RIG["bones"][name][end]]].mean(0)


def garment(v, folder, name=None):
    d = f"{SRC}/{folder}"
    files = os.listdir(d)
    refs, w, off, scale, gone = read_fit(f"{d}/" + next(f for f in files if f.endswith(".mhclo")))
    ov, ouv, og = read_obj(f"{d}/" + next(f for f in files if f.endswith(".obj")))
    faces = [f for g in og.values() for f in g]
    return fit(v, refs, w, off, scale), ouv, cloth_weights(refs, w), faces, gone


def build(name, p):
    v = shape(p)
    ground = v[[c[0] for f in GROUPS["body"] for c in f], 1].min()
    top = v[[c[0] for f in GROUPS["body"] for c in f], 1].max()
    k = (p["height"] - 0.02) / (top - ground)     # to metres, leaving room for soles
    v = (v - [0, ground, 0]) * k * [-1, 1, -1]    # face -z, like everything in the game
    J = {b[0]: joint(v, b[2]) for b in BONES}
    n_body = normals(v, GROUPS["body"])
    crotch = J["thigh.L"][1] - 0.075
    knee, waist = J["shin.L"][1], J["spine1"][1] + 0.02
    parts, hidden = [], set()

    # shirt: untucked, a touch loose
    sv, suv, sw, sf, _ = garment(v, "clothes/namuhekam_male_polo_shirt")
    low = sv[:, 1].min()
    loose = 1 - np.clip((sv[:, 1] - low) / 0.20, 0, 1)
    loose[np.abs(sv[:, 0]) > 0.24] = 0
    around = sv * [1, 0, 1] - J["spine2"] * [1, 0, 1]   # hang the hem straight out from the waist
    around /= np.maximum(np.linalg.norm(around, axis=1, keepdims=True), 1e-6)
    facing = normals(sv, sf)
    # the hem is folded inwards: drop the inside layer, it would poke through
    inside = (np.einsum("ij,ij->i", facing, around) < 0.15) & (sv[:, 1] < low + 0.09) & (np.abs(sv[:, 0]) < 0.24)
    hem_y = low + 0.045
    sf = [f for f in sf if not any(inside[c[0]] for c in f)
          and (abs(sv[f[0][0], 0]) > 0.24 or sv[[c[0] for c in f], 1].mean() > hem_y)]
    count = {}
    for f in sf:
        ids = [c[0] for c in f]
        for a, b in zip(ids, ids[1:] + ids[:1]):
            count[(min(a, b), max(a, b))] = count.get((min(a, b), max(a, b)), 0) + 1
    rim = {i for e, n in count.items() if n == 1 for i in e}
    for i in {c[0] for f in sf for c in f}:
        if abs(sv[i, 0]) < 0.24 and (sv[i, 1] < hem_y or (i in rim and sv[i, 1] < low + 0.12)):
            sv[i, 1] = hem_y
    sv = sv + normals(sv, sf) * (0.006 * (1 - loose))[:, None] + around * (0.020 * loose)[:, None]
    parts.append(Part("shirt", sv, suv, sw, sf))
    # shorts, grown from the body's own helper suit: loose, to just above the knee
    hem = knee + 0.075
    keep = [f for f in GROUPS["helper-tights"] if hem - 0.03 < v[[c[0] for c in f], 1].mean() < waist + 0.02]
    used = sorted({c[0] for f in keep for c in f})
    back = {i: q for q, i in enumerate(used)}
    hv, hw = v[used].copy(), BODY_W[used].copy()
    hf = [[(back[c[0]], c[1]) for c in f] for f in keep]
    hn = normals(hv, hf)
    down = np.clip((waist - hv[:, 1]) / (waist - hem), 0, 1)
    hv += hn * (0.002 + 0.034 * down ** 1.3)[:, None]
    inner = (np.abs(hv[:, 0]) < 0.012) & (hv[:, 1] < crotch + 0.03)
    hv[inner, 0] = np.sign(v[used][inner, 0]) * 0.006
    rim_y = hv[:, 1] < hem + 0.012
    hv[rim_y, 1] = hem
    hv, huv, hw, hf = subdivide(hv, BASE_UV, hw, hf)
    parts.append(Part("shorts", hv, huv, hw, hf))

    zv, zuv, zw, zf, _ = garment(v, "clothes/shoes06")
    parts.append(Part("shoes", zv, zuv, zw, zf))
    sock_top = zv[:, 1].max()

    # hair, or what shows under a cap
    if p.get("cap"):
        cv, cuv, cw, cf, _ = garment(v, "clothes/toigo_maga_hat")
        head_only = np.zeros_like(cw)
        head_only[:, INDEX["head"]] = 1
        parts.append(Part("cap", cv, cuv, head_only, cf))
        brim = np.percentile(cv[:, 1], 30)
    gv, guv, gw, gf, _ = garment(v, "hair/" + p["hair"])
    rigid = np.zeros_like(gw)
    rigid[:, INDEX["head"]] = 1
    if p.get("cap"):
        gf = [f for f in gf if gv[[c[0] for c in f], 1].max() < brim + 0.004]
        gv = gv - normals(gv, gf) * 0.004
    parts.append(Part("hair", gv, guv, rigid, gf))
    for part, folder in (("eyes", "eyes/high-poly"), ("brows", "eyebrows/" + p["brow"]), ("lashes", "eyelashes/eyelashes01")):
        ev, euv, ew, ef, _ = garment(v, folder)
        parts.append(Part(part, ev, euv, ew, ef))
    if p.get("band"):
        # a headband: a ring just outside the hair, sloping up a little at the front
        level = J["head"][1] + (top * k - ground * k - J["head"][1]) * 0.66
        near = np.concatenate([gv[np.abs(gv[:, 1] - level) < 0.03], v[:13380][np.abs(v[:13380, 1] - level) < 0.02]])
        mid = (near[:, [0, 2]].max(0) + near[:, [0, 2]].min(0)) / 2
        ring, sides = [], 40
        for y, grow in ((-.019, .000), (-.015, .003), (0, .004), (.015, .003), (.019, .000)):
            for s in range(sides):
                a = 2 * np.pi * s / sides
                d = np.array([np.sin(a), np.cos(a)])
                r = np.percentile((near[:, [0, 2]] - mid) @ d, 99) + grow
                ring.append([mid[0] + d[0] * r, level + y - d[1] * .016, mid[1] + d[1] * r])
        ring = np.array(ring)
        bf = [[(r * sides + s, 0), (r * sides + (s + 1) % sides, 0), ((r + 1) * sides + (s + 1) % sides, 0), ((r + 1) * sides + s, 0)]
              for r in range(4) for s in range(sides)]
        bw = np.zeros((len(ring), len(BONES)))
        bw[:, INDEX["head"]] = 1
        parts.append(Part("band", ring, np.zeros((1, 2)), bw, bf))

    # skin: leave out what clothes always cover, so it can never poke through
    arm = np.array([BODY_W[:, INDEX[f"{b}.{s}"]] for b in ("upperarm1", "upperarm2", "forearm1", "forearm2", "hand") for s in "LR"]).sum(0)
    out = np.abs(v[:, 0])
    sleeve = np.abs(sv[:, 0]).max()
    collar = J["neck"][1] - 0.06
    torso = (v[:, 1] < collar) & (v[:, 1] > waist - 0.10) & (out < sleeve - 0.055) & (v[:, 1] > sv[:, 1].min() + 0.05)
    deep = (n_body[:, 1] < 0.75) | (out > 0.09)
    torso &= deep
    thighs = (v[:, 1] < waist + 0.03) & (v[:, 1] > hem + 0.07) & (arm < 0.02) & (out < 0.32)
    feet = v[:, 1] < sock_top - 0.03
    hide = torso | thighs | feet
    bf = [f for f in GROUPS["body"] if not all(hide[c[0]] for c in f)]
    parts.insert(0, Part("skin", v, BASE_UV, BODY_W, bf))
    joints = np.array([J[b[0]] for b in BONES], np.float32)
    write_glb(f"{OUT}/assets/players/{name}.glb", parts, joints)
    print(name, {q.name: len(q.tri) for q in parts}, "hem %.2f waist %.2f knee %.2f" % (hem, waist, knee))


# ------------------------------------------------------------------ textures
def save(im, name, size, quality=88):
    im = im.resize((size, size), Image.LANCZOS)
    if im.mode == "RGBA":
        im.save(f"{OUT}/assets/players/{name}.webp", quality=quality)
    else:
        im.convert("RGB").save(f"{OUT}/assets/players/{name}.jpg", quality=quality)


def textures():
    def load(folder):
        f = next(x for x in sorted(os.listdir(f"{SRC}/{folder}")) if "diff" in x.lower() and x.endswith("png"))
        return Image.open(f"{SRC}/{folder}/{f}").convert("RGB").resize((2048, 2048), Image.LANCZOS)
    pale, pale2, dark = load("skins/young_caucasian_male"), load("skins/young_caucasian_male2"), load("skins/young_african_male")
    save(pale, "skin_fair", 1536)
    save(Image.blend(pale2, dark, .13), "skin_light", 1536)
    save(Image.blend(pale, dark, .25), "skin_olive", 1536)
    save(Image.blend(pale2, dark, .62), "skin_brown", 1536)
    for h in ("short01", "short02", "short03", "short04", "afro01"):
        d = f"{SRC}/hair/{h}"
        f = next(x for x in os.listdir(d) if "diffuse" in x)
        im = Image.open(f"{d}/{f}").convert("RGBA")
        a = np.asarray(im).astype(float)
        grey = a[..., :3].mean(2)
        solid = a[..., 3] > 128
        grey = np.clip(grey / max(grey[solid].mean(), 1) * 120, 0, 255)  # neutral, tinted in the game
        save(Image.fromarray(np.dstack([grey, grey, grey, a[..., 3]]).astype(np.uint8)), "hair_" + h, 1024, 85)
    for e in ("brown", "brownlight", "bluegreen", "green"):
        save(Image.open(f"{SRC}/eyes/materials/{e}_eye.png").convert("RGBA"), "eyes_" + e, 512)
    for b in {p["brow"] for p in PLAYERS.values()}:
        d = f"{SRC}/eyebrows/{b}"
        save(Image.open(f"{d}/" + next(x for x in os.listdir(d) if x.endswith("png"))).convert("RGBA"), "brows_" + b, 256)
    save(Image.open(f"{SRC}/eyelashes/eyelashes01/eyelashes01.png").convert("RGBA"), "lashes", 256)
    d = f"{SRC}/clothes/shoes06"
    im = Image.open(f"{d}/" + next(x for x in os.listdir(d) if "diffuse" in x)).convert("RGB")
    a = np.asarray(im).astype(float)
    grey = np.clip(a.mean(2) * 0.55 + 125, 0, 250)   # plain white trainers
    save(Image.fromarray(np.dstack([grey] * 3).astype(np.uint8)), "shoes", 1024)
    save(Image.open(f"{SRC}/clothes/namuhekam_male_polo_shirt/Polo_Normal_OpenGL.png").convert("RGB"), "shirt_normal", 1024, 90)
    save(Image.open(f"{SRC}/clothes/namuhekam_male_polo_shirt/Polo_Base_Color.png").convert("RGB"), "shirt_shade", 1024, 88)


if __name__ == "__main__":
    os.makedirs(f"{OUT}/assets/players", exist_ok=True)
    textures()
    for who, spec in PLAYERS.items():
        build(who, spec)
