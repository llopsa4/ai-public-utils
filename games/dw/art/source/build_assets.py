"""Build the house, woodland kit, and animated humanoids with Blender."""
from math import cos, pi, sin, tau
from pathlib import Path
import random
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_rig import Figure, bake_crowd_poses


ART = Path(__file__).resolve().parents[1]
rng = random.Random(72)

WOOD = [(0.15, 0.081, 0.043), (0.18, 0.107, 0.061), (0.22, 0.134, 0.079)]
DARK_WOOD = (0.078, 0.047, 0.027)
SHAKES = [(0.177, 0.155, 0.127), (0.205, 0.176, 0.138), (0.22, 0.189, 0.148)]
PINE = [(0.037, 0.073, 0.038), (0.067, 0.118, 0.063), (0.075, 0.132, 0.068)]
METAL = (0.19, 0.21, 0.20)

bpy.ops.wm.read_factory_settings(use_empty=True)
library = bpy.data.collections.new("Dead Woods asset library")
bpy.context.scene.collection.children.link(library)
current = None


def material(color):
    key = "Mat_" + "_".join(str(round(channel * 1000)) for channel in color)
    if key not in bpy.data.materials:
        mat = bpy.data.materials.new(key)
        mat.diffuse_color = (*color, 1)
        mat.use_nodes = True
        shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Base Color"].default_value = (*color, 1)
        shader.inputs["Roughness"].default_value = 0.86
    return bpy.data.materials[key]


def link(obj, parent=None):
    for collection in list(obj.users_collection):
        collection.objects.unlink(obj)
    current.objects.link(obj)
    obj.parent = parent
    return obj


def mesh(name, color, parent):
    obj = bpy.context.object
    obj.name = name
    obj.data.materials.append(material(color))
    return link(obj, parent)


def timber(obj, texture="wooden_planks", normal=True):
    base = bpy.data.materials.get(texture)
    if base is None:
        base = bpy.data.materials.new(texture)
        base.use_nodes = True
        nodes = base.node_tree.nodes
        links = base.node_tree.links
        shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = 0.93
        surface = nodes.new("ShaderNodeTexImage")
        surface.image = bpy.data.images.load(str(ART / "materials" / f"{texture}_diff_1k.jpg"), check_existing=True)
        surface.image.pack()
        links.new(surface.outputs["Color"], shader.inputs["Base Color"])
        if normal:
            normal_texture = nodes.new("ShaderNodeTexImage")
            normal_texture.image = bpy.data.images.load(str(ART / "materials" / f"{texture}_nor_gl_1k.jpg"), check_existing=True)
            normal_texture.image.colorspace_settings.name = "Non-Color"
            normal_texture.image.pack()
            mapper = nodes.new("ShaderNodeNormalMap")
            mapper.inputs["Strength"].default_value = 0.64
            links.new(normal_texture.outputs["Color"], mapper.inputs["Color"])
            links.new(mapper.outputs["Normal"], shader.inputs["Normal"])
    obj.data.materials[0] = base
    for polygon in obj.data.polygons:
        at = obj.location
        for loop_index in polygon.loop_indices:
            vertex = obj.data.vertices[obj.data.loops[loop_index].vertex_index]
            local = Vector(tuple(a * b for a, b in zip(vertex.co, obj.scale)))
            if texture == "pine_bark":
                continue
            u = local.x if abs(polygon.normal.x) < 0.5 else local.y
            v = local.y if abs(polygon.normal.z) > 0.5 else local.z
            obj.data.uv_layers.active.data[loop_index].uv = (u * .34 + at.x * .34, v * .58 + at.z * .58)
    return obj


def box(name, at, size, color, parent=None, pitch=0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=at)
    obj = mesh(name, color, parent)
    obj.scale = size
    obj.rotation_euler.x = pitch
    return obj


def ellipsoid(name, at, size, color, parent=None, detail=2):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=detail, radius=1, location=at)
    obj = mesh(name, color, parent)
    obj.scale = size
    for polygon in obj.data.polygons:
        polygon.use_smooth = detail > 1
    return obj


def taper(name, at, radii, height, color, parent=None, sides=8):
    bpy.ops.mesh.primitive_cone_add(
        vertices=sides, radius1=radii[0], radius2=radii[1], depth=height, location=at
    )
    return mesh(name, color, parent)


