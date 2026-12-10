"""Model, skin, and animate the three house-encounter figures."""
from math import acos, atan2, cos, pi, sin, sqrt, tau
import random

import bpy
from mathutils import Quaternion, Vector


X = Vector((1, 0, 0))
Y = Vector((0, 1, 0))
Z = Vector((0, 0, 1))
HIPS = Vector((0, 0, 0.96))
THIGH = 0.431
SHIN = 0.421
ANKLE = HIPS.z - THIGH - SHIN
PRONE_DURATION = 0.63
PRONE_STRIDES = {"Cass": 0.52, "Eli": 0.50}
PROFILES = {
    "Cass": ((0.085, 0.132, 0.112), (0.145, 0.147, 0.080), (0.51, 0.315, 0.211), (0.145, 0.052, 0.028), 1.0, 1.0),
    "Eli": ((0.155, 0.241, 0.326), (0.065, 0.097, 0.142), (0.56, 0.367, 0.251), (0.169, 0.105, 0.059), 0.91, 1.035),
    "Zombie": ((0.174, 0.167, 0.131), (0.091, 0.095, 0.086), (0.302, 0.316, 0.216), (0.105, 0.103, 0.07), 1.02, 1.01),
}

# Duration and distance are paired so a planted foot moves backwards at walking speed.
GAITS = {
    "walk": (0.62, 1.31, 0.60, 0.105, 0.115, 0.07),
    "run": (0.46, 2.10, 0.42, 0.24, 0.14, 0.27),
    "crouch": (0.70, 1.32, 0.66, 0.095, 0.27, 0.37),
    "crawl": (0.94, 0.78, 0.68, 0.075, 0.63, 1.21),
    "shamble": (1.24, 1.04, 0.73, 0.105, 0.14, 0.34),
    "chase": (0.68, 1.53, 0.57, 0.15, 0.14, 0.39),
}

# Phase, shoulder reach, torso pitch, elbow bend, and torso twist.
ACTION_POSES = {
    "throw": [(0, -.10, 0, -.35, 0), (.19, .74, .11, -1.02, .38),
              (.34, -1.86, -.24, -.09, -.34), (.54, -1.16, -.25, -.22, -.26),
              (.76, -.43, -.08, -.38, -.10), (1, -.06, 0, -.19, 0)],
    "takedown": [(0, -.21, -.19, -.55, .08), (.21, -.83, -.35, -.31, .12),
                 (.49, -1.04, -.44, -.72, -.14), (.73, -.85, -.48, -1.02, -.25),
                 (.90, -.61, -.49, -.62, -.17), (1, -.29, -.36, -.44, 0)],
    "attack": [(0, -.45, 0, -.42, 0), (.21, .24, .12, -.77, .23),
               (.37, -1.38, -.20, -.24, -.22), (.58, -.83, -.18, -.35, -.12),
               (1, -.04, 0, -.19, 0)],
    "bite": [(0, -.46, -.28, -.41, .12), (.20, -.73, -.14, -.34, .18),
             (.31, -1.30, -.71, -.48, -.10), (.51, -.99, -.59, -.60, -.16),
             (.72, -.62, -.37, -.36, -.03), (1, -.39, -.29, -.31, .12)],
}


def bake_crowd_poses(rig, character, attach):
    """Sample the shamble as simplified rigid meshes for the instanced crowd."""
    animation = rig.animation_data
    strip = animation.nla_tracks["shamble"].strips[0]
    animation.action = strip.action
    animation.action_slot = strip.action_slot
    scene = bpy.context.scene
    for index in range(12):
        frame = strip.action_frame_start + index * (strip.action_frame_end - strip.action_frame_start) / 12
        scene.frame_set(int(frame), subframe=frame % 1)
        graph = bpy.context.evaluated_depsgraph_get()
        evaluated = character.evaluated_get(graph)
        data = bpy.data.meshes.new_from_object(evaluated, preserve_all_data_layers=True, depsgraph=graph)
        pose = attach(bpy.data.objects.new(f"Pose{index:02}", data))
        pose.matrix_world = evaluated.matrix_world.copy()
        reduce = pose.modifiers.new("Crowd simplification", "DECIMATE")
        reduce.ratio = .38
        bpy.context.view_layer.objects.active = pose
        bpy.ops.object.modifier_apply(modifier=reduce.name)
    animation.action = None
    scene.frame_set(0)


