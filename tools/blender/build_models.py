"""Headless Blender builder for Lingua Adventure Sprint 5 3D assets.

Usage:
  blender -b --factory-startup -P build_models.py -- <app_dir> [teachers|scenes|all]

Teachers: milo, luna, bruno, ruby, ollie, mia -> app/assets/models/characters/<id>.glb
  * One skinned mesh + armature (root, body, head, jaw, mouth, tongue, eye_L, eye_R, arm_L, arm_R)
  * One 1024x1024 palette texture (JPEG in glb)
  * Clips: idle, talk, talk_sun, talk_morning, talk_milk, talk_brush, happy, encourage, correct
Scenes: castle_scene.glb, poppy.glb -> app/assets/models/scenes/
"""
import json
import math
import os
import sys

import bpy
from mathutils import Vector

FPS = 25
ARGV = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
APP_DIR = ARGV[0] if ARGV else os.getcwd()
MODE = ARGV[1] if len(ARGV) > 1 else "all"
CHAR_DIR = os.path.join(APP_DIR, "assets", "models", "characters")
SCENE_DIR = os.path.join(APP_DIR, "assets", "models", "scenes")
REPORT = {}


# ----------------------------------------------------------------- utilities
def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.scene.render.fps = FPS


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


class Palette:
    """8x8 grid of solid colour cells on a single 1024x1024 image."""

    def __init__(self, name):
        self.colors = []
        self.name = name

    def uv(self, hexcol):
        if hexcol not in self.colors:
            self.colors.append(hexcol)
        i = self.colors.index(hexcol)
        cx, cy = i % 8, i // 8
        return ((cx + 0.5) / 8.0, 1.0 - (cy + 0.5) / 8.0)

    def build_material(self):
        size = 1024
        img = bpy.data.images.new(self.name + "_palette", size, size, alpha=False)
        px = [0.0] * (size * size * 4)
        cell = size // 8
        for i, h in enumerate(self.colors):
            r, g, b = hex_rgb(h)
            cx, cy = i % 8, i // 8
            # image rows start at the bottom
            y0 = size - (cy + 1) * cell
            for y in range(y0, y0 + cell):
                base = (y * size + cx * cell) * 4
                for x in range(cell):
                    j = base + x * 4
                    px[j] = r
                    px[j + 1] = g
                    px[j + 2] = b
                    px[j + 3] = 1.0
        img.pixels = px
        img.file_format = "JPEG"
        img.pack()
        mat = bpy.data.materials.new(self.name + "_mat")
        mat.use_nodes = True
        nt = mat.node_tree
        bsdf = nt.nodes.get("Principled BSDF")
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = img
        tex.interpolation = "Closest"
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.55
        return mat


def solid_material(name, hexcol, emission=0.0, rough=0.6):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    r, g, b = hex_rgb(hexcol)
    lin = (srgb_to_linear(r), srgb_to_linear(g), srgb_to_linear(b), 1.0)
    bsdf.inputs["Base Color"].default_value = lin
    bsdf.inputs["Roughness"].default_value = rough
    if emission > 0:
        for key in ("Emission Color", "Emission"):
            if key in bsdf.inputs:
                bsdf.inputs[key].default_value = lin
                break
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission
    return mat


def finish_part(obj, loc, rot, scale):
    obj.location = loc
    obj.rotation_euler = rot
    obj.scale = scale
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    bpy.ops.object.shade_smooth()
    return obj


def add_sphere(seg, rings, loc, scale, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=seg, ring_count=rings, radius=1.0)
    return finish_part(bpy.context.active_object, loc, rot, scale)


def add_cone(verts, loc, scale, rot=(0, 0, 0), r1=1.0, r2=0.0):
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r1, radius2=r2, depth=2.0)
    return finish_part(bpy.context.active_object, loc, rot, scale)


def add_cyl(verts, loc, scale, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=1.0, depth=2.0)
    return finish_part(bpy.context.active_object, loc, rot, scale)


def add_torus(major, minor, loc, rot=(0, 0, 0), maj_seg=32, min_seg=10):
    bpy.ops.mesh.primitive_torus_add(major_radius=major, minor_radius=minor,
                                     major_segments=maj_seg, minor_segments=min_seg)
    return finish_part(bpy.context.active_object, loc, rot, (1, 1, 1))


def add_box(loc, scale, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=2.0)
    obj = finish_part(bpy.context.active_object, loc, rot, scale)
    bpy.ops.object.shade_flat()
    return obj


def tri_count(obj):
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def export_glb(path, animations=True):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    # Every clip ends on the rest pose and NLA strips hold their last frame, so evaluating far past
    # the end guarantees node rest transforms are exported (not a mid-animation pose).
    bpy.context.scene.frame_set(500)
    kwargs = dict(
        filepath=path,
        export_format="GLB",
        export_apply=True,
        export_animations=animations,
        export_animation_mode="NLA_TRACKS",
        export_image_format="JPEG",
        export_image_quality=85,
        export_yup=True,
        export_skins=True,
        export_force_sampling=True,
        export_optimize_animation_size=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
    )
    # Drop any keyword the installed exporter does not know (API drifts between versions).
    for _ in range(len(kwargs)):
        try:
            bpy.ops.export_scene.gltf(**kwargs)
            return
        except TypeError as exc:
            msg = str(exc)
            bad = [k for k in list(kwargs) if f'"{k}"' in msg or f"'{k}'" in msg]
            if not bad:
                raise
            for k in bad:
                if k == "filepath":
                    raise
                print("[export] dropping unsupported option", k)
                kwargs.pop(k)
    raise RuntimeError("glTF export failed")


# ------------------------------------------------------------ teacher specs
TEACHERS = {
    "milo": dict(species="lion", body="#FFC966", head="#FFC966", belly="#FFE7B3",
                 muzzle="#FFF3D6", nose="#6D4C41", accent="#FF7043", extra="#FF8A3D",
                 inner="#FFB74D"),
    "luna": dict(species="cat", body="#EDE7F6", head="#F3EEF8", belly="#FFFFFF",
                 muzzle="#FFFFFF", nose="#EC407A", accent="#AB47BC", extra="#7E57C2",
                 inner="#F8BBD0"),
    "bruno": dict(species="bear", body="#8D6E63", head="#8D6E63", belly="#D7CCC8",
                  muzzle="#FFE0B2", nose="#3E2723", accent="#FFB74D", extra="#6D4C41",
                  inner="#D7CCC8"),
    "ruby": dict(species="bunny", body="#FFFFFF", head="#FFFFFF", belly="#FCE4EC",
                 muzzle="#FFFFFF", nose="#EC407A", accent="#EC407A", extra="#F8BBD0",
                 inner="#F48FB1"),
    "ollie": dict(species="owl", body="#5C6BC0", head="#5C6BC0", belly="#C5CAE9",
                  muzzle="#FFB300", nose="#FFB300", accent="#FFB300", extra="#3949AB",
                  inner="#FFFFFF"),
    "mia": dict(species="panda", body="#FFFFFF", head="#FFFFFF", belly="#FFFFFF",
                muzzle="#FFFFFF", nose="#263238", accent="#26A69A", extra="#263238",
                inner="#263238"),
}
EYE = "#2D2318"
WHITE = "#FFFFFF"
MOUTH = "#5D2E2E"
TONGUE = "#F06292"
CHEEK = "#F8BBD0"