def joint(name, at, parent=None):
    obj = bpy.data.objects.new(name, None)
    obj.location = at
    return link(obj, parent)


def wall():
    box("Chinking", (0, 0, .895), (.999, .128, 1.49), (.094, .073, .049))
    for row in range(7):
        timber(box("Weathered siding", (0, 0, .20 + row * .214),
                   (.995, .166 + row % 3 * .009, .204), WOOD[row % 3]))
    box("Stone sill", (0, 0, .074), (.998, .246, .147), (.13, .116, .100))


def door():
    for x in (-0.43, 0.43):
        timber(box("Door jamb", (x, 0, .86), (.154, .295, 1.72), WOOD[2]))
        box("Recessed stop", (x * .79, .04, .84), (.044, .115, 1.65), DARK_WOOD)
    timber(box("Lintel", (0, 0, 1.66), (1, 0.27, 0.17), DARK_WOOD))
    timber(box("Weathered threshold", (0, 0, .036), (.89, .67, .071), WOOD[2]))
    box("Stone landing", (0, -.357, .041), (.90, .23, .081), (.21, .19, .155))


def shutter():
    box("Closed shutter back", (0, .114, 1.13), (.72, .092, .57), (.071, .074, .060))
    for i in range(5):
        x = (i - 2) * .132
        box("Shutter board", (x, .171, 1.13), (.123, .054, .51),
            (.136 + .01 * i, .136 + .009 * i, .104 + .007 * i))
    for height in (.93, 1.33):
        box("Shutter brace", (0, .203, height), (.68, .035, .042), DARK_WOOD)
    timber(box("Window sill", (0, .168, .832), (.80, .24, .085), WOOD[2]))


def cedar_shingles():
    """Build staggered shingle courses with small bevels and weathered ends."""
    vertices, faces, shades = [], [], []
    pitch = .274
    for side in (-1, 1):
        for row in range(23):
            low = .02 + row * .242
            high = low + .268
            left = -7.37
            first = True
            while left < 7.35:
                width = rng.uniform(.40, .79) * (.58 if first and row % 2 else 1)
                end = min(left + width, 7.37)
                narrow = end - left
                first = False
                if narrow < .08:
                    break
                base_tint = rng.choice(SHAKES)
                patina = rng.uniform(.78, 1.17) * (1.025 if side == 1 else .955)
                lip_jitter = rng.uniform(-.015, .015)
                height = rng.uniform(.01, .032)
                at = len(vertices)
                for x, depth, extra in [
                    (left, low, 0), (end, low, 0),
                    (end - .01, high + lip_jitter, -height),
                    (left + .01, high + lip_jitter, -height),
                    (left + .016, low + .014, .012),
                    (end - .016, low + .014, .012),
                    (end - .021, high + lip_jitter - .015, -.002),
                    (left + .021, high + lip_jitter - .015, -.002),
                ]:
                    vertices.append((x, side * depth, 3.38 - pitch * depth + extra))
                for corners, edge in [
                    ((4, 5, 6, 7), 1.0), ((0, 1, 5, 4), .91), ((1, 2, 6, 5), .86),
                    ((2, 3, 7, 6), .72), ((3, 0, 4, 7), .87),
                ]:
                    ordered = corners if side == 1 else reversed(corners)
                    faces.append(tuple(at + item for item in ordered))
                    shades.append(tuple(c * patina * edge for c in base_tint) + (1.0,))
                left = end + .012
    data = bpy.data.meshes.new("Cedar courses")
    data.from_pydata(vertices, [], faces)
    data.update()
    link(bpy.data.objects.new("Cedar courses", data))
    data.materials.append(vertex_material("Cedar patina"))
    colors = data.color_attributes.new(name="Patina", type="FLOAT_COLOR", domain="CORNER")
    for polygon, color in zip(data.polygons, shades):
        for i in polygon.loop_indices:
            colors.data[i].color = color