class Figure:
    def __init__(self, role):
        self.role = role
        self.random = random.Random(role)
        self.vertices = []
        self.faces = []
        self.colors = []
        self.weights = []
        self.rig = None

    def tube(self, rings, color, sides=12, wrinkle=0.0, axis="z", camo=False):
        """Stitch cross-sections into one garment surface with shared bend rings."""
        first = len(self.vertices)
        for row, (position, width, depth, weights) in enumerate(rings):
            for index in range(sides):
                angle = tau * index / sides
                fold = 1 + wrinkle * (sin(angle * 3 + row * 1.44) + 0.45 * cos(angle * 5 - row))
                a = cos(angle) * width * fold
                b = sin(angle) * depth * fold
                offset = (a, b, 0) if axis == "z" else (0, a, b)
                self.vertices.append(Vector(position) + Vector(offset))
                patina = self.random.uniform(1.11, 1.24) * (1 - 0.045 * cos(angle * 2 + row))
                dye = self._camo_color(self.vertices[-1], color) if camo else color
                self.colors.append(tuple(min(1.0, channel * patina) for channel in dye) + (1.0,))
                self.weights.append(weights)
        for row in range(len(rings) - 1):
            for index in range(sides):
                a = first + row * sides + index
                b = first + row * sides + (index + 1) % sides
                self.faces.append((a, b, b + sides, a + sides))
        self.faces.append(tuple(reversed(range(first, first + sides))))
        last = first + (len(rings) - 1) * sides
        self.faces.append(tuple(range(last, last + sides)))

    @staticmethod
    def _camo_color(point, olive):
        # Sample in the rest pose so the patches follow the cloth through every clip.
        x, y, z = point
        patch = sin(32*x + 13*z + sin(25*y)) + cos(28*y - 21*z + sin(19*x))
        if patch < -.85:
            return (.052, .063, .034)
        if patch > 1.15:
            return (.295, .205, .105)
        if patch > .40:
            return (.188, .083, .042)
        return olive

    def shape(self, center, size, color, bone, sides=12, rings=7):
        if self.role == "Cass":
            if max(size) < .04:
                sides, rings = 6, 4
            elif max(size) < .10:
                sides, rings = min(sides, 8), min(rings, 5)
        radius = size[2]
        self.tube([
            ((center[0], center[1], center[2] + radius * sin(t)), max(0.001, size[0] * cos(t)),
             max(0.001, size[1] * cos(t)), {bone: 1.0})
            for t in (pi * (index / (rings - 1) - 0.5) for index in range(rings))
        ], color, sides)

    def strip(self, top, bottom, width, depth, color, bone):
        self.tube([(bottom, width, depth, {bone: 1}), (top, width, depth, {bone: 1})], color, 8)

    def build(self, attach):
        coat, trousers, skin, hair, width, height = PROFILES[self.role]
        shadow = tuple(value * 0.52 for value in coat)
        leather = (.258, .152, .079) if self.role == "Cass" else (.064, .048, .034)
        straps = (.205, .137, .073) if self.role == "Cass" else (.089, .087, .052)
        self._bones(attach)
        self.tube([
            ((0, 0.017, 0.865), 0.163 * width, 0.097, {"Hips": 1}),
            ((0, 0.019, 0.976), 0.205 * width, 0.116, {"Hips": 1}),
            ((0, 0.016, 1.07), 0.168 * width, 0.111, {"Spine": 1}),
        ], trousers, 18, 0.034, camo=self.role == "Cass")
        self.tube([
            ((0, 0.014, 0.98), 0.188 * width, 0.104, {"Hips": 1}),
            ((0, 0.014, 1.04), 0.192 * width, 0.114, {"Hips": 0.58, "Spine": 0.42}),
            ((0, 0.015, 1.16), 0.169 * width, 0.101, {"Spine": 1}),
            ((0, 0.013, 1.28), 0.204 * width, 0.118, {"Spine": 0.48, "Chest": 0.52}),
            ((0, 0.012, 1.40), 0.222 * width, 0.117, {"Chest": 1}),
            ((0, 0.009, 1.48), 0.199 * width, 0.092, {"Chest": 1}),
            ((0, 0.001, 1.525), 0.09, 0.071, {"Chest": 1}),
        ], coat, 22, 0.038)
        self.strip((0, -0.087, 1.51), (0, -0.102, 1.27), .012, .008, shadow, "Chest")
        self.strip((0, -0.101, 1.27), (0, -0.102, 1.03), .011, .008, shadow, "Spine")
        self.shape((0, -0.1, 1.44), (.014, .012, .023), straps, "Chest", 8)
        self.shape((0, 0.001, 1.527), (.071, .068, .081), skin, "Neck")
        self.shape((0, -0.018, 1.639), (.096, .09, .125), skin, "Head", 18, 11)
        self.shape((0, -0.068, 1.584), (.075, .048, .052), skin, "Head", 14)
        self.shape((0, -0.104, 1.629), (.023, .033, .031), skin, "Head")
        if self.role == "Cass":
            # Sweep the hairline up from the temple, leaving the forehead visible.
            start = len(self.vertices)
            self.shape((0, .002, 1.694), (.106, .101, .075), hair, "Head", 14, 8)
            for point in self.vertices[start:]:
                if point.y < 0 and point.z < 1.71:
                    point.z += (-point.y) * (.30 + 2.6 * point.x)
        else:
            self.shape((0, 0.012, 1.698), (.10, .086, .071), hair, "Head", 18, 9)
        self.shape((0, 0.063, 1.638), (.089, .052, .082), hair, "Head")
        for side in (-1, 1):
            self.shape((side * .035, -.097, 1.66), (.022, .009, .008), hair, "Head", 8)
            self.shape((side * .092, -.005, 1.638), (.016, .021, .03), skin, "Head", 9)
        if self.role == "Cass":
            self.tube([
                ((.188, .196, 1.432), .014, .014, {"Head": .70, "Neck": .30}),
                ((.149, .212, 1.509), .036, .034, {"Head": .80, "Neck": .20}),
                ((.076, .182, 1.565), .043, .040, {"Head": .90, "Neck": .10}),
                ((.009, .131, 1.585), .034, .031, {"Head": 1}),
                ((0, .087, 1.626), .044, .047, {"Head": 1}),
            ], hair, 9, .07)
            self.strip((.009, .134, 1.595), (.013, .141, 1.578), .039, .036, shadow, "Head")
            for sign in (-1, 1):
                self.tube([
                    ((sign*.079, -.065, 1.594), .004, .004, {"Head": 1}),
                    ((sign*.081, -.058, 1.661), .015, .018, {"Head": 1}),
                    ((sign*.052, -.043, 1.723), .039, .036, {"Head": 1}),
                ], hair, 7)
        elif self.role == "Eli":
            cap = (.165, .165, .122)
            band = (.42, .306, .116)
            self.shape((0, -.083, 1.573), (.064, .032, .027), hair, "Head", 14)
            self.shape((0, -0.024, 1.738), (.101, .093, .044), cap, "Head")
            self.shape((0, -0.114, 1.721), (.086, .011, .013), band, "Head")
            self.shape((0, -0.117, 1.713), (.091, .061, .010), cap, "Head", 12)
        else:
            self.shape((-.061, -.099, 1.602), (.028, .009, .044), (.144, .121, .083), "Head")
            worn = (.294, .263, .192)
            self.strip((-.125, -.092, 1.47), (-.181, -.108, 1.33), .033, .018, worn, "Chest")
            self.strip((.122, -.104, 1.26), (.164, -.089, 1.18), .027, .015, shadow, "Spine")
        if self.role != "Zombie":
            if self.role == "Cass":
                self.shape((0, 0.139, 1.314), (.163, .103, .202), (.087, .099, .053), "Chest", 10, 6)
                self.shape((0, .224, 1.323), (.128, .039, .135), straps, "Chest", 8, 5)
                self._cass_webbing(straps)
            else:
                self._eli_vest()
        for side, label in ((-1, "Left"), (1, "Right")):
            self._limbs(side, label, coat, trousers, skin, leather, width)
        self._skin(attach, height)
        self._animate()

    def _gear_block(self, center, half_size, color, bone):
        """Flat faces keep small buckles and flap edges legible at gameplay scale."""
        first = len(self.vertices)
        x, y, z = half_size
        for height in (-z, z):
            for a, b in ((-x, -y), (x, -y), (x, y), (-x, y)):
                self.vertices.append(Vector(center) + Vector((a, b, height)))
                self.colors.append((*color, 1.0))
                self.weights.append({bone: 1})
        for face in ((3, 2, 1, 0), (4, 5, 6, 7), (0, 1, 5, 4),
                     (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
            a, b, c, d = (first + i for i in face)
            self.faces.extend(((a, b, c), (a, c, d)))

    def _cass_webbing(self, straps):
        brass = (.39, .30, .16)
        canvas = (.145, .085, .042)
        green = (.055, .075, .041)
        self.strip((0, .015, 1.049), (0, .015, .982), .207, .128, green, "Hips")
        self._gear_block((0, -.115, 1.015), (.044, .008, .025), brass, "Hips")
        self._gear_block((0, -.124, 1.015), (.032, .004, .015), green, "Hips")
        self._gear_block((0, -.103, 1.306), (.138, .015, .068), canvas, "Chest")
        self._gear_block((0, -.109, 1.405), (.126, .009, .012), straps, "Chest")
        for sign in (-1, 1):
            self.tube([
                ((sign*.062, -.113, 1.404), .004, .006, {"Chest": 1}),
                ((sign*.085, -.092, 1.482), .044, .017, {"Chest": 1}),
                ((sign*.058, -.049, 1.524), .029, .020, {"Chest": 1}),
            ], (.128, .185, .151), 6)
            self.strip((sign*.145, -.048, 1.498), (sign*.108, -.105, 1.274),
                       .024, .018, straps, "Chest")
            self._gear_block((sign*.123, -.107, 1.424), (.026, .009, .024), brass, "Chest")
            self._gear_block((sign*.123, -.118, 1.424), (.017, .004, .013), canvas, "Chest")
            self._gear_block((sign*.182, -.045, .961), (.043, .049, .060), canvas, "Hips")
            self._gear_block((sign*.182, -.094, .984), (.046, .009, .023), straps, "Hips")
        for x, z, width, height in ((0, 1.284, .064, .044), (-.096, 1.328, .029, .044),
                                    (.096, 1.328, .029, .044)):
            self._gear_block((x, -.122, z), (width, .021, height), canvas, "Chest")
            self._gear_block((x, -.144, z+.023), (width, .008, .021), straps, "Chest")
            self._gear_block((x, -.153, z+.013), (.008, .003, .008), brass, "Chest")
        self._gear_block((-.165, -.088, 1.382), (.018, .022, .038), green, "Chest")
        self._gear_block((-.165, -.111, 1.397), (.014, .004, .009), brass, "Chest")

    def _eli_vest(self):
        fabric = (.104, .131, .146)
        trim = (.077, .105, .122)
        self.shape((0, .125, 1.347), (.127, .073, .154), fabric, "Chest", 16)
        self.shape((0, .183, 1.334), (.098, .024, .106), trim, "Chest")
        for side in (-1, 1):
            x = side * .104
            self.strip((x, -.082, 1.48), (x, -.113, 1.274), .030, .018, fabric, "Chest")
            self.shape((x, -.127, 1.376), (.027, .028, .064), (.231, .274, .276), "Chest")
            self.shape((x, -.129, 1.429), (.015, .015, .014), trim, "Chest", 8)
            self.shape((x, -.127, 1.269), (.047, .028, .046), fabric, "Chest")
        self.shape((0, -.114, 1.326), (.038, .015, .013), trim, "Chest", 8)
        self.shape((0, -.13, 1.355), (.027, .020, .054), (.113, .102, .084), "Chest")
        self.strip((0, -.134, 1.424), (0, -.134, 1.388), .015, .013, trim, "Chest")

    def _bones(self, attach):
        armature = bpy.data.armatures.new(self.role + "Skeleton")
        self.rig = attach(bpy.data.objects.new(self.role + "Rig", armature))
        bpy.context.view_layer.objects.active = self.rig
        self.rig.select_set(True)
        self.rig.show_in_front = True
        bpy.ops.object.mode_set(mode="EDIT")

        def bone(name, start, end, parent=None):
            item = armature.edit_bones.new(name)
            item.head, item.tail = start, end
            if parent:
                item.parent = armature.edit_bones[parent]
            return item

        bone("Hips", HIPS, (0, 0, 1.10))
        bone("Spine", (0, 0, 1.10), (0, 0, 1.27), "Hips")
        bone("Chest", (0, 0, 1.27), (0, 0, 1.49), "Spine")
        bone("Neck", (0, 0, 1.49), (0, 0, 1.56), "Chest")
        bone("Head", (0, 0, 1.56), (0, 0, 1.765), "Neck")
        for sign, side in ((-1, "Left"), (1, "Right")):
            a, e, w = (sign * .181, 0, 1.428), (sign * .28, -.006, 1.17), (sign * .321, -.014, .923)
            bone(side + "Shoulder", (sign * .075, 0, 1.45), a, "Chest")
            bone(side + "UpperArm", a, e, side + "Shoulder")
            bone(side + "LowerArm", e, w, side + "UpperArm")
            bone(side + "Hand", w, (sign * .33, -.028, .822), side + "LowerArm")
            x = sign * .104
            bone(side + "UpperLeg", (x, 0, HIPS.z), (x, 0, HIPS.z - THIGH), "Hips")
            bone(side + "LowerLeg", (x, 0, HIPS.z - THIGH), (x, 0, ANKLE), side + "UpperLeg")
            bone(side + "Foot", (x, 0, ANKLE), (x, -.133, .074), side + "LowerLeg")
            bone(side + "Toes", (x, -.133, .074), (x, -.186, .061), side + "Foot")
        bpy.ops.object.mode_set(mode="OBJECT")

    def _limbs(self, sign, side, coat, trousers, skin, leather, width):
        upper, lower, hand = side + "UpperArm", side + "LowerArm", side + "Hand"
        chest = {"Chest": .31, upper: .69}
        bend = {upper: .51, lower: .49}
        sleeve = [
            ((sign * .324, -.014, .918), .035, .043, {lower: 1}),
            ((sign * .315, -.007, .979), .045, .046, {lower: 1}),
            ((sign * .29, -.006, 1.132), .054, .061, {lower: .83, upper: .17}),
            ((sign * .279, -.006, 1.175), .055, .061, bend),
            ((sign * .258, 0, 1.226), .065, .07, {upper: 1}),
            ((sign * .213, 0, 1.363), .075 * width, .082, {upper: 1}),
            ((sign * .169, 0, 1.457), .057, .065, chest),
        ]
        if self.role == "Cass":
            cuff = (sign*.301, -.007, 1.075)
            self.tube(sleeve[:2] + [(cuff, .051, .054, {lower: 1})], skin, 10)
            sleeve = [(cuff, .055, .058, {lower: 1})] + sleeve[2:]
            self.strip((sign*.298, -.007, 1.096), (sign*.305, -.007, 1.049),
                       .062, .068, (.118, .165, .131), lower)
            self.strip((sign*.292, -.006, 1.135), (sign*.295, -.006, 1.117),
                       .059, .064, (.059, .086, .075), lower)
        self.tube(sleeve, coat, 13, .065)
        self.shape((sign * .329, -.022, .873), (.037, .033, .064), skin, hand, 12)
        self.shape((sign * .309, -.044, .888), (.018, .020, .034), skin, hand, 9)
        thigh, shin, foot = side + "UpperLeg", side + "LowerLeg", side + "Foot"
        x = sign * .104
        self.tube([
            ((x, 0, .125), .059, .060, {shin: 1}),
            ((x, .011, .25), .064, .073, {shin: 1}),
            ((x, -.009, .46), .072, .077, {shin: .85, thigh: .15}),
            ((x, -.005, .529), .078, .079, {shin: .49, thigh: .51}),
            ((x, .003, .63), .092, .089, {thigh: 1}),
            ((x, .009, .81), .101 * width, .103, {thigh: 1}),
            ((x, .012, .968), .102 * width, .102, {thigh: .55, "Hips": .45}),
        ], trousers, 15, .058, camo=self.role == "Cass")
        shoe = [
            ((x, -.045, .012), .066, .137, {foot: 1}),
            ((x, -.048, .043), .070, .139, {foot: 1}),
            ((x, -.039, .083), .065, .126, {foot: 1}),
            ((x, -.005, .132), .059, .069, {foot: .57, shin: .43}),
            ((x, .003, .184), .056, .064, {shin: 1}),
        ]
        if self.role == "Cass":
            self._cass_leg(sign, thigh, shin, foot, leather)
        elif self.role == "Eli":
            shoe[-1] = ((x, .003, .144), .056, .064, {shin: 1})
            leather = (.132, .119, .089)
        self.tube(shoe, leather, 14, .027)
        self.shape((x, -.106, .089), (.036, .038, .009), (.119, .103, .076), foot, 10)

    def _cass_leg(self, sign, thigh, shin, foot, leather):
        x = sign * .104
        olive = (.117, .134, .066)
        web = (.061, .072, .038)
        sole = (.063, .044, .027)
        self._gear_block((sign*.197, .004, .736), (.024, .066, .078), olive, thigh)
        self._gear_block((sign*.219, .004, .786), (.010, .069, .025), web, thigh)
        if sign > 0:
            self.strip((.174, -.062, .93), (.164, -.078, .745), .019, .016, web, thigh)
        self.strip((x, 0, .627), (x, 0, .596), .097, .096, web, thigh)
        self.strip((x, -.005, .465), (x, -.005, .436), .079, .085, web, shin)
        self.tube([
            ((x, -.074, .452), .043, .017, {shin: 1}),
            ((x, -.072, .513), .071, .024, {shin: .65, thigh: .35}),
            ((x, -.073, .561), .070, .023, {shin: .30, thigh: .70}),
            ((x, -.075, .614), .047, .018, {thigh: 1}),
        ], olive, 8)
        self.strip((x, .010, .308), (x, .009, .258), .078, .086, olive, shin)
        self.strip((x, .008, .265), (x, .001, .153), .070, .079, leather, shin)
        self.strip((x, .008, .266), (x, .007, .244), .073, .081, sole, shin)
        for z in (.168, .192, .216, .240):
            self._gear_block((x, -.071, z), (.033, .006, .005), sole, shin)
        self.strip((x, -.045, .035), (x, -.045, .009), .072, .142, sole, foot)
        self._gear_block((x, .052, .025), (.049, .036, .022), sole, foot)
        self._gear_block((x, -.153, .064), (.033, .018, .008), (.33, .222, .134), foot)

    def _skin(self, attach, height):
        mesh = bpy.data.meshes.new(self.role + "Garments")
        mesh.from_pydata([tuple(point) for point in self.vertices], [], self.faces)
        mesh.update()
        figure = attach(bpy.data.objects.new("Skinned" + self.role, mesh))
        figure.parent = self.rig
        self.rig.scale = (1, 1, height)
        attributes = mesh.color_attributes.new(name="Patina", type="FLOAT_COLOR", domain="POINT")
        for item, color in zip(attributes.data, self.colors):
            item.color = color
        mat = bpy.data.materials.get("Garment and gear")
        if mat is None:
            mat = bpy.data.materials.new("Garment and gear")
            mat.use_nodes = True
            shader = next(node for node in mat.node_tree.nodes if node.type == "BSDF_PRINCIPLED")
            shader.inputs["Roughness"].default_value = .85
            color_node = mat.node_tree.nodes.new("ShaderNodeVertexColor")
            color_node.layer_name = "Patina"
            mat.node_tree.links.new(color_node.outputs["Color"], shader.inputs["Base Color"])
        mesh.materials.append(mat)
        for polygon in mesh.polygons:
            polygon.use_smooth = len(polygon.vertices) == 4
        weights = {bone.name: figure.vertex_groups.new(name=bone.name) for bone in self.rig.data.bones}
        for index, values in enumerate(self.weights):
            for bone, weight in values.items():
                weights[bone].add([index], weight, "REPLACE")
        skin = figure.modifiers.new("Humanoid deformations", "ARMATURE")
        skin.object = self.rig

    def _rotate(self, name, angle, axis=X):
        bone = self.rig.pose.bones[name]
        local_axis = bone.bone.matrix_local.to_quaternion().inverted() @ axis
        bone.rotation_quaternion = Quaternion(local_axis, angle)

    def _twist(self, name, angle, axis):
        bone = self.rig.pose.bones[name]
        local_axis = bone.bone.matrix_local.to_quaternion().inverted() @ axis
        bone.rotation_quaternion = Quaternion(local_axis, angle) @ bone.rotation_quaternion

    def _hips(self, down, lean, sway=0):
        hip = self.rig.pose.bones["Hips"]
        hip.location = hip.bone.matrix_local.to_quaternion().inverted() @ Vector((sway, 0, -down))
        self._rotate("Spine", -lean)
        self._rotate("Chest", lean * .23)
        self._rotate("Neck", lean * .32)

    def _feet(self, side, y, height, down, twist=0.0):
        """Solve a two-bone stride with forward knee flex and flat planted feet."""
        vertical = HIPS.z - down - ANKLE - height
        length = min((y*y + vertical*vertical) ** .5, THIGH + SHIN - .0001)
        upper = atan2(y, vertical) - acos(max(-1, min(1, (THIGH*THIGH + length*length - SHIN*SHIN) / (2*THIGH*length))))
        flex = pi - acos(max(-1, min(1, (THIGH*THIGH + SHIN*SHIN - length*length) / (2*THIGH*SHIN))))
        self._rotate(side + "UpperLeg", upper)
        self._rotate(side + "LowerLeg", flex)
        self._rotate(side + "Foot", -upper - flex + twist)

    def _gait(self, mode, ratio):
        _, distance, contact, lift, drop, lean = GAITS[mode]
        if mode == "crawl":
            self._crawl(ratio)
            return
        if self.role == "Cass" and mode == "walk":
            # Keep both ends of the planted stride inside the reach of this rig.
            distance, drop = 1.24, 0.105
        if self.role == "Cass" and mode == "crouch":
            drop, lean = 0.29, 0.43
        phase = ratio * tau
        swing_amount = .69 if mode == "run" else .28
        bob = .025 if mode == "run" else .013
        down = drop + bob * cos(phase * 2)
        drift = .027 if mode == "shamble" else .012
        self._hips(down, -lean, sin(phase) * drift)
        self._twist("Chest", sin(phase) * (.17 if mode == "run" else .07), Z)
        if mode == "shamble":
            self._twist("Chest", .19 + .085 * sin(phase), Y)
            self._twist("Head", -.12, Y)
        for index, side in enumerate(("Left", "Right")):
            offset = (.61 if mode == "shamble" else .5) * index
            cycle = (ratio + offset) % 1
            span = distance * contact
            if cycle < contact:
                y, height, tip = (cycle / contact - .5) * span, 0, 0
            else:
                t = (cycle - contact) / (1 - contact)
                ease = t*t*(3 - 2*t)
                y, height, tip = (.5 - ease) * span, lift * sin(pi*t)**1.4, sin(tau*t) * .21
                if mode == "shamble" and index == 1:
                    height *= .24
                    tip *= .35
            self._feet(side, y, height, down, tip)
            arm = sin(tau * cycle) * swing_amount
            if mode in ("shamble", "chase"):
                arm *= .42
                arm -= .31 if index else .47
            self._rotate(side + "UpperArm", arm)
            self._rotate(side + "LowerArm", -.78 if mode == "run" else -.38 - .18 * cos(phase))
        self._twist("Head", sin(phase) * (.10 if mode == "shamble" else .032), Z)

    def _pose_matrix(self, joint):
        if joint.parent is None:
            return joint.bone.matrix_local @ joint.matrix_basis
        parent = self._pose_matrix(joint.parent)
        return parent @ joint.parent.bone.matrix_local.inverted() @ joint.bone.matrix_local @ joint.matrix_basis

    def _aim(self, joint, target):
        joint.rotation_quaternion = Quaternion()
        matrix = self._pose_matrix(joint)
        local = matrix.inverted() @ target
        joint.rotation_quaternion = Y.rotation_difference(local.normalized())

    def _crawl(self, ratio=None):
        _, distance, contact, lift, drop, lean = GAITS["crawl"]
        sway = .025 * sin(tau * ratio) if ratio is not None else 0
        self._hips(drop, -lean, sway)
        self._twist("Chest", -.7 * sway, Y)
        self._rotate("Neck", -.54)
        self._rotate("Head", -.34)

        def plant(cycle):
            if cycle < contact:
                return (cycle - contact * .5) * distance, 0
            t = (cycle - contact) / (1 - contact)
            return (.5 - t*t*(3 - 2*t)) * contact * distance, lift * sin(pi*t)

        for index, side in enumerate(("Left", "Right")):
            sign = 2 * index - 1
            phase = (ratio + .5 * index) % 1 if ratio is not None else contact * .5
            knee_y, knee_lift = plant(phase)
            wrist_y, wrist_lift = plant((phase + .5) % 1) if ratio is not None else (0, 0)
            thigh, shin, foot = (self.rig.pose.bones[side + name] for name in ("UpperLeg", "LowerLeg", "Foot"))
            self._aim(thigh, Vector((sign * .14, knee_y + .02, .087 + knee_lift)))
            knee = self._pose_matrix(shin).translation
            self._aim(shin, knee + Vector((sign * .027, .42, -.14)))
            ankle = self._pose_matrix(foot).translation
            self._aim(foot, ankle + Vector((0, -.10, -.063)))

            arm, forearm, hand = (self.rig.pose.bones[side + name] for name in ("UpperArm", "LowerArm", "Hand"))
            wrist = Vector((sign * .25, -.36 + wrist_y, .075 + wrist_lift))
            self._aim_limb(arm, forearm, wrist, Vector((sign * .5, .9, -.3)))
            self._aim(hand, self._pose_matrix(hand).translation + Vector((0, -.10, -.025)))

    def _aim_limb(self, upper, lower, target, bend, joint_height=None):
        start = self._pose_matrix(upper).translation
        offset = target - start
        reach = min(offset.length, upper.length + lower.length - .001)
        direction = offset.normalized()
        along = (upper.length**2 + reach**2 - lower.length**2) / (2 * reach)
        center = start + direction * along
        radius = sqrt(max(0, upper.length**2 - along**2))
        if joint_height is None:
            joint = center + radius * (bend - direction * direction.dot(bend)).normalized()
        else:
            # Place the elbow on the bend circle at floor height, on the outside of the torso.
            up = (Z - direction * direction.z).normalized()
            out = direction.cross(up)
            if out.dot(bend) < 0:
                out.negate()
            rise = min(radius, max(-radius, (joint_height - center.z) / up.z))
            joint = center + up * rise + out * sqrt(max(0, radius**2 - rise**2))
        self._aim(upper, joint)
        self._aim(lower, target)

    def _prone(self, ratio, moving):
        phase = ratio * tau
        sway = .016 * sin(phase) if moving else 0
        lift = .004 * cos(2 * phase) if moving else .005 * sin(phase)
        self._hips(HIPS.z - .128 - lift, 0, sway)
        self._rotate("Hips", 1.55)
        self._rotate("Spine", -.07)
        self._rotate("Chest", -.06)
        self._twist("Chest", .065 * sin(phase) if moving else .018 * sin(phase), Y)
        self._rotate("Neck", -.56)
        self._rotate("Head", -.82)

        # Pull back at travel speed, then lift the hand and reach forward again.
        contact = .64
        stride = PRONE_STRIDES[self.role]
        span = stride * contact
        for index, side in enumerate(("Left", "Right")):
            sign = 2 * index - 1
            cycle = (ratio + .5 * index) % 1
            reach, wrist_lift = .035 * sign, 0
            if moving and cycle < contact:
                reach = cycle * stride - span * .5
            elif moving:
                t = (cycle - contact) / (1 - contact)
                reach = (.5 - t*t*(3 - 2*t)) * span
                wrist_lift = .082 * sin(pi * t)**2

            bones = self.rig.pose.bones
            upper, lower, hand = (bones[side + name] for name in ("UpperArm", "LowerArm", "Hand"))
            wrist = Vector((sign * .28, -.66 + reach, .052 + wrist_lift))
            self._aim_limb(upper, lower, wrist, sign * X, .071 + wrist_lift * .35)
            self._aim(hand, self._pose_matrix(hand).translation + Vector((-sign * .012, -.10, -.014)))

            thigh, shin, foot = (bones[side + name] for name in ("UpperLeg", "LowerLeg", "Foot"))
            push = .5 - .5 * cos(tau * (cycle + .13)) if moving else .28 + .15 * index
            ankle = Vector((sign * (.13 + .065 * push), .836 - .118 * push, .088 + .035 * push))
            self._aim_limb(thigh, shin, ankle, Vector((sign, 0, -.22)))
            self._aim(foot, self._pose_matrix(foot).translation + Vector((sign * .018, .13, -.027)))

    def _idle(self, name, ratio):
        if name == "crawl_idle":
            self._crawl()
            return
        low = .011 if name == "idle" else .27
        lean = -.025 if name == "idle" else -.37
        if self.role == "Cass" and name == "crouch_idle":
            low, lean = 0.29, -0.43
        if self.role == "Zombie" and name == "idle":
            low, lean = .125, -.31
        body = sin(tau * ratio)
        down = low + (.009 if low > .1 else .005) * body
        self._hips(down, lean, body * .009)
        if self.role == "Zombie" and name == "idle":
            self._twist("Chest", .18 + .04 * body, Y)
            self._twist("Head", -.14, Y)
        for index, side in enumerate(("Left", "Right")):
            self._feet(side, (-1 if index else 1) * (.08 if low > .1 else .019), 0, down)
            arm = -.07 + body * .015
            if self.role == "Zombie" and name == "idle":
                arm -= .10 if index else .29
            self._rotate(side + "UpperArm", arm)
            self._rotate(side + "LowerArm", -.42 if low > .1 else -.19)

    def _gesture(self, name, ratio):
        if name == "fall":
            drop, pitch, reach, knee = self._pose_between([
                (0, .13, 0, -.38, .20), (.14, .22, -.16, -.81, .58),
                (.42, .61, -.76, -.42, .84), (.72, .831, -1.50, -.44, .24),
                (.84, .822, -1.45, -.31, .19), (1, .83, -1.49, -.24, .10),
            ], ratio)
            self._hips(drop, 0, -.11 * ratio)
            self._rotate("Hips", pitch)
            self._twist("Hips", -.18 * ratio, Z)
            self._twist("Chest", .21 * ratio, Y)
            self._rotate("Head", -.12 * sin(ratio * pi))
            for index, side in enumerate(("Left", "Right")):
                self._rotate(side + "UpperArm", reach * (1 if index else .56))
                self._rotate(side + "LowerArm", -knee * .65)
                self._rotate(side + "UpperLeg", -knee * (.48 if index else .84))
                self._rotate(side + "LowerLeg", knee)
                self._rotate(side + "Foot", -knee * .3)
            return
        arm, torso, elbow, twist = self._pose_between(ACTION_POSES[name], ratio)
        sink = .052 + .25 * abs(torso)
        if name == "takedown":
            sink += .115
        self._hips(sink, torso, twist * .06)
        self._twist("Chest", twist, Z)
        self._feet("Left", -.16 if name != "bite" else -.12, 0, sink)
        self._feet("Right", .14, 0, sink)
        self._rotate("RightUpperArm", arm)
        self._rotate("LeftUpperArm", arm * .74 if name in ("takedown", "bite") else -.25 - .4 * twist)
        self._rotate("RightLowerArm", elbow)
        self._rotate("LeftLowerArm", -.37 + min(0, torso) * .55)
        self._rotate("Head", torso * (.24 if name == "bite" else .57))
        self._twist("Head", -.55 * twist, Z)

    @staticmethod
    def _pose_between(keys, ratio):
        for start, end in zip(keys, keys[1:]):
            if ratio <= end[0]:
                t = (ratio - start[0]) / (end[0] - start[0])
                ease = t*t*(3 - 2*t)
                return tuple(a + (b - a) * ease for a, b in zip(start[1:], end[1:]))
        return keys[-1][1:]

    def _pivot(self, side, ratio):
        self._idle("idle", 0)
        step = sin(pi * ratio)
        down = (.125 if self.role == "Zombie" else .011) + .048 * step
        self._hips(down, -.31 if self.role == "Zombie" else -.07, side * .044 * step)
        self._twist("Chest", side * .22 * step, Z)
        self._twist("Head", side * .27 * step, Z)
        self._feet("Left", .015, .096 * step if side < 0 else 0, down)
        self._feet("Right", -.015, .096 * step if side > 0 else 0, down)

    def _animate(self):
        self.rig.animation_data_create()
        scene = bpy.context.scene
        scene.render.fps = 30
        clips = {"idle": 2.2, "crouch_idle": 2.1, "crawl_idle": 2, "fall": .78,
                 "takedown": 1, "throw": .76, "bite": .66, "attack": .6,
                 "pivot_left": .31, "pivot_right": .31}
        clips.update({key: value[0] for key, value in GAITS.items()})
        if self.role in PRONE_STRIDES:
            clips["authored_crawl"] = clips["crawl"]
            clips["authored_crawl_idle"] = clips["crawl_idle"]
            clips["crawl"] = PRONE_DURATION
        action_data = self.rig.animation_data
        for name, duration in clips.items():
            action = bpy.data.actions.new(name)
            action_data.action = action
            frames = max(11, round(duration * 30))
            for frame in range(frames + 1):
                for joint in self.rig.pose.bones:
                    joint.location = (0, 0, 0)
                    joint.rotation_mode = "QUATERNION"
                    joint.rotation_quaternion = Quaternion()
                ratio = frame / frames
                if self.role in PRONE_STRIDES and name in ("crawl", "crawl_idle"):
                    self._prone(ratio, name == "crawl")
                elif name in ("authored_crawl", "authored_crawl_idle"):
                    self._crawl(ratio if name == "authored_crawl" else None)
                elif name in GAITS:
                    self._gait(name, ratio)
                elif name.endswith("idle"):
                    self._idle(name, ratio)
                elif name.startswith("pivot"):
                    self._pivot(-1 if name == "pivot_left" else 1, ratio)
                else:
                    self._gesture(name, ratio)
                for joint in self.rig.pose.bones:
                    joint.keyframe_insert("rotation_quaternion", frame=frame, group=joint.name)
                self.rig.pose.bones["Hips"].keyframe_insert("location", frame=frame, group="Hips")
            slot = action_data.action_slot
            action_data.action = None
            track = action_data.nla_tracks.new()
            track.name = name
            strip = track.strips.new(name, 0, action)
            strip.action_slot = slot
            track.mute = True
        from quaternius_retarget import PROFILES as motion_profiles
        if self.role in motion_profiles:
            self._quaternius_clips(motion_profiles[self.role])
        for joint in self.rig.pose.bones:
            joint.location = (0, 0, 0)
            joint.rotation_quaternion = Quaternion()

    def _quaternius_clips(self, profile):
        """Retain the authored alternatives before baking the live set."""
        from quaternius_retarget import retarget_many
        data = self.rig.animation_data
        for name in profile.clips:
            track = data.nla_tracks.get(name)
            if track is not None:
                track.name = "authored_" + name
                strip = track.strips[0]
                strip.name = track.name
                strip.action.name = track.name
        retarget_many(self.rig, [(name, name) for name in profile.clips], profile)
