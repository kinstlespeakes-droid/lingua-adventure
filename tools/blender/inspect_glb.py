import json
import struct
import sys
from pathlib import Path


def read_glb(path):
    data = Path(path).read_bytes()
    magic, version, length = struct.unpack_from("<4sII", data, 0)
    assert magic == b"glTF", path
    off = 12
    doc, binchunk = None, b""
    while off < length:
        clen, ctype = struct.unpack_from("<I4s", data, off)
        chunk = data[off + 8: off + 8 + clen]
        if ctype == b"JSON":
            doc = json.loads(chunk)
        elif ctype == b"BIN\x00":
            binchunk = chunk
        off += 8 + clen
    return doc, binchunk, len(data)


def image_size(doc, binchunk):
    out = []
    for img in doc.get("images", []):
        bv = doc["bufferViews"][img["bufferView"]]
        raw = binchunk[bv.get("byteOffset", 0): bv.get("byteOffset", 0) + bv["byteLength"]]
        if raw[:2] == b"\xff\xd8":  # JPEG: scan SOF markers
            i = 2
            while i < len(raw):
                if raw[i] != 0xFF:
                    i += 1
                    continue
                marker = raw[i + 1]
                seglen = struct.unpack(">H", raw[i + 2:i + 4])[0]
                if marker in (0xC0, 0xC1, 0xC2):
                    h, w = struct.unpack(">HH", raw[i + 5:i + 9])
                    out.append((img.get("mimeType"), w, h, len(raw)))
                    break
                i += 2 + seglen
        elif raw[:8] == b"\x89PNG\r\n\x1a\n":
            w, h = struct.unpack(">II", raw[16:24])
            out.append((img.get("mimeType"), w, h, len(raw)))
    return out


for p in sys.argv[1:]:
    doc, binchunk, size = read_glb(p)
    tris = 0
    for mesh in doc.get("meshes", []):
        for prim in mesh["primitives"]:
            if "indices" in prim:
                tris += doc["accessors"][prim["indices"]]["count"] // 3
    skins = doc.get("skins", [])
    joints = [doc["nodes"][j]["name"] for s in skins for j in s["joints"]]
    anims = {}
    for a in doc.get("animations", []):
        mx = 0.0
        for smp in a["samplers"]:
            acc = doc["accessors"][smp["input"]]
            mx = max(mx, acc.get("max", [0])[0])
        anims[a["name"]] = round(mx, 3)
    mats = [m["name"] for m in doc.get("materials", [])]
    print(json.dumps(dict(file=Path(p).name, bytes=size, tris=tris, joints=joints, animations=anims,
                          images=image_size(doc, binchunk), materials=mats), ensure_ascii=False))