def roof():
    # Solid pitch beneath the individual cedar courses.
    for side in (-1, 1):
        y = side * 2.81
        box("Roof sheathing", (0, y, 3.31 - abs(y) * .274), (14.78, 5.89, .088),
            (.052, .045, .032), pitch=-side * .267)
        box("Eave fascia", (0, side * 5.69, 1.77), (14.86, .112, .16), (.148, .105, .069))
        for x in (-7.397, 7.397):
            timber(box("Rake trim", (x, y, 3.31 - abs(y) * .274),
                       (.13, 5.86, .155), DARK_WOOD, pitch=-side * .267))
    cedar_shingles()
    box("Ridge cap", (0, 0, 3.435), (14.9, .285, .099), (.158, .124, .085))
    chimney = Vector((5.5, -2.4, 0.0))
    box("Mortar core", (*chimney.xy, 3.13), (.54, .52, 1.02), (.118, .106, .09))
    stone = [(.27, .244, .202), (.32, .295, .251), (.238, .228, .205)]
    for row in range(7):
        z = 2.67 + row * .145
        for side in (-1, 1):
            for col in (-1, 0, 1):
                offset = col * .19 + (.031 if row % 2 else -.014)
                box("Chimney face stone", (chimney.x + offset, chimney.y + side*.248, z),
                    (.174, rng.uniform(.11, .143), .128), rng.choice(stone))
                box("Chimney return stone", (chimney.x + side*.249, chimney.y + offset, z),
                    (rng.uniform(.11, .143), .174, .128), rng.choice(stone))
    box("Chimney cap", (chimney.x, chimney.y, 3.67), (.74, .71, .107), (.23, .219, .181))
    box("Soot-dark flue", (chimney.x, chimney.y, 3.728), (.38, .335, .031), (.034, .032, .027))
    for side in (-1, 1):
        for col in range(19):
            x = col * .785 - 7.07
            box("Exposed rafter", (x, side * 5.46, 1.84), (.09, .47, .13), DARK_WOOD)
    for x in (-7.03, 7.03):
        for row in range(7):
            height = 1.76 + row * 0.21
            width = min(11.25, (3.38 - height) * 7.5)
            timber(box("Gable cladding", (x, 0, height), (0.11, width, 0.20), WOOD[row % 3]))


def floor():
    board = timber(box("Worn flooring", (0, 0, .009), (.999, .999, .025), WOOD[1]))
    for slot in board.data.uv_layers.active.data:
        slot.uv *= 0.73


def pine(young=False, distant=False):
    trunk_top = 3.61 if young else 3.84
    timber(taper("Pine trunk", (0, 0, trunk_top / 2), (.116 if young else .144, .021),
                 trunk_top, DARK_WOOD, sides=9), "pine_bark", False)
    branches = []
    tiers = 6 if distant else 8 if young else 7
    limbs = 4 if distant else 5
    needles = 2 if distant else 3
    for tier in range(tiers):
        fraction = tier / (tiers - 1)
        for number in range(limbs):
            angle = number * tau / limbs + tier * .66 + rng.uniform(-.27, .27)
            origin = Vector((0, 0, (0.74 + fraction * 2.667 if young else 1.31 + fraction * 2.49)
                             + rng.uniform(-.137, .142)))
            length = (1.03 - fraction * .763 if young else 1.62 - fraction * 1.164) * rng.uniform(.66, 1.20)
            direction = Vector((cos(angle), sin(angle), 0))
            sideways = Vector((-sin(angle), cos(angle), 0))
            tip = origin + direction * length + Vector((0, 0, .105 + tier * .022))
            for index in range(1, needles + 1):
                t = index / (needles + 1)
                center = origin.lerp(tip, t) - Vector((0, 0, sin(t * pi) * .17))
                for sign in (-1, 1):
                    leaf_tip = center + direction * length * .35 + sideways * length * .28 * sign * (1 - .6*t)
                    branches.append((center, leaf_tip, .12 * length * (1 - t*.66)))
            branches.append((origin, tip, (.22 if distant else .16) * length))
    for index in range(5):
        angle = index * tau / 5 + .31
        cap = Vector((0, 0, trunk_top + .16))
        branches.append((Vector((cos(angle)*.25, sin(angle)*.25, trunk_top - .23)), cap, .064))
    leafy_boughs("Layered needle fans", branches)


