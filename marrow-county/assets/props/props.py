"""Fetches public-domain (CC0) models from Poly Haven and cuts them down to phone size: one mesh, one small texture
with soft shadow baked in, 1 stud = 0.3 m, facing -Z in the game.

  props.py NAME [NAME ...] | --all      writes build/props/NAME.glb, .png (preview) and .json (size)
"""
import json, os, sys, urllib.request
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from catalogue import PROPS

OUT = os.environ.get("MARROW_BUILD", os.path.join(HERE, "..", "..", "build")) + "/props"
SRC = os.environ.get("MARROW_SRC", os.path.join(HERE, "..", "..", ".cache")) + "/ph"
STUD = 1 / 0.3


def get(url, path):
    if not os.path.exists(path):
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": "marrow-tools/1.0"}), timeout=120) as r:
            data = r.read()
        with open(path + ".part", "wb") as f:
            f.write(data)
        os.replace(path + ".part", path)
    return path


def fetch(pid):
    d = os.path.join(SRC, pid)
    with open(get("https://api.polyhaven.com/files/" + pid, d + "/files.json")) as f:
        g = json.load(f)["gltf"]["1k"]["gltf"]
    for rel, e in g["include"].items():
        p = os.path.normpath(os.path.join(d, rel))
        assert p.startswith(os.path.normpath(d) + os.sep), rel
        get(e["url"], p)
    return get(g["url"], os.path.join(d, pid + ".gltf"))


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = 24
    s.render.threads_mode = "FIXED"
    s.render.threads = 2


def one(name):
    spec = PROPS[name]
    clear()
    bpy.ops.import_scene.gltf(filepath=fetch(spec["id"]))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    keep = spec.get("only")
    if keep:
        for o in list(meshes):
            if not any(k in o.name for k in keep):
                bpy.data.objects.remove(o)
        meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    names = [o.name for o in meshes]
    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(meshes) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    for x in list(bpy.context.scene.objects):
        if x is not o:
            bpy.data.objects.remove(x)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    rot = spec.get("rot", (0, 0, 180))  # Poly Haven faces -Y; the game wants fronts at -Z
    m = Matrix.Scale(STUD * spec.get("scale", 1), 4)
    for ax, deg in zip("XYZ", rot):
        m = Matrix.Rotation(np.radians(deg), 4, ax) @ m
    o.data.transform(m)
    finish(o, name, spec, names)


