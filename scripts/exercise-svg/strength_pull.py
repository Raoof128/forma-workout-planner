"""A strict overhand pull-up, with simultaneous front and side views."""

import math

from core import Camera, glow, shadow
from rig import (
    FA, FOOT, FRAME, PLATE, SH, TH, TORSO, UA, Scene, add, dist, dot, ease,
    lerp, mul, norm, sub, v,
)
from upper_b import draw_skeleton, dual_labels, torso_joints

BAR_Y = -660
POST_X = 282
GRIP = 110
PELVIS_Z = 18
HANG_LEAN = 16
SIDES = (("r", 1), ("l", -1))
VIEWS = (
    (Camera(0, 2, 250, 606, 0.64), "F", None),
    # A true side view keeps the far end of the bar clear of the face.
    (Camera(90, 0, 740, 606, 0.64), "S", "l"),
)


def _hang_drop() -> float:
    """Vertical reach at full extension, allowing for grip width and lean."""
    _, rest = torso_joints(v(0, 0, PELVIS_Z), HANG_LEAN)
    x, _, z = rest["shr"]
    return math.sqrt((UA + FA) ** 2 - (GRIP - x) ** 2 - z**2)


HANG_DROP = _hang_drop()


def _elbow(shoulder: tuple, hand: tuple, pole: tuple) -> tuple:
    """Solve both links all the way to a straight hang with a fixed grip."""
    # The rig's regular IK keeps a soft elbow by shortening the reach. Here
    # the bar fixes the hand, so the bend radius must reach zero instead.
    span = dist(shoulder, hand)
    axis = norm(sub(hand, shoulder))
    along = (UA**2 - FA**2 + span**2) / (2 * span)
    radius = math.sqrt(max(0.0, UA**2 - along**2))
    bend = norm(sub(pole, mul(axis, dot(axis, pole))))
    return add(shoulder, add(mul(axis, along), mul(bend, radius)))


def pullup_skeleton(u: float) -> dict:
    """Lift the body past the bar without swinging the legs for momentum."""
    # Keep the pelvis under the grip. A small change in the angle of the
    # straight torso moves the face clear of the bar before the chest arrives.
    lean = HANG_LEAN + 9 * ease(min(u / 0.8, 1.0))
    shoulder_y = BAR_Y + HANG_DROP - (HANG_DROP + 18) * u
    pelvis = v(0, shoulder_y + TORSO * math.cos(math.radians(lean)), PELVIS_Z)
    _, joints = torso_joints(pelvis, lean)

    for side, sign in SIDES:
        hand = v(sign * GRIP, BAR_Y)
        shoulder = joints[f"sh{side}"]
        pole = v(sign * (1.3 - 0.9 * u), 1, -0.65)
        joints[f"hd{side}"] = hand
        joints[f"el{side}"] = _elbow(shoulder, hand, pole)

        # Preset the bent knees for clearance. Every lower-body point moves
        # the same vertical distance as the pelvis throughout the repetition.
        hip = add(pelvis, v(sign * 36, 0))
        knee = add(hip, mul(norm(v(-0.04 * sign, 1, 0.27)), TH))
        ankle = add(knee, mul(norm(v(-0.02 * sign, 0.20, -1)), SH))
        joints[f"hip{side}"] = hip
        joints[f"knee{side}"] = knee
        joints[f"ankle{side}"] = ankle
        joints[f"toe{side}"] = add(ankle, mul(norm(v(0, 1, 0.20)), FOOT))
    return joints


def pullup_pose(sc: Scene, channels: dict) -> None:
    joints = pullup_skeleton(channels["u"])
    frame = []
    for side, sign in SIDES:
        x = sign * POST_X
        post = v(x, BAR_Y, -218)
        frame.extend(
            [
                (f"foot{side}", v(x, 0, -250), v(x, 0, 120), 11, FRAME, -4),
                (f"post{side}", v(x, 0, -218), post, 12, FRAME, -4),
                (f"beam{side}", post, v(x, BAR_Y), 10, FRAME, -4),
            ]
        )
    frame.append(("bar", v(-POST_X, BAR_Y), v(POST_X, BAR_Y), 11, PLATE, 0.8))

    for camera, tag, near in VIEWS:
        if near is None:
            shadow(sc, camera, f"{tag}shadow", v(0, 0, -35), 125, 150)
        draw_skeleton(sc, camera, tag, joints, near, frame)
        for side, sign in SIDES:
            if near and side != near:
                continue
            low = add(lerp(joints["pelvis"], joints["sh_c"], 0.43), v(24 * sign, 0, -28))
            high = add(lerp(joints["pelvis"], joints["sh_c"], 0.77), v(38 * sign, 0, -28))
            glow(sc, f"{tag}lat{side}", camera(low), camera(high), 0.15, 11)


PULLUPS = {
    "slug": "pullups",
    "name": "Pullups",
    "muscles": "Lats · biceps · mid back",
    "desc": (
        "Front and side views of an overhand pull-up. With hands just outside "
        "shoulder width, the elbows draw down and the chest rises towards the "
        "fixed bar. The chin clears the bar, then the body lowers slowly to "
        "straight arms. The knees stay bent and the feet remain off the floor."
    ),
    "pose": pullup_pose,
    "start": {"u": 0},
    "floor": False,
    "steps": [
        (1.6, {}, "Hang still · arms straight, palms away"),
        (1.4, {"u": 1}, "Elbows down, chest towards the bar"),
        (1.0, {}, "Chin above the bar · legs still"),
        (2.0, {"u": 0}, "Lower slowly until your arms are straight"),
    ],
    "path": None,
    "track": None,
    "overlays": [(dual_labels(), None)],
}

ALL = [PULLUPS]