def leafy_boughs(name, branches):
    verts, faces, shades = [], [], []
    for start, tip, width in branches:
        direction = tip - start
        perpendicular = direction.cross(Vector((0, 0, 1))).normalized() * width
        ridge = start.lerp(tip, .48)
        at = len(verts)
        verts.extend([start, ridge + perpendicular, tip, ridge - perpendicular,
                      ridge + Vector((0, 0, width * .73))])
        faces.extend(tuple(at+i for i in face) for face in
                     ((0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)))
        shade = rng.uniform(.76, 1.38)
        shades.extend((shade, shade*.91, min(shade*1.23, 1.51), shade, shade*1.14))
    data = bpy.data.meshes.new(name)
    data.from_pydata(verts, [], faces)
    data.update()
    leaf = link(bpy.data.objects.new(name, data))
    leaf.data.materials.append(vertex_material("Needle colors"))
    colors = data.color_attributes.new(name="Patina", type="FLOAT_COLOR", domain="POINT")
    base = (.116, .166, .080) if name == "Understory leaves" else PINE[1]
    for datum, shade in zip(colors.data, shades):
        datum.color = tuple(value * shade for value in base) + (1.0,)


def vertex_material(name):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nodes = mat.node_tree.nodes
        shader = next(node for node in nodes if node.type == "BSDF_PRINCIPLED")
        shader.inputs["Roughness"].default_value = .95
        attr = nodes.new("ShaderNodeVertexColor")
        attr.layer_name = "Patina"
        mat.node_tree.links.new(attr.outputs["Color"], shader.inputs["Base Color"])
    return mat


def bush():
    leaves = []
    for _ in range(49):
        angle = rng.uniform(0, tau)
        radius = rng.uniform(.19, .62)
        direction = Vector((cos(angle), sin(angle), 0))
        end = direction * radius + Vector((0, 0, rng.uniform(.19, .62)))
        leaves.append((end - direction * .21 - Vector((0, 0, .12)), end, rng.uniform(.055, .106)))
    leafy_boughs("Understory leaves", leaves)


def forest_debris():
    for i in range(7):
        position = (rng.uniform(-.4, .4), rng.uniform(-.36, .36), rng.uniform(.027, .048))
        radius = rng.uniform(.035, .103)
        ellipsoid("Pebble", position, (radius, radius * .67, radius * .52),
                  rng.choice([(.12, .112, .090), (.16, .152, .131), (.078, .083, .066)]), detail=1)
    needles = []
    for i in range(15):
        at = Vector((rng.uniform(-.44, .44), rng.uniform(-.44, .44), rng.uniform(.025, .062)))
        angle = rng.uniform(0, tau)
        length = rng.uniform(.11, .33)
        needles.append((at, at + Vector((cos(angle) * length, sin(angle) * length, .036)), .022))
    leafy_boughs("Short understory shoots", needles)


def cover():
    for i in range(4):
        ellipsoid("Granite", ((i - 1.5) * 0.23, 0.01 * i, 0.22),
                  (0.27, 0.39, 0.29 + 0.06 * (i % 2)),
                  (0.23 + i * 0.03, 0.24 + i * 0.025, 0.21 + i * 0.021), detail=1)


def crate():
    sage = (.253, .273, .151)
    box("Supply case", (0, 0, 0.24), (0.74, 0.60, 0.45), sage)
    for x in (-.295, .295):
        box("Reinforced corner", (x, 0, .23), (.075, .624, .46), (.095, .094, .064))
    for y in (-.307, .307):
        box("Carrying handle", (0, y, .29), (.23, .058, .047), DARK_WOOD)
        box("Case band", (0, y, .128), (.712, .022, .091), (.158, .175, .104))
    lid = joint("Lid", (0, 0.295, 0.47))
    box("Hinged top", (0, -0.295, 0), (0.77, 0.61, 0.07), sage, lid)
    box("Crate label", (0, -0.295, 0.037), (0.21, 0.15, 0.007), (0.55, 0.49, 0.30), lid)
    box("Diagonal supply mark", (0.02, -.293, .043), (.106, .028, .004), (.27, .145, .078), lid)
    box("Latch", (0, -0.608, -0.019), (0.10, 0.021, 0.09), METAL, lid)


