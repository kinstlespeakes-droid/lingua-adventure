import json, struct, sys
from pathlib import Path

data = Path(sys.argv[1]).read_bytes()
off, length = 12, struct.unpack_from("<I", data, 8)[0]
doc = binc = None
while off < length:
    clen, ctype = struct.unpack_from("<I4s", data, off)
    chunk = data[off + 8: off + 8 + clen]
    if ctype == b"JSON":
        doc = json.loads(chunk)
    else:
        binc = chunk
    off += 8 + clen


def acc_values(i):
    a = doc["accessors"][i]
    bv = doc["bufferViews"][a["bufferView"]]
    n = {"SCALAR": 1, "VEC3": 3, "VEC4": 4}[a["type"]]
    base = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
    vals = struct.unpack_from("<%df" % (a["count"] * n), binc, base)
    return [tuple(round(v, 3) for v in vals[k * n:(k + 1) * n]) for k in range(a["count"])]


want = sys.argv[2]
for an in doc["animations"]:
    if an["name"] != want:
        continue
    for ch in an["channels"]:
        node = doc["nodes"][ch["target"]["node"]]
        smp = an["samplers"][ch["sampler"]]
        outv = acc_values(smp["output"])
        if len(set(outv)) > 1:
            print(node["name"], ch["target"]["path"], "keys", len(outv), "first", outv[0], "mid", outv[len(outv) // 2], "last", outv[-1])
        else:
            print(node["name"], ch["target"]["path"], "STATIC", outv[0])
for n in doc["nodes"]:
    if n.get("name") in ("castle_door", "door_glow", "block_wall"):
        print("node", n["name"], {k: n.get(k) for k in ("translation", "rotation", "scale")})
