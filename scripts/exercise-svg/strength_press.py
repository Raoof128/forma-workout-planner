"""Two barbell presses with paired projections of the same lifter and bar."""

import math

from core import Camera, glow, shadow
from exercises import plate
from rig import (
    FA,
    FOOT,
    FRAME,
    PAD,
    PLATE,
    SH,
    TH,
    TORSO,
    UA,
    Scene,
    add,
    ease,
    ik,
    lerp,
    mul,
    norm,
    v,
)
from upper_b import draw_skeleton, dual_labels, torso_joints

SIDES = (("r", 1), ("l", -1))
# Match the rig's IK limit, so neither hand ever detaches from a rigid bar.
REACH = UA + FA - 0.5
# A raised front view separates the upper-chest touch from the face.
INCLINE_VIEWS = (
    (Camera(0, 20, 250, 537, 0.755), "F", None),
    (Camera(90, 3, 711, 583, 0.83), "S", "l"),
)
STANDING_VIEWS = (
    (Camera(0, 3, 250, 606, 0.63), "F", None),
    (Camera(97, 3, 675, 606, 0.63), "S", "l"),
)


def _limbs(joints: dict, grip: int, pole: tuple, seated: bool) -> None:
    for side, sign in SIDES:
        shoulder = joints[f"sh{side}"]
        hand = add(joints["bar"], v(sign * grip, 0))
        bend = v(sign * pole[0], pole[1], pole[2])
        joints[f"hd{side}"] = hand
        joints[f"el{side}"] = ik(shoulder, hand, UA, FA, bend)

        hip = add(joints["pelvis"], v(40 * sign, 0))
        if seated:
            ankle = v(64 * sign, -22, 179)
            knee = ik(hip, ankle, TH, SH, v(0.16 * sign, -1, 1))
        else:
            ankle = v(52 * sign, -22, -12)
            knee = lerp(hip, ankle, TH / (TH + SH))
        joints[f"hip{side}"] = hip
        joints[f"knee{side}"] = knee
        joints[f"ankle{side}"] = ankle
        joints[f"toe{side}"] = add(ankle, mul(norm(v(7 * sign, 9, 49)), FOOT))


def incline_skeleton(u: float) -> dict:
    """Start above the shoulders and lower toward the upper chest."""
    spine, joints = torso_joints(v(0, -178), 55)
    joints["spine"] = spine
    grip = 126
    outward = grip - joints["shr"][0]
    # Set the touch point from a vertical forearm at the bottom of the rep.
    forward = 51
    low_y = math.sqrt(UA**2 - outward**2 - forward**2) - FA
    high_y = -math.sqrt(REACH**2 - outward**2)
    offset = lerp(v(0, high_y), v(0, low_y, forward), u)
    joints["bar"] = add(joints["sh_c"], offset)
    _limbs(joints, grip, v(0, 1, 0.20 * (1 - u)), seated=True)
    return joints


def military_skeleton(u: float) -> dict:
    """Keep the load over midfoot and clear its path with the head."""
    # Fix the extended legs first. The hips stay still through the press.
    leg_height = math.sqrt((TH + SH) ** 2 - 12**2 - 12**2)
    clear = ease(max(0, min(1, (u - 0.40) / 0.31)))
    lean = 8.5 * (1 - clear)
    _, joints = torso_joints(v(0, -22 - leg_height), lean)
    tuck = ease(min(1, u / 0.14)) * (1 - clear)
    neck_angle = math.radians(lean + 16 * tuck)
    head_axis = v(0, -math.cos(neck_angle), -math.sin(neck_angle))
    joints["head"] = add(joints["neck"], mul(head_axis, 32))

    grip = 110
    bar_z = 8
    outward = grip - joints["shr"][0]
    high_y = -math.sqrt(REACH**2 - outward**2 - bar_z**2)
    joints["bar"] = v(0, joints["sh_c"][1] - 5 + (high_y + 5) * u, bar_z)
    # Elbows start just ahead of the shaft and open out as it clears the face.
    pole = v(0.38 * math.sin(math.pi * u), 1, 0.055)
    _limbs(joints, grip, pole, seated=False)
    return joints


def _bench(joints: dict) -> list:
    spine = joints["spine"]
    back = v(0, -spine[2], spine[1])
    low = add(joints["pelvis"], mul(back, 51))
    high = add(low, mul(spine, TORSO + 70))
    return [
        ("pad", low, high, 23, PAD, -3),
        ("seat", low, v(0, low[1], 94), 20, PAD, -3),
        ("cross", v(-66, low[1]), v(66, low[1]), 20, PAD, -3),
        ("post", v(0, low[1], 30), v(0, -7, 30), 14, FRAME, -4),
        ("brace", v(0, -7, -169), lerp(low, high, 0.57), 13, FRAME, -4),
        ("base", v(0, -7, -198), v(0, -7, 104), 11, FRAME, -4),
        ("foot", v(-86, -7), v(86, -7), 11, FRAME, -4),
    ]