def furniture(kind):
    cloth = (0.145, 0.056, 0.037)
    if kind == "bed":
        timber(box("Bed frame", (0, 0, .24), (.77, 1.69, .23), DARK_WOOD))
        timber(box("Headboard", (0, .83, .37), (.80, .105, .64), WOOD[1]))
        ellipsoid("Mattress", (0, 0, .365), (.395, .82, .114), (.36, .31, .224))
        ellipsoid("Blanket", (0, -.163, .443), (.411, .704, .057), cloth)
        box("Folded blanket edge", (0, .389, .458), (.735, .129, .049), (.196, .072, .048))
        ellipsoid("Pillow", (0, 0.53, 0.44), (0.28, 0.20, 0.08), (0.32, 0.29, 0.23))
    elif kind == "rug":
        box("Woven rug", (0, 0, 0.039), (0.85, 1.53, 0.013), cloth)
        for x in (-0.35, 0.35):
            box("Rug border", (x, 0, 0.047), (0.04, 1.43, 0.008), WOOD[2])
        for y in (-.58, -.52, .52, .58):
            box("Cross weave", (0, y, .048), (.69, .022, .007), (.245, .161, .089))
    elif kind == "table":
        timber(box("Table top", (0, 0, .67), (1.12, .65, .115), WOOD[1]))
        for y in (-.241, .241):
            box("Table apron", (0, y, .557), (.94, .055, .16), WOOD[1])
        for x in (-0.46, 0.46):
            for y in (-0.24, 0.24):
                box("Table leg", (x, y, 0.34), (0.10, 0.10, 0.66), DARK_WOOD)
        taper("Enamel cup", (.24, -.09, .78), (.049, .065), .098, (.071, .106, .075))
        box("Folded paper", (-.17, .044, .735), (.19, .23, .008), (.41, .351, .237))
    elif kind == "woodpile":
        for i in range(6):
            log = taper("Split wood", ((i % 3 - 1) * 0.20, 0, 0.10 + (i // 3) * 0.15),
                        (0.093, 0.11), 0.71, WOOD[i % 3], sides=5)
            log.rotation_euler.x = pi / 2
    else:
        for x in (-0.38, 0.38):
            box("Cabinet side", (x, 0, 0.51), (0.08, 0.31, 1.02), DARK_WOOD)
        for z in (0.14, 0.53, 0.96):
            box("Shelf", (0, 0, z), (0.73, 0.31, 0.063), WOOD[1])
        if kind == "cupboard":
            box("Panel doors", (0, -0.14, 0.55), (0.72, 0.071, 0.77), WOOD[2])
        else:
            for x, z in [(-0.24, 0.25), (0.12, 0.25), (0.25, 0.65)]:
                taper("Preserving jar", (x, 0, z), (0.065, 0.058), 0.18, METAL)


def person(role):
    Figure(role).build(link)


def crowd_poses():
    collection = bpy.data.collections["zombie"]
    rig = next(obj for obj in collection.objects if obj.type == "ARMATURE")
    character = next(obj for obj in collection.objects if obj.type == "MESH")
    bake_crowd_poses(rig, character, link)


def export(name, build):
    global current
    current = bpy.data.collections.new(name)
    library.children.link(current)
    build()
    bpy.ops.object.select_all(action="DESELECT")
    for obj in current.objects:
        obj.select_set(True)
    if name not in {"cass", "eli", "zombie", "crate", "zombie_crowd"}:
        bpy.context.view_layer.objects.active = next(iter(current.objects))
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
        bpy.ops.object.join()
    bpy.ops.export_scene.gltf(
        filepath=str(ART / "models" / (name + ".glb")),
        export_format="GLB",
        use_selection=True,
        export_animation_mode="NLA_TRACKS",
    )


environment_only = "--" in sys.argv and "--environment" in sys.argv[sys.argv.index("--") + 1:]
for name, build in [
    ("wall", wall), ("door", door), ("shutter", shutter), ("roof", roof), ("floor", floor), ("pine", pine),
    ("pine_young", lambda: pine(young=True)), ("pine_distant", lambda: pine(young=True, distant=True)),
    ("bush", bush), ("cover", cover), ("crate", crate),
    ("debris", forest_debris),
]:
    export(name, build)

if not environment_only:
    for role in ("Cass", "Eli", "Zombie"):
        export(role.lower(), lambda: person(role))
    export("zombie_crowd", crowd_poses)

for prop in ("bed", "shelves", "rug", "cupboard", "table", "woodpile"):
    export("furn_" + prop, lambda: furniture(prop))

for index, collection in enumerate(library.children):
    for obj in collection.objects:
        if obj.parent is None:
            obj.location.x += (index % 4) * 18
            obj.location.y += (index // 4) * 16
source_name = "house_environment.blend" if environment_only else "house_library.blend"
bpy.ops.wm.save_as_mainfile(filepath=str(ART / "source" / source_name))