BONE_LAYOUT = {
    # name: (head, tail, parent)
    "root": ((0, 0, 0.0), (0, 0, 0.35), None),
    "body": ((0, 0, 0.35), (0, 0, 1.05), "root"),
    "head": ((0, 0, 1.1), (0, 0, 2.05), "body"),
    "jaw": ((0, -0.22, 1.42), (0, -0.52, 1.36), "head"),
    "mouth": ((0, -0.46, 1.43), (0, -0.60, 1.43), "head"),
    "tongue": ((0, -0.40, 1.38), (0, -0.52, 1.38), "jaw"),
    "eye_L": ((0.2, -0.47, 1.70), (0.2, -0.60, 1.70), "head"),
    "eye_R": ((-0.2, -0.47, 1.70), (-0.2, -0.60, 1.70), "head"),
    "arm_L": ((0.44, 0, 1.12), (0.78, -0.02, 0.62), "body"),
    "arm_R": ((-0.44, 0, 1.12), (-0.78, -0.02, 0.62), "body"),
}


def build_teacher_parts(cid, spec, seg):
    pal = Palette(cid)
    parts = []  # (obj, bone, color)
    rings = max(8, seg // 2)
    lo = max(10, seg // 2)
    lor = max(6, lo // 2)

    def sph(loc, scale, color, bone, s=seg, r=rings, rot=(0, 0, 0)):
        parts.append((add_sphere(s, r, loc, scale, rot), bone, color))

    def cone(loc, scale, color, bone, rot=(0, 0, 0), verts=None):
        parts.append((add_cone(verts or seg, loc, scale, rot), bone, color))

    def cyl(loc, scale, color, bone, rot=(0, 0, 0), verts=None):
        parts.append((add_cyl(verts or lo, loc, scale, rot), bone, color))

    def torus(major, minor, loc, color, bone, rot=(0, 0, 0)):
        parts.append((add_torus(major, minor, loc, rot, seg, max(8, seg // 3)), bone, color))

    sp = spec["species"]
    # --- body
    sph((0, 0, 0.72), (0.56, 0.5, 0.6), spec["body"], "body")
    sph((0, -0.27, 0.68), (0.38, 0.24, 0.42), spec["belly"], "body")
    for sx in (1, -1):
        sph((0.26 * sx, -0.08, 0.17), (0.2, 0.25, 0.17), spec["extra"] if sp == "panda" else spec["body"], "root", lo, lor)
        side = "arm_L" if sx > 0 else "arm_R"
        arm_col = spec["extra"] if sp == "panda" else spec["body"]
        if sp == "owl":  # wings: flattened ellipsoids
            sph((0.6 * sx, 0.02, 0.86), (0.12, 0.28, 0.38), spec["extra"], side, lo, lor, rot=(0, 0.35 * sx, 0))
        else:
            sph((0.6 * sx, -0.01, 0.88), (0.15, 0.15, 0.33), arm_col, side, lo, lor, rot=(0, 0.6 * sx, 0))
            sph((0.79 * sx, -0.03, 0.62), (0.14, 0.14, 0.14), arm_col, side, lo, lor)
    # scarf (accent colour = same theme colour as the 2D avatar border)
    torus(0.42, 0.075, (0, 0, 1.12), spec["accent"], "body")
    # --- head
    sph((0, 0, 1.62), (0.62, 0.56, 0.56), spec["head"], "head")
    if sp == "owl":
        for sx in (1, -1):
            sph((0.21 * sx, -0.42, 1.70), (0.19, 0.08, 0.19), spec["inner"], "head")
        cone((0, -0.58, 1.50), (0.09, 0.09, 0.08), spec["muzzle"], "head", rot=(math.radians(90), 0, 0), verts=lo)
        cone((0, -0.53, 1.38), (0.07, 0.07, 0.05), spec["muzzle"], "jaw", rot=(math.radians(90), 0, 0), verts=lo)
    else:
        sph((0, -0.44, 1.50), (0.28, 0.17, 0.14), spec["muzzle"], "head")
        sph((0, -0.41, 1.37), (0.21, 0.14, 0.09), spec["muzzle"], "jaw")
        sph((0, -0.60, 1.56), (0.08, 0.05, 0.06), spec["nose"], "head", lo, lor)
    sph((0, -0.47, 1.43), (0.13, 0.06, 0.06), MOUTH, "mouth", lo, lor)
    sph((0, -0.47, 1.39), (0.07, 0.05, 0.03), TONGUE, "tongue", lo, lor)
    # eyes (blink by scaling eye bones)
    for sx, bone in ((1, "eye_L"), (-1, "eye_R")):
        if sp == "panda":
            sph((0.2 * sx, -0.43, 1.69), (0.13, 0.06, 0.15), spec["extra"], "head", lo, lor, rot=(0, 0, -0.3 * sx))
        sph((0.2 * sx, -0.49, 1.70), (0.085, 0.05, 0.11), EYE, bone, lo, lor)
        sph((0.225 * sx, -0.535, 1.745), (0.03, 0.02, 0.03), WHITE, bone, 10, 6)
    if sp in ("bunny", "cat", "lion", "bear"):
        for sx in (1, -1):
            sph((0.36 * sx, -0.40, 1.50), (0.09, 0.03, 0.06), CHEEK, "head", lo, lor)
    # --- species ears & extras
    if sp == "lion":
        n = 14
        for i in range(n):
            a = 2 * math.pi * i / n
            sph((0.66 * math.cos(a), 0.12, 1.62 + 0.62 * math.sin(a)), (0.2, 0.16, 0.2), spec["extra"], "head", lo, lor)
        for sx in (1, -1):
            sph((0.42 * sx, -0.02, 2.08), (0.13, 0.08, 0.13), spec["head"], "head", lo, lor)
            sph((0.42 * sx, -0.08, 2.08), (0.07, 0.04, 0.07), spec["inner"], "head", lo, lor)
        # Milo red scarf (红围巾)
        cyl((0.0, -0.02, 1.06), (0.42, 0.36, 0.09), "#E53935", "body", verts=lo)
        sph((0.18, -0.36, 0.88), (0.11, 0.05, 0.18), "#E53935", "body", lo, lor, rot=(0.2, 0, -0.25))
    elif sp == "cat":
        for sx in (1, -1):
            cone((0.36 * sx, 0.0, 2.12), (0.17, 0.08, 0.2), spec["head"], "head", rot=(0, -0.35 * sx, 0), verts=lo)
            cone((0.35 * sx, -0.06, 2.1), (0.1, 0.04, 0.13), spec["inner"], "head", rot=(0, -0.35 * sx, 0), verts=lo)
            for k in (-1, 0, 1):
                cyl((0.4 * sx, -0.5, 1.5 + 0.04 * k), (0.008, 0.008, 0.16), "#757575", "head",
                    rot=(0, math.radians(90), 0.12 * k * sx), verts=6)
        # bow
        sph((0.28, -0.05, 2.12), (0.1, 0.05, 0.07), spec["accent"], "head", lo, lor, rot=(0, 0.4, 0))
        sph((0.44, -0.02, 2.04), (0.1, 0.05, 0.07), spec["accent"], "head", lo, lor, rot=(0, -0.4, 0))
        sph((0.36, -0.06, 2.08), (0.05, 0.05, 0.05), spec["extra"], "head", lo, lor)
    elif sp == "bear":
        for sx in (1, -1):
            sph((0.44 * sx, 0.0, 2.06), (0.15, 0.09, 0.15), spec["head"], "head", lo, lor)
            sph((0.44 * sx, -0.06, 2.06), (0.08, 0.04, 0.08), spec["inner"], "head", lo, lor)
        # Bruno blue tie (蓝领带)
        sph((0.0, -0.45, 0.96), (0.08, 0.05, 0.08), "#1E88E5", "body", lo, lor)
        cone((0.0, -0.46, 0.72), (0.10, 0.04, 0.22), "#1E88E5", "body", rot=(math.pi, 0, 0), verts=8)
    elif sp == "bunny":
        for sx in (1, -1):
            sph((0.2 * sx, 0.02, 2.42), (0.12, 0.08, 0.46), spec["head"], "head", lo, lor, rot=(0, -0.12 * sx, 0))
            sph((0.2 * sx, -0.05, 2.42), (0.06, 0.03, 0.36), spec["inner"], "head", lo, lor, rot=(0, -0.12 * sx, 0))
        # Ruby pink hairpin (粉发卡)
        sph((0.25, -0.09, 2.18), (0.11, 0.04, 0.06), "#FF4081", "head", lo, lor, rot=(0, 0.25, 0))
        sph((0.25, -0.11, 2.18), (0.04, 0.04, 0.04), "#FFF59D", "head", lo, lor)
    elif sp == "owl":
        for sx in (1, -1):
            cone((0.38 * sx, 0.0, 2.12), (0.12, 0.08, 0.2), spec["extra"], "head", rot=(0, -0.45 * sx, 0), verts=lo)
            # Ollie round glasses (圆框眼镜)
            cyl((0.21 * sx, -0.53, 1.66), (0.13, 0.13, 0.02), "#37474F", "head", rot=(math.pi / 2, 0, 0), verts=14)
        cyl((0.0, -0.53, 1.66), (0.08, 0.02, 0.02), "#37474F", "head", rot=(0, math.pi / 2, 0), verts=6)
    elif sp == "panda":
        for sx in (1, -1):
            sph((0.42 * sx, 0.02, 2.05), (0.15, 0.09, 0.15), spec["extra"], "head", lo, lor)
        # Mia bamboo hairclip (竹子发夹)
        cyl((0.28, -0.08, 2.08), (0.035, 0.035, 0.14), "#66BB6A", "head", rot=(0, 0.9, 0), verts=8)
        sph((0.36, -0.09, 2.14), (0.06, 0.03, 0.04), "#A5D6A7", "head", lo, lor, rot=(0, 0.4, 0))
    return pal, parts


def assemble_teacher(cid, spec, seg):
    reset_scene()
    pal, parts = build_teacher_parts(cid, spec, seg)
    mat = pal.build_material()
    for obj, bone, color in parts:
        u, v = pal.uv(color)
        uvl = obj.data.uv_layers.active or obj.data.uv_layers.new()
        for loop in uvl.data:
            loop.uv = (u, v)
        vg = obj.vertex_groups.new(name=bone)
        vg.add(list(range(len(obj.data.vertices))), 1.0, "REPLACE")
        obj.data.materials.clear()
        obj.data.materials.append(mat)
    # palette may have grown after material creation: rebuild image with final colours
    bpy.data.materials.remove(mat)
    mat = pal.build_material()
    bpy.ops.object.select_all(action="DESELECT")
    for obj, _, _ in parts:
        obj.data.materials.clear()
        obj.data.materials.append(mat)
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts[0][0]
    bpy.ops.object.join()
    mesh = bpy.context.active_object
    mesh.name = f"{cid}_mesh"
    tris = tri_count(mesh)

    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.active_object
    arm.name = f"{cid}_rig"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for b in list(eb):
        eb.remove(b)
    for name, (h, t, parent) in BONE_LAYOUT.items():
        b = eb.new(name)
        b.head = Vector(h)
        b.tail = Vector(t)
        b.roll = 0.0
        if parent:
            b.parent = eb[parent]
            b.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for name in ("head", "arm_L", "arm_R"):
        arm.data.bones[name].inherit_scale = "NONE"
    mod = mesh.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    mesh.parent = arm
    return arm, mesh, tris, len(pal.colors)


# ------------------------------------------------------------ animation kit
class Rig:
    def __init__(self, arm):
        self.arm = arm
        self.pb = arm.pose.bones
        for p in self.pb:
            p.rotation_mode = "XYZ"
        self.axes = {}

    def update(self):
        bpy.context.view_layer.update()

    def reset(self):
        for p in self.pb:
            p.rotation_euler = (0, 0, 0)
            p.location = (0, 0, 0)
            p.scale = (1, 1, 1)

    def tail(self, name):
        return self.arm.matrix_world @ self.pb[name].tail

    def detect_rot(self, key, bone, metric):
        self.reset()
        self.update()
        base = self.tail(bone)
        best = None
        for ax in range(3):
            for s in (1, -1):
                self.reset()
                e = [0.0, 0.0, 0.0]
                e[ax] = s * 0.5
                self.pb[bone].rotation_euler = e
                self.update()
                sc = metric(self.tail(bone) - base)
                if best is None or sc > best[0]:
                    best = (sc, ax, s)
        self.reset()
        self.update()
        self.axes[key] = (bone, best[1], best[2])

    def local_axis(self, bone, world_axis):
        m = self.arm.data.bones[bone].matrix_local.to_3x3()
        cols = [Vector((m[0][i], m[1][i], m[2][i])) for i in range(3)]
        scores = [abs(c[world_axis]) for c in cols]
        i = scores.index(max(scores))
        return i, (1 if cols[i][world_axis] > 0 else -1)

    def calibrate(self):
        self.detect_rot("jaw_open", "jaw", lambda d: -d.z)
        self.detect_rot("head_nod", "head", lambda d: -d.y)       # nod forward
        self.detect_rot("head_tilt", "head", lambda d: d.x)       # tilt to model's left
        self.detect_rot("armL_up", "arm_L", lambda d: d.z)
        self.detect_rot("armR_up", "arm_R", lambda d: d.z)
        self.detect_rot("armR_fwd", "arm_R", lambda d: -d.y)
        self.detect_rot("body_lean", "body", lambda d: -d.y)
        self.eye_z = {b: self.local_axis(b, 2)[0] for b in ("eye_L", "eye_R")}
        self.mouth_x = self.local_axis("mouth", 0)[0]
        self.mouth_z = self.local_axis("mouth", 2)[0]
        self.body_up = self.local_axis("body", 2)[0]
        self.root_up = self.local_axis("root", 2)
        self.tongue_up = self.local_axis("tongue", 2)

    # pose helpers -------------------------------------------------------
    def rot(self, key, angle):
        bone, ax, s = self.axes[key]
        e = list(self.pb[bone].rotation_euler)
        e[ax] += s * angle
        self.pb[bone].rotation_euler = e

    def scale_axis(self, bone, ax, value):
        sc = list(self.pb[bone].scale)
        sc[ax] = value
        self.pb[bone].scale = sc

    def blink(self, amount, eyes=("eye_L", "eye_R")):
        for b in eyes:
            self.scale_axis(b, self.eye_z[b], max(0.08, 1.0 - amount))

    def mouth(self, jaw=0.0, width=1.0, height=1.0, tongue=0.0):
        # Amplified so visemes stay readable at small avatar sizes (48-168 px).
        self.rot("jaw_open", jaw * 1.7)
        self.scale_axis("mouth", self.mouth_x, 1.0 + (width - 1.0) * 1.3)
        self.scale_axis("mouth", self.mouth_z, max(0.12, 1.0 + (height - 1.0) * 1.6))
        ax, s = self.tongue_up
        loc = [0.0, 0.0, 0.0]
        loc[ax] = s * tongue
        self.pb["tongue"].location = loc

    def jump(self, h):
        ax, s = self.root_up
        loc = [0.0, 0.0, 0.0]
        loc[ax] = s * h
        self.pb["root"].location = loc

    def breathe(self, amount):
        self.scale_axis("body", self.body_up, 1.0 + amount)

    def key_all(self, frame):
        for p in self.pb:
            p.keyframe_insert("rotation_euler", frame=frame)
            p.keyframe_insert("location", frame=frame)
            p.keyframe_insert("scale", frame=frame)

    def clip(self, name, keys):
        ad = self.arm.animation_data or self.arm.animation_data_create()
        ad.action = None
        for frame, fn in keys:
            self.reset()
            fn(self)
            self.key_all(frame)
        act = ad.action
        act.name = name
        act.use_fake_user = True
        for fc in _fcurves(act):
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
        track = ad.nla_tracks.new()
        track.name = name
        track.strips.new(name, int(keys[0][0]), act)
        ad.action = None
        self.reset()
        return keys[-1][0] / FPS


def _fcurves(act):
    try:
        return list(act.fcurves)
    except AttributeError:  # slotted actions (Blender 4.4+)
        out = []
        for layer in act.layers:
            for strip in layer.strips:
                for bag in strip.channelbags:
                    out.extend(bag.fcurves)
        return out


def teacher_clips(r):
    s = lambda t: int(round(t * FPS))  # seconds -> frame
    durations = {}

    # idle: 3.0s loop (breathing + head sway + one blink => blink every 3s)
    def idle_pose(t):
        def fn(rg):
            ph = 2 * math.pi * t / 3.0
            rg.breathe(0.03 * (0.5 - 0.5 * math.cos(ph)))
            rg.rot("head_tilt", 0.06 * math.sin(ph))
            rg.rot("head_nod", 0.03 * math.sin(2 * ph))
            if abs(t - 1.5) < 0.09:
                rg.blink(1.0 - abs(t - 1.5) / 0.09 * 0.0)
            elif abs(t - 1.5) < 0.17:
                rg.blink(0.5)
        return fn
    keys = [(s(t), idle_pose(t)) for t in (0, 0.5, 1.0, 1.33, 1.42, 1.5, 1.58, 1.67, 2.0, 2.5, 3.0)]
    durations["idle"] = r.clip("idle", keys)

    # generic talk: 1.0s open/close loop + small nod (used for reply_*.wav)
    def talk_pose(jaw, nod):
        return lambda rg: (rg.mouth(jaw=jaw, height=1.0 + jaw), rg.rot("head_nod", nod))
    durations["talk"] = r.clip("talk", [
        (s(0.0), talk_pose(0.0, 0.0)), (s(0.16), talk_pose(0.32, 0.05)),
        (s(0.32), talk_pose(0.05, 0.0)), (s(0.5), talk_pose(0.26, 0.04)),
        (s(0.66), talk_pose(0.04, 0.0)), (s(0.84), talk_pose(0.3, 0.05)), (s(1.0), talk_pose(0.0, 0.0))])

    # per-word visemes (hard-coded mapping sun/morning/milk/brush).
    # Speech is authored to start at 0.20s; la3d.js shifts by each wav's measured onset.
    def vis(jaw, w, h, tongue=0.0, nod=0.0):
        return lambda rg: (rg.mouth(jaw=jaw, width=w, height=h, tongue=tongue), rg.rot("head_nod", nod))
    rest = vis(0.0, 1.0, 1.0)
    durations["talk_sun"] = r.clip("talk_sun", [   # rounded open "ah"
        (s(0.0), rest), (s(0.18), rest), (s(0.30), vis(0.30, 0.78, 1.5, nod=0.04)),
        (s(0.55), vis(0.34, 0.72, 1.6, nod=0.05)), (s(0.72), vis(0.12, 0.9, 1.2)), (s(0.86), rest), (s(1.0), rest)])
    durations["talk_morning"] = r.clip("talk_morning", [   # closed m -> open or
        (s(0.0), rest), (s(0.16), rest), (s(0.22), vis(0.0, 1.05, 0.15)), (s(0.34), vis(0.0, 1.05, 0.15)),
        (s(0.48), vis(0.32, 0.82, 1.5, nod=0.05)), (s(0.66), vis(0.22, 0.9, 1.3)),
        (s(0.8), vis(0.08, 1.0, 1.0)), (s(0.9), rest), (s(1.0), rest)])
    durations["talk_milk"] = r.clip("talk_milk", [   # m -> i (wide) -> lk (tongue up, close)
        (s(0.0), rest), (s(0.16), rest), (s(0.22), vis(0.0, 1.0, 0.15)), (s(0.36), vis(0.14, 1.25, 0.9, nod=0.04)),
        (s(0.52), vis(0.1, 1.15, 0.8, tongue=0.06)), (s(0.66), vis(0.02, 1.0, 0.4, tongue=0.06)),
        (s(0.8), rest), (s(1.0), rest)])
    durations["talk_brush"] = r.clip("talk_brush", [   # br (round) -> u -> sh (teeth, tongue fwd)
        (s(0.0), rest), (s(0.16), rest), (s(0.26), vis(0.08, 0.68, 0.8)), (s(0.42), vis(0.26, 0.7, 1.3, nod=0.05)),
        (s(0.62), vis(0.08, 0.86, 0.7, tongue=0.03)), (s(0.76), vis(0.06, 0.86, 0.7, tongue=0.03)),
        (s(0.88), rest), (s(1.0), rest)])

    # happy 1.2s: jump + both arms up + smiling eyes + open mouth
    def happy_pose(h, arms, eyes, jaw):
        def fn(rg):
            rg.jump(h)
            rg.rot("armL_up", arms)
            rg.rot("armR_up", arms)
            rg.blink(eyes)
            rg.mouth(jaw=jaw, height=1.0 + jaw)
        return fn
    durations["happy"] = r.clip("happy", [
        (s(0.0), happy_pose(0, 0, 0, 0)), (s(0.2), happy_pose(-0.06, 0.6, 0.4, 0.15)),
        (s(0.5), happy_pose(0.38, 1.9, 0.62, 0.3)), (s(0.8), happy_pose(0.0, 1.6, 0.62, 0.25)),
        (s(1.0), happy_pose(0.05, 0.8, 0.3, 0.1)), (s(1.2), happy_pose(0, 0, 0, 0))])

    # encourage 1.0s: two nods + right arm wave
    def enc_pose(nod, wave):
        def fn(rg):
            rg.rot("head_nod", nod)
            rg.rot("armR_up", 1.7)
            rg.rot("armR_fwd", wave)
            rg.mouth(jaw=0.1, width=1.1)
        return fn
    durations["encourage"] = r.clip("encourage", [
        (s(0.0), lambda rg: None), (s(0.2), enc_pose(0.22, 0.3)), (s(0.4), enc_pose(-0.05, -0.3)),
        (s(0.6), enc_pose(0.22, 0.3)), (s(0.8), enc_pose(0.0, -0.2)), (s(1.0), lambda rg: None)])

    # correct 1.0s: right arm forward "thumbs up" + wink + head tilt
    def cor_pose(arm, wink, tilt):
        def fn(rg):
            rg.rot("armR_up", arm * 1.1)
            rg.rot("armR_fwd", arm * 0.9)
            rg.blink(wink, eyes=("eye_L",))
            rg.rot("head_tilt", tilt)
            rg.mouth(jaw=0.08 * arm, width=1.15)
        return fn
    durations["correct"] = r.clip("correct", [
        (s(0.0), cor_pose(0, 0, 0)), (s(0.25), cor_pose(1.0, 0.0, 0.1)), (s(0.45), cor_pose(1.0, 0.95, 0.14)),
        (s(0.65), cor_pose(1.0, 0.0, 0.1)), (s(1.0), cor_pose(0, 0, 0))])
    return durations


def build_teacher(cid):
    spec = TEACHERS[cid]
    seg = 28
    for _ in range(8):
        arm, mesh, tris, ncol = assemble_teacher(cid, spec, seg)
        if tris > 15000:
            seg -= 2
        elif tris < 8000:
            seg += 2
        else:
            break
    rig = Rig(arm)
    rig.calibrate()
    durations = teacher_clips(rig)
    path = os.path.join(CHAR_DIR, f"{cid}.glb")
    bpy.ops.object.select_all(action="DESELECT")
    export_glb(path)
    REPORT[cid] = dict(
        file=os.path.relpath(path, APP_DIR).replace("\\", "/"),
        bytes=os.path.getsize(path),
        triangles=tris,
        segments=seg,
        texture="1024x1024 palette JPEG",
        palette_colors=ncol,
        bones=[b.name for b in arm.data.bones],
        clips={k: round(v, 3) for k, v in durations.items()},
    )
    print(f"[teacher] {cid}: tris={tris} bytes={REPORT[cid]['bytes']}")


# ----------------------------------------------------------------- scenes
def obj_clip(objs_keys, name, include=()):
    """objs_keys: {obj: [(frame, dict(loc=, rot=, scale=))]} -> NLA track `name` on each obj.

    Objects in `include` that this clip does not animate get static rest keys, so three.js never
    falls back to an exported mid-animation node pose when switching clips.
    """
    objs_keys = dict(objs_keys)
    last = max(k[-1][0] for k in objs_keys.values())
    for o in include:
        objs_keys.setdefault(o, [(0, {}), (last, {})])
    end = 0
    for obj, keys in objs_keys.items():
        ad = obj.animation_data or obj.animation_data_create()
        ad.action = None
        rest = (obj.location.copy(), obj.rotation_euler.copy(), obj.scale.copy())
        for frame, pose in keys:
            obj.location = rest[0] + Vector(pose.get("dloc", (0, 0, 0)))
            obj.rotation_euler = [rest[1][i] + pose.get("drot", (0, 0, 0))[i] for i in range(3)]
            obj.scale = [rest[2][i] * pose.get("scale", (1, 1, 1))[i] for i in range(3)]
            obj.keyframe_insert("location", frame=frame)
            obj.keyframe_insert("rotation_euler", frame=frame)
            obj.keyframe_insert("scale", frame=frame)
            end = max(end, frame)
        act = ad.action
        act.name = f"{name}_{obj.name}"
        act.use_fake_user = True
        track = ad.nla_tracks.new()
        track.name = name
        track.strips.new(name, int(keys[0][0]), act)
        ad.action = None
        obj.location, obj.rotation_euler, obj.scale = rest
    return end / FPS


def join_into(name, objs, origin=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.active_object
    o.name = name
    if origin is not None:
        bpy.context.scene.cursor.location = Vector(origin)
        bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    return o


def with_mat(obj, mat):
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    return obj


def build_castle_scene():
    reset_scene()
    m = {
        "grass": solid_material("grass", "#66BB6A", rough=0.9),
        "grass2": solid_material("grass_light", "#81C784", rough=0.9),
        "stone": solid_material("castle_stone", "#BCAAA4"),
        "roof": solid_material("castle_roof", "#C62828"),
        "wall": solid_material("tap_wall", "#A1887F"),
        "tower": solid_material("tap_tower", "#D7CCC8"),
        "tower_roof": solid_material("tap_tower_roof", "#FF7043"),
        "flag": solid_material("tap_flag", "#E53935"),
        "pole": solid_material("tap_flag_pole", "#EEEEEE"),
        "door": solid_material("tap_door", "#6D4C41"),
        "glow": solid_material("door_glow", "#FFD54F", emission=6.0),
        "sun": solid_material("tap_sun", "#FFEE58", emission=2.5),
        "halo": solid_material("tap_sun_halo", "#FFF59D", emission=1.5),
        "cloud": solid_material("cloud", "#FFFFFF", rough=0.95),
        "dark": solid_material("window", "#37474F"),
    }
    with_mat(add_cyl(48, (0, 0, -0.1), (9, 9, 0.1)), m["grass"]).name = "grass_disc"
    with_mat(add_sphere(48, 16, (0, 2.5, -0.6), (6, 3, 1.2)), m["grass2"]).name = "grass_hill"

    # castle keep
    parts = [add_box((0, 0, 1.4), (1.3, 1.0, 1.4))]
    for sx in (1, -1):
        parts.append(add_cyl(24, (1.45 * sx, 0, 1.7), (0.5, 0.5, 1.7)))
        for k in range(4):
            parts.append(add_box((sx * 1.45 + 0.35 * math.cos(k * 1.57), 0.35 * math.sin(k * 1.57), 3.5), (0.12, 0.12, 0.14)))
    for k in range(-3, 4):
        parts.append(add_box((0.36 * k, -0.9, 2.95), (0.12, 0.12, 0.16)))
    keep = with_mat(join_into("castle_keep", parts), m["stone"])
    roofs = [add_cone(24, (0, 0, 3.4), (1.0, 0.85, 0.7))]
    for sx in (1, -1):
        roofs.append(add_cone(24, (1.45 * sx, 0, 4.05), (0.62, 0.62, 0.6)))
    with_mat(join_into("castle_roofs", roofs), m["roof"])
    wins = [add_box((sx * 1.45, -0.5, 2.2), (0.12, 0.04, 0.22)) for sx in (1, -1)]
    wins.append(add_box((0, -1.0, 2.25), (0.18, 0.04, 0.26)))
    with_mat(join_into("castle_windows", wins), m["dark"])
    # door hinged on its left edge (origin at hinge)
    door = with_mat(add_box((0, -1.03, 0.62), (0.42, 0.06, 0.62)), m["door"])
    door = join_into("castle_door", [door], origin=(-0.42, -1.03, 0.62))
    glow = with_mat(add_sphere(24, 12, (0, -0.98, 0.62), (0.42, 0.05, 0.6)), m["glow"])
    glow.name = "door_glow"
    glow.scale = (0.001, 0.001, 0.001)  # hidden at rest, revealed by door_open

    # unlockable blocks: wall (left), sunny tower (right), farm flag (front-right)
    wparts = [add_box((-3.2, -0.6, 0.55), (1.0, 0.25, 0.55))]
    for k in range(-2, 3):
        wparts.append(add_box((-3.2 + 0.42 * k, -0.6, 1.22), (0.13, 0.25, 0.13)))
    wall = with_mat(join_into("block_wall", wparts, origin=(-3.2, -0.6, 0.0)), m["wall"])
    tower = with_mat(add_cyl(24, (3.3, -0.3, 1.2), (0.45, 0.45, 1.2)), m["tower"])
    tower = join_into("block_tower", [tower], origin=(3.3, -0.3, 0.0))
    troof = with_mat(add_cone(24, (3.3, -0.3, 2.75), (0.6, 0.6, 0.55)), m["tower_roof"])
    troof = join_into("block_tower_roof", [troof], origin=(3.3, -0.3, 0.0))
    pole = with_mat(add_cyl(10, (2.2, -2.4, 0.9), (0.04, 0.04, 0.9)), m["pole"])
    pole = join_into("block_flag_pole", [pole], origin=(2.2, -2.4, 0.0))
    flag = with_mat(add_box((2.55, -2.4, 1.55), (0.33, 0.02, 0.2)), m["flag"])
    flag = join_into("block_flag", [flag], origin=(2.2, -2.4, 0.0))

    # sun + halo + clouds (sky backdrop)
    sun = with_mat(add_sphere(32, 16, (3.6, 3.0, 6.2), (0.75, 0.75, 0.75)), m["sun"])
    rays = []
    for k in range(10):
        a = 2 * math.pi * k / 10
        rays.append(add_cone(8, (3.6 + 1.05 * math.cos(a), 3.0, 6.2 + 1.05 * math.sin(a)), (0.1, 0.1, 0.22),
                             rot=(0, -a + math.pi / 2, 0)))
    sun = join_into("sun", [sun] + [with_mat(rr, m["sun"]) for rr in rays], origin=(3.6, 3.0, 6.2))
    halo = with_mat(add_sphere(32, 16, (3.6, 3.1, 6.2), (1.15, 0.2, 1.15)), m["halo"])
    halo = join_into("sun_halo", [halo], origin=(3.6, 3.1, 6.2))
    clouds = []
    for cx, cz in ((-3.5, 5.4), (0.6, 6.4)):
        blobs = [add_sphere(16, 8, (cx + dx, 3.5, cz + dz), (r, r * 0.7, r)) for dx, dz, r in
                 ((0, 0, 0.6), (0.6, 0.15, 0.75), (1.25, 0, 0.55))]
        c = with_mat(join_into(f"cloud_{len(clouds)}", blobs, origin=(cx, 3.5, cz)), m["cloud"])
        clouds.append(c)

    s = lambda t: int(round(t * FPS))
    dur = {}
    animated = [flag, clouds[0], clouds[1], halo, wall, tower, troof, pole, door, glow, sun]
    dur["idle"] = obj_clip({
        flag: [(s(0), {}), (s(0.75), dict(drot=(0, 0, 0.18))), (s(1.5), {}), (s(2.25), dict(drot=(0, 0, -0.18))), (s(3), {})],
        clouds[0]: [(s(0), {}), (s(1.5), dict(dloc=(0.35, 0, 0))), (s(3), {})],
        clouds[1]: [(s(0), {}), (s(1.5), dict(dloc=(-0.3, 0, 0))), (s(3), {})],
        sun: [(s(0), {}), (s(1.5), dict(drot=(0, 0.35, 0))), (s(3), {})],
        halo: [(s(0), {}), (s(1.5), dict(scale=(1.08, 1, 1.08))), (s(3), {})],
    }, "idle", animated)

    def drop(obj, extra=None):
        keys = [(s(0), dict(dloc=(0, 0, 6.0))), (s(0.42), dict(dloc=(0, 0, 0))),
                (s(0.5), dict(scale=(1.15, 1.15, 0.78))), (s(0.62), dict(dloc=(0, 0, 0.35))),
                (s(0.72), dict(scale=(0.97, 0.97, 1.05))), (s(0.8), {})]
        d = {obj: keys}
        if extra:
            d[extra] = keys
        return d
    dur["drop_wall"] = obj_clip(drop(wall), "drop_wall", animated)
    dur["drop_tower"] = obj_clip(drop(tower, troof), "drop_tower", animated)
    dur["drop_flag"] = obj_clip(drop(pole, flag), "drop_flag", animated)
    dur["door_open"] = obj_clip({
        door: [(s(0), {}), (s(0.25), dict(drot=(0, 0, -1.7))), (s(0.7), dict(drot=(0, 0, -1.7))), (s(1.0), {})],
        glow: [(s(0), {}), (s(0.2), dict(scale=(400, 400, 400))), (s(0.5), dict(scale=(1100, 1100, 1100))),
               (s(0.8), dict(scale=(400, 400, 400))), (s(1.0), {})],
    }, "door_open", animated)
    dur["sun_spin"] = obj_clip({
        sun: [(s(0), {}), (s(0.5), dict(drot=(0, math.pi, 0))), (s(1.0), dict(drot=(0, 2 * math.pi, 0)))],
        halo: [(s(0), {}), (s(0.5), dict(scale=(1.6, 1, 1.6))), (s(1.0), {})],
    }, "sun_spin", animated)
    path = os.path.join(SCENE_DIR, "castle_scene.glb")
    export_glb(path)
    tris = sum(tri_count(o) for o in bpy.data.objects if o.type == "MESH")
    REPORT["castle_scene"] = dict(file=os.path.relpath(path, APP_DIR).replace("\\", "/"),
                                  bytes=os.path.getsize(path), triangles=tris,
                                  clips={k: round(v, 3) for k, v in dur.items()})
    print(f"[scene] castle tris={tris}")


def build_poppy_scene():
    reset_scene()
    m = {
        "floor": solid_material("floor_wood", "#D7CCC8", rough=0.8),
        "plank": solid_material("floor_plank", "#BCAAA4", rough=0.8),
        "bed": solid_material("nest_bed", "#FFAB91"),
        "cushion": solid_material("nest_cushion", "#FFCCBC"),
        "bowl": solid_material("food_bowl", "#42A5F5", rough=0.3),
        "food": solid_material("food_kibble", "#A1887F"),
        "teddy": solid_material("toy_teddy", "#A1887F"),
        "teddy2": solid_material("toy_teddy_light", "#D7CCC8"),
        "ball": solid_material("toy_ball_white", "#FAFAFA"),
        "ball2": solid_material("toy_ball_black", "#212121"),
        "fur": solid_material("tap_poppy_fur", "#FFE0B2"),
        "ear": solid_material("tap_poppy_ear", "#8D6E63"),
        "patch": solid_material("tap_poppy_patch", "#BF7B52"),
        "eye": solid_material("tap_poppy_eye", "#2D2318", rough=0.2),
        "nose": solid_material("tap_poppy_nose", "#3E2723", rough=0.2),
        "tongue": solid_material("tap_poppy_tongue", "#F06292"),
        "dark": solid_material("tap_poppy_mouth", "#5D2E2E"),
    }
    with_mat(add_box((0, 0.5, -0.05), (4.5, 3.5, 0.05)), m["floor"]).name = "floor"
    planks = [add_box((0, -2.8 + 0.7 * k, 0.005), (4.5, 0.02, 0.01)) for k in range(10)]
    with_mat(join_into("floor_planks", planks), m["plank"])
    with_mat(add_torus(1.35, 0.32, (0, 0.3, 0.3)), m["bed"]).name = "nest_bed"
    with_mat(add_cyl(32, (0, 0.3, 0.12), (1.3, 1.3, 0.12)), m["cushion"]).name = "nest_cushion"
    bowl = [add_torus(0.38, 0.1, (-2.3, -1.3, 0.18)), add_cyl(24, (-2.3, -1.3, 0.1), (0.4, 0.4, 0.1))]
    with_mat(join_into("food_bowl", bowl), m["bowl"])
    with_mat(add_sphere(16, 8, (-2.3, -1.3, 0.24), (0.3, 0.3, 0.08)), m["food"]).name = "food"
    ted = [add_sphere(16, 8, (2.3, -1.1, 0.35), (0.32, 0.28, 0.35)), add_sphere(16, 8, (2.3, -1.1, 0.85), (0.26, 0.24, 0.24))]
    for sx in (1, -1):
        ted.append(add_sphere(12, 6, (2.3 + 0.2 * sx, -1.1, 1.08), (0.09, 0.06, 0.09)))
        ted.append(add_sphere(12, 6, (2.3 + 0.33 * sx, -1.15, 0.45), (0.1, 0.1, 0.16)))
    with_mat(join_into("toy_teddy", ted), m["teddy"])
    with_mat(add_sphere(12, 6, (2.3, -1.32, 0.8), (0.12, 0.06, 0.08)), m["teddy2"]).name = "toy_teddy_snout"
    with_mat(add_sphere(24, 12, (3.0, -2.0, 0.3), (0.3, 0.3, 0.3)), m["ball"]).name = "toy_ball"
    patches = [add_sphere(10, 6, (3.0 + 0.27 * math.cos(a), -2.0 + 0.27 * math.sin(a), 0.38), (0.08, 0.08, 0.05))
               for a in (0.3, 2.4, 4.4)]
    with_mat(join_into("toy_ball_patches", patches), m["ball2"])

    # ----- Poppy (rigged: root, body, head, jaw, eye_L, eye_R, ear_L, ear_R, tail)
    parts = []
    def P(obj, mat, bone):
        parts.append((with_mat(obj, mat), bone))
    P(add_sphere(28, 14, (0, 0.5, 0.75), (0.55, 0.75, 0.5)), m["fur"], "body")
    for sx in (1, -1):
        for dy in (-0.25, 0.95):
            P(add_sphere(14, 8, (0.3 * sx, dy, 0.25), (0.14, 0.16, 0.26)), m["fur"], "root")
    P(add_sphere(28, 14, (0, -0.35, 1.45), (0.55, 0.5, 0.48)), m["fur"], "head")
    P(add_sphere(16, 8, (0.22, -0.68, 1.58), (0.18, 0.08, 0.16)), m["patch"], "head")
    P(add_sphere(20, 10, (0, -0.76, 1.32), (0.26, 0.2, 0.15)), m["fur"], "head")
    P(add_sphere(16, 8, (0, -0.72, 1.2), (0.2, 0.14, 0.07)), m["fur"], "jaw")
    P(add_sphere(12, 6, (0, -0.76, 1.24), (0.1, 0.05, 0.04)), m["dark"], "jaw")
    P(add_sphere(12, 6, (0, -0.84, 1.18), (0.07, 0.06, 0.025)), m["tongue"], "jaw")
    P(add_sphere(14, 8, (0, -0.97, 1.4), (0.09, 0.06, 0.07)), m["nose"], "head")
    for sx, bone in ((1, "eye_L"), (-1, "eye_R")):
        P(add_sphere(14, 8, (0.2 * sx, -0.78, 1.56), (0.07, 0.04, 0.09)), m["eye"], bone)
    for sx, bone in ((1, "ear_L"), (-1, "ear_R")):
        P(add_sphere(16, 8, (0.5 * sx, -0.3, 1.5), (0.13, 0.1, 0.32), rot=(0, 0.35 * sx, 0)), m["ear"], bone)
    P(add_sphere(14, 8, (0, 1.3, 1.05), (0.09, 0.09, 0.3), rot=(-0.6, 0, 0)), m["patch"], "tail")
    for o, bone in parts:
        vg = o.vertex_groups.new(name=bone)
        vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    bpy.ops.object.select_all(action="DESELECT")
    for o, _ in parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = parts[0][0]
    bpy.ops.object.join()
    dog = bpy.context.active_object
    dog.name = "poppy_mesh"
    dog_tris = tri_count(dog)
    bpy.ops.object.armature_add(location=(0, 0, 0))
    arm = bpy.context.active_object
    arm.name = "poppy_rig"
    bpy.ops.object.mode_set(mode="EDIT")
    eb = arm.data.edit_bones
    for b in list(eb):
        eb.remove(b)
    layout = {
        "root": ((0, 0.35, 0), (0, 0.35, 0.3), None),
        "body": ((0, 0.35, 0.3), (0, 0.35, 1.0), "root"),
        "head": ((0, -0.2, 1.0), (0, -0.2, 1.9), "body"),
        "jaw": ((0, -0.5, 1.26), (0, -0.85, 1.2), "head"),
        "eye_L": ((0.2, -0.76, 1.56), (0.2, -0.9, 1.56), "head"),
        "eye_R": ((-0.2, -0.76, 1.56), (-0.2, -0.9, 1.56), "head"),
        "ear_L": ((0.45, -0.3, 1.75), (0.55, -0.3, 1.25), "head"),
        "ear_R": ((-0.45, -0.3, 1.75), (-0.55, -0.3, 1.25), "head"),
        "tail": ((0, 1.15, 0.85), (0, 1.45, 1.3), "body"),
    }
    for name, (h, t, parent) in layout.items():
        b = eb.new(name)
        b.head, b.tail, b.roll = Vector(h), Vector(t), 0.0
        if parent:
            b.parent = eb[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    mod = dog.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    dog.parent = arm
    arm.location = (0, 0.3, 0.2)  # sitting in the nest

    r = Rig(arm)
    r.detect_rot("head_up", "head", lambda d: d.y)       # look up (tail moves back)
    r.detect_rot("head_down", "head", lambda d: -d.y)
    r.detect_rot("tail_wag", "tail", lambda d: d.x)
    r.detect_rot("jaw_open", "jaw", lambda d: -d.z)
    r.detect_rot("body_turn", "root", lambda d: 0)  # placeholder, spin uses local up axis below
    r.eye_z = {b: r.local_axis(b, 2)[0] for b in ("eye_L", "eye_R")}
    r.root_up = r.local_axis("root", 2)
    up_ax, up_s = r.root_up

    def spin(rg, angle):
        e = [0.0, 0.0, 0.0]
        e[up_ax] = up_s * angle
        rg.pb["root"].rotation_euler = e

    s = lambda t: int(round(t * FPS))
    dur = {}
    def idle(t):
        def fn(rg):
            ph = 2 * math.pi * t / 3.0
            rg.scale_axis("body", rg.local_axis("body", 2)[0], 1.0 + 0.03 * (0.5 - 0.5 * math.cos(ph)))
            rg.rot("tail_wag", 0.25 * math.sin(2 * ph))
            if abs(t - 2.0) < 0.1:
                rg.blink(1.0)
        return fn
    dur["idle"] = r.clip("idle", [(s(t), idle(t)) for t in (0, 0.38, 0.75, 1.12, 1.5, 1.88, 1.92, 2.0, 2.08, 2.25, 2.62, 3.0)])
    def feed(h, wag, down, jaw):
        def fn(rg):
            rg.jump(h)
            rg.rot("tail_wag", wag)
            rg.rot("head_down", down)
            rg.rot("jaw_open", jaw)
        return fn
    dur["feed"] = r.clip("feed", [
        (s(0), feed(0, 0, 0, 0)), (s(0.2), feed(0.45, 0.6, 0, 0.2)), (s(0.4), feed(0.0, -0.6, 0, 0)),
        (s(0.55), feed(0, 0.6, 0.45, 0.35)), (s(0.75), feed(0, -0.6, 0.5, 0.0)), (s(0.95), feed(0, 0.6, 0.45, 0.35)),
        (s(1.2), feed(0, 0, 0, 0))])
    dur["spin"] = r.clip("spin", [
        (s(0), lambda rg: None), (s(0.3), lambda rg: (spin(rg, math.pi / 2), rg.jump(0.2))),
        (s(0.6), lambda rg: (spin(rg, math.pi), rg.jump(0.35), rg.rot("jaw_open", 0.4))),
        (s(0.9), lambda rg: (spin(rg, 1.5 * math.pi), rg.jump(0.2))), (s(1.2), lambda rg: spin(rg, 2 * math.pi))])
    dur["look"] = r.clip("look", [
        (s(0), lambda rg: None), (s(0.25), lambda rg: rg.rot("head_up", 0.35)),
        (s(0.45), lambda rg: (rg.rot("head_up", 0.35), rg.blink(1.0))),
        (s(0.6), lambda rg: rg.rot("head_up", 0.35)), (s(1.0), lambda rg: None)])

    path = os.path.join(SCENE_DIR, "poppy.glb")
    export_glb(path)
    tris = sum(tri_count(o) for o in bpy.data.objects if o.type == "MESH")
    REPORT["poppy"] = dict(file=os.path.relpath(path, APP_DIR).replace("\\", "/"),
                           bytes=os.path.getsize(path), triangles=tris, poppy_triangles=dog_tris,
                           bones=[b.name for b in arm.data.bones],
                           clips={k: round(v, 3) for k, v in dur.items()})
    print(f"[scene] poppy tris={tris}")


# --------------------------------------------------------------------- main
def main():
    if MODE in ("teachers", "all"):
        for cid in TEACHERS:
            build_teacher(cid)
    if MODE in ("scenes", "all"):
        build_castle_scene()
        build_poppy_scene()
    out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "reports", f"build_report_{MODE}.json")
    os.makedirs(os.path.dirname(out), exist_ok=True)
    with open(out, "w", encoding="utf-8") as fh:
        json.dump(REPORT, fh, indent=2)
    print("[done]", out)


main()