def finish(o, name, spec, names):
    """Thins it, gives it one baked texture, stands it on the floor and writes it out"""
    tris0 = sum(len(p.vertices) - 2 for p in o.data.polygons)
    # weld what the exporter split, then thin
    if spec.get("weld", True):
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.remove_doubles(threshold=0.0008)
        bpy.ops.object.mode_set(mode="OBJECT")
    if tris0 > spec["tris"]:
        d = o.modifiers.new("d", "DECIMATE")
        d.ratio = spec["tris"] / tris0
        d.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier="d")
    for p in o.data.polygons:
        p.use_smooth = True
    if hasattr(o.data, "set_sharp_from_angle"):
        o.data.set_sharp_from_angle(angle=np.radians(spec.get("sharp", 42)))
    v = np.array([x.co for x in o.data.vertices])
    lo, hi = v.min(0), v.max(0)
    # stand it on the floor, centred
    o.data.transform(Matrix.Translation(Vector((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))))
    size = hi - lo
    # one texture: colour times soft shadow
    old = o.data.uv_layers.active.name if o.data.uv_layers.active else None
    o.data.uv_layers.new(name="game")
    o.data.uv_layers.active = o.data.uv_layers["game"]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=np.radians(60), island_margin=0.008)
    bpy.ops.object.mode_set(mode="OBJECT")
    px = spec.get("px", 512)
    layers = {}
    for kind in ("DIFFUSE", "AO"):
        im = bpy.data.images.new(kind, px, px)
        for mat in o.data.materials:
            nt = mat.node_tree
            n = nt.nodes.new("ShaderNodeTexImage")
            n.image = im
            nt.nodes.active = n
            for t in list(nt.nodes):  # the picture is read through the model's own layout, not the new one
                if t.type == "TEX_IMAGE" and t is not n and not t.inputs["Vector"].is_linked and old:
                    u = nt.nodes.new("ShaderNodeUVMap")
                    u.uv_map = old
                    nt.links.new(u.outputs["UV"], t.inputs["Vector"])
                if t.type == "BSDF_PRINCIPLED" and kind == "DIFFUSE":  # metal has no diffuse colour; we want its colour anyway
                    for l in list(t.inputs["Metallic"].links):
                        nt.links.remove(l)
                    t.inputs["Metallic"].default_value = 0
        o.data.uv_layers.active = o.data.uv_layers["game"]
        o.data.uv_layers["game"].active_render = True
        if "spp" in spec:
            bpy.context.scene.cycles.samples = spec["spp"][kind == "AO"]
        if kind == "DIFFUSE":
            bpy.ops.object.bake(type="DIFFUSE", pass_filter={"COLOR"}, margin=6)
        else:
            bpy.context.scene.world = bpy.context.scene.world or bpy.data.worlds.new("w")
            bpy.ops.object.bake(type="AO", margin=6)
        a = np.empty(px * px * 4, np.float32)
        im.pixels.foreach_get(a)
        layers[kind] = a.reshape(px, px, 4)[..., :3]
    k = spec.get("ao", 0.62)
    col = layers["DIFFUSE"] * (1 - k + k * layers["AO"] ** 0.9)
    tint = np.array(spec.get("tint", (1, 1, 1)), np.float32)
    grey = col.mean(2, keepdims=True)
    col = (grey + (col - grey) * spec.get("sat", 0.85)) * tint * spec.get("gain", 1)
    rgba = np.ones((px, px, 4), np.float32)
    rgba[..., :3] = np.clip(col, 0, 1)
    im = bpy.data.images.new(name + "_tex", px, px)
    im.pixels.foreach_set(rgba.ravel())
    im.file_format = "PNG"
    im.pack()
    if old:
        o.data.uv_layers.remove(o.data.uv_layers[old])
    o.data.materials.clear()
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = im
    b = nt.nodes["Principled BSDF"]
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = 0.8
    o.data.materials.append(mat)
    o.name = o.data.name = name
    preview(o, name, size)
    o.data.transform(Matrix.Rotation(np.pi, 4, "Z"))  # undone by Roblox's importer
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=f"{OUT}/{name}.glb", export_format="GLB", use_selection=True, export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
    tris = sum(len(p.vertices) - 2 for p in o.data.polygons)
    # Blender (x, y, z up) is the game's (x, z, -y)
    json.dump({"name": name, "id": spec.get("id", "made"), "tris": tris, "size": [round(float(size[0]), 3), round(float(size[2]), 3), round(float(size[1]), 3)], "parts": names}, open(f"{OUT}/{name}.json", "w"))
    print("BUILT", name, tris, "tris", [round(float(x), 2) for x in (size[0], size[2], size[1])], os.path.getsize(f"{OUT}/{name}.glb") // 1024, "KB", flush=True)


def preview(o, name, size):
    s = bpy.context.scene
    s.render.resolution_x = s.render.resolution_y = 300
    s.cycles.samples = 12
    w = s.world or bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.5, 0.52, 0.56, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun", "SUN"))
    sun.data.energy = 2.5
    sun.rotation_euler = (0.7, 0.2, 0.5)
    s.collection.objects.link(sun)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    s.collection.objects.link(cam)
    r = float(np.linalg.norm(size))
    mid = Vector((0, 0, float(size[2]) / 2))
    d = Vector((0.55, 0.95, 0.5)).normalized()  # from the front (-Z in the game is +Y here)
    cam.location = mid + d * r * 1.75
    cam.rotation_euler = (mid - cam.location).to_track_quat("-Z", "Y").to_euler()
    cam.data.lens = 60
    s.camera = cam
    s.render.filepath = f"{OUT}/{name}.png"
    bpy.ops.render.render(write_still=True)
    for x in (sun, cam):
        bpy.data.objects.remove(x)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    args = sys.argv[1:]
    for n in (list(PROPS) if "--all" in args else args):
        try:
            one(n)
        except Exception as e:
            print("FAILED", n, repr(e)[:300], flush=True)