class _StandingFigure:
    """Scale fixed-width skeleton strokes to fit the taller overhead view."""

    def __init__(self, scene: Scene) -> None:
        self.scene = scene

    def seg(
        self, key: str, a: tuple, b: tuple, width: int, color: str, layer: float
    ) -> None:
        self.scene.seg(key, a, b, round(width * 0.8), color, layer)

    def dot(
        self, key: str, center: tuple, radius: int, color: str, layer: float
    ) -> None:
        self.scene.dot(key, center, round(radius * 0.8), color, layer)


def _press_pose(sc: Scene, joints: dict, seated: bool) -> None:
    views = INCLINE_VIEWS if seated else STANDING_VIEWS
    extras = _bench(joints) if seated else []
    bar = joints["bar"]
    for cam, tag, near in views:
        shadow(sc, cam, f"{tag}shadow", v(0, 0), 110, 238 if seated else 87)
        figure = sc if seated else _StandingFigure(sc)
        draw_skeleton(figure, cam, tag, joints, near, extras)
        for side, sign in SIDES:
            if near and near != side:
                continue
            toe, ankle = joints[f"toe{side}"], joints[f"ankle{side}"]
            heel = v(ankle[0], toe[1], ankle[2] - 6)
            sc.seg(
                f"{tag}sole{side}",
                cam(heel),
                cam(toe),
                21 if seated else 17,
                PLATE,
                0.54,
            )
            if seated:
                high = add(joints["sh_c"], v(38 * sign, -10, 21))
                low = add(high, mul(joints["spine"], -42))
            else:
                high = joints[f"sh{side}"]
                low = lerp(high, joints[f"el{side}"], 0.16)
            layer = 0.15 if seated else 1.04
            glow(sc, f"{tag}target{side}", cam(high), cam(low), layer, 10)

        # The side plate shows the same shaft centre tracked in the front view.
        if near:
            plate(sc, "side", cam(bar), 30 * cam.s, 1.2)
        else:
            left, right = add(bar, v(-233, 0)), add(bar, v(233, 0))
            sc.seg("shaft", cam(left), cam(right), 9, FRAME, 0.9)
            for side, sign in SIDES:
                center = cam(add(bar, v(196 * sign, 0)))
                sc.box(f"plate{side}", center, 18, 60 * cam.s, 0, PLATE, 0.91)


def incline_pose(sc: Scene, channels: dict) -> None:
    _press_pose(sc, incline_skeleton(channels["u"]), seated=True)


def military_pose(sc: Scene, channels: dict) -> None:
    _press_pose(sc, military_skeleton(channels["u"]), seated=False)


INCLINE = {
    "slug": "barbell-incline-bench-press-medium-grip",
    "name": "Barbell Incline Bench Press - Medium Grip",
    "muscles": "Upper chest · front shoulders · triceps",
    "desc": (
        "Front and side views of a medium-grip incline press. Feet stay planted "
        "and the head, back and hips stay supported. The bar lowers from above "
        "the shoulders to the upper chest, pauses with wrists above elbows, "
        "then presses up and slightly back."
    ),
    "pose": incline_pose,
    "start": {"u": 0},
    "floor": False,
    "steps": [
        (0.65, {}, "Feet planted · bar over the shoulders"),
        (2.0, {"u": 1}, "Lower slowly to the upper chest"),
        (0.5, {}, "Pause with wrists above elbows"),
        (1.0, {"u": 0}, "Press up and slightly back"),
        (0.35, {}, "Steady the bar"),
    ],
    "path": "u",
    "track": "sidei",
    "overlays": [(dual_labels(), None)],
}

MILITARY = {
    "slug": "standing-military-press",
    "name": "Standing Military Press",
    "muscles": "Shoulders · triceps",
    "desc": (
        "Front and side views of a standing barbell press. From shoulder height, "
        "the chin draws back to clear a vertical bar path. The arms extend "
        "overhead while the hips and knees stay straight. The bar lowers "
        "slowly to the shoulders along the same path."
    ),
    "pose": military_pose,
    "start": {"u": 0},
    "floor": False,
    "steps": [
        (0.7, {}, "Brace · elbows just in front of the bar"),
        (1.2, {"u": 1}, "Draw your chin back and press straight up"),
        (0.6, {}, "Arms overhead · legs stay straight"),
        (2.0, {"u": 0}, "Clear your chin and lower to the shoulders"),
        (0.3, {}, "Hold steady at shoulder height"),
    ],
    "path": "u",
    "track": "sidei",
    "overlays": [(dual_labels(), None)],
}

ALL = [INCLINE, MILITARY]
