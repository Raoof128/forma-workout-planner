"""Conventional barbell deadlift and strict bent-over row, seen from two angles."""

import math

from core import Camera, glow
from legs import smooth
from rig import (
    FA, FOOT, FRAME, LIME, LINE, PLATE, SH, TH, TORSO, UA, Scene, add, dist,
    dot, lerp, mul, norm, sub, v,
)
from upper_b import draw_skeleton, dual_labels, torso_joints

# True elevation views keep both plate edges on the ground at the same time.
FRONT = Camera(0, 0, 250, 605, 0.78)
SIDE = Camera(90, 0, 680, 605, 0.78)
# The lower row posture leaves room for a closer view of the pull.
ROW_FRONT = Camera(0, 0, 250, 605, 0.97)
ROW_SIDE = Camera(90, 0, 680, 605, 0.97)
SIDES = (("r", 1), ("l", -1))
ANKLE = v(0, -24)
SHOULDER_X = torso_joints(v(0, 0), 0)[1]["shr"][0]
DEADLIFT_RADIUS = 74
ROW_RADIUS = 48


def _joint(root: tuple, target: tuple, first: float, second: float, pole: tuple) -> tuple:
    """Two rigid links with exact extension at the hang or lockout."""
    # The standard rig keeps a slight bend. A fixed bar and planted feet
    # require the bend radius to reach zero without moving either endpoint.
    span = dist(root, target)
    axis = norm(sub(target, root))
    along = (first**2 - second**2 + span**2) / (2 * span)
    radius = math.sqrt(max(0.0, first**2 - along**2))
    bend = norm(sub(pole, mul(axis, dot(axis, pole))))
    return add(root, add(mul(axis, along), mul(bend, radius)))


def _fit_limbs(joints: dict, knee: tuple, bar: tuple, grip: float, *, row: bool) -> dict:
    joints["bar"] = bar
    for side, sign in SIDES:
        step = v(42 * sign, 0)
        joints[f"hip{side}"] = add(joints["pelvis"], step)
        joints[f"knee{side}"] = add(knee, step)
        ankle = add(ANKLE, step)
        joints[f"ankle{side}"] = ankle
        joints[f"toe{side}"] = add(ankle, v(8 * sign, 10, math.sqrt(FOOT**2 - 8**2 - 10**2)))

        shoulder = joints[f"sh{side}"]
        hand = add(bar, v(grip * sign, 0))
        joints[f"hd{side}"] = hand
        if row:
            # Elbows travel back alongside the ribs with a little room outside.
            elbow = _joint(shoulder, hand, UA, FA, v(0.1 * sign, -0.55, -1))
        else:
            elbow = lerp(shoulder, hand, UA / (UA + FA))
        joints[f"el{side}"] = elbow
    return joints


def row_skeleton(u: float) -> dict:
    """Static hip hinge. Only the arms and the bar move during the pull."""
    shin, thigh = math.radians(2), math.radians(30)
    knee = add(ANKLE, v(0, -SH * math.cos(shin), -SH * math.sin(shin)))
    hip = add(knee, v(0, -TH * math.cos(thigh), -TH * math.sin(thigh)))
    spine, joints = torso_joints(hip, -73)
    grip = 86
    reach = math.sqrt((UA + FA)**2 - (grip - SHOULDER_X)**2)
    shoulder = joints["sh_c"]
    hang = add(shoulder, v(0, reach))
    # Stop at the abdominal surface. The eased departure from full reach
    # avoids sudden elbow flexion as the hands leave the hanging position.
    abdomen = add(lerp(shoulder, hip, 0.56), mul(v(0, spine[2], -spine[1]), 42))
    bar = lerp(hang, abdomen, u * u * (2 - u))
    return _fit_limbs(joints, knee, bar, grip, row=True)


def deadlift_skeleton(u: float) -> dict:
    """Solve the hip between the knee and shoulder for a vertical bar path."""
    grip, bar_z = 84, 31
    reach_sq = (UA + FA)**2 - (grip - SHOULDER_X)**2
    full_height = -ANKLE[1] + SH + TH + TORSO - math.sqrt(reach_sq - bar_z**2)
    # Ease into straight legs so the final few degrees of extension are smooth.
    height = DEADLIFT_RADIUS + (full_height - DEADLIFT_RADIUS) * u * (2 - u)
    bar = v(0, -height, bar_z)

    # Keep the bar close to the shin as the knees clear its path. Beyond
    # the knees the shoulders come back over the feet as the hips extend.
    hinge = 1 - smooth(2 * u - 1)
    shin = math.atan2(8, height + ANKLE[1])
    knee_z = SH * math.sin(shin) * hinge
    knee = add(ANKLE, v(0, -math.sqrt(SH**2 - knee_z**2), knee_z))
    shoulder_z = 33 * hinge + 0.4 * knee_z + 32 * math.sin(math.pi * u)**2
    shoulder_y = -height - math.sqrt(reach_sq - (shoulder_z - bar_z)**2)
    shoulder = v(0, shoulder_y, shoulder_z)
    hip = _joint(knee, shoulder, TH, TORSO, v(0, 0, -1))
    lean = math.atan2(shoulder_z - hip[2], hip[1] - shoulder_y)
    _, joints = torso_joints(hip, -math.degrees(lean))
    return _fit_limbs(joints, knee, bar, grip, row=False)


def _barbell(sc: Scene, bar: tuple, radius: float, front: Camera, profile: Camera) -> None:
    # Keep the sleeves inside their panel at either camera scale.
    middle = front(bar)
    sc.seg("shaft", add(middle, v(-194, 0)), add(middle, v(194, 0)), 10, FRAME, 0.8)
    for side, sign in SIDES:
        centre = add(middle, v(sign * 160, 0))
        sc.box(f"plate{side}", centre, 21, 2 * radius * front.s, 0, PLATE, 0.9)
        collar = add(middle, v(sign * 144, 0))
        sc.box(f"collar{side}", collar, 7, 24, 0, FRAME, 0.9)

    # A grip plate leaves the shin, elbow and wrist visible in profile.
    centre = profile(bar)
    rim = radius * profile.s
    unit = [v(math.cos(i * math.pi / 12), math.sin(i * math.pi / 12)) for i in range(25)]
    outer = [add(centre, mul(p, rim)) for p in unit]
    inner = [add(centre, mul(p, rim - 8)) for p in reversed(unit)]
    sc.poly("rim", outer + inner, PLATE, 1.1)
    for i in (0, 8, 16):
        sc.seg(f"spoke{i}", centre, add(centre, mul(unit[i], rim - 6)), 6, FRAME, 1.11)
    sc.dot("hub", centre, 12, PLATE, 1.12)
    sc.dot("bore", centre, 6, LIME, 1.13)


def _views(sc: Scene, joints: dict, radius: float, front: Camera, profile: Camera) -> None:
    sc.seg("front_floor", v(43, 605), v(457, 605), 3, LINE, -4)
    sc.seg("side_floor", v(493, 605), v(917, 605), 3, LINE, -4)
    for cam, tag, near in ((front, "F", None), (profile, "S", "l")):
        draw_skeleton(sc, cam, tag, joints, near)
        for side in (("r", "l") if near is None else (near,)):
            # Align the flat sole to the floor at either scale.
            toe = cam(joints[f"toe{side}"])
            heel = cam(v(joints[f"ankle{side}"][0], 0, -8))
            sc.seg(f"{tag}sole{side}", v(heel[0], 594), v(toe[0], 594), 22, PLATE, 0.54)
    _barbell(sc, joints["bar"], radius, front, profile)


def row_pose(sc: Scene, channels: dict) -> None:
    joints = row_skeleton(channels["u"])
    _views(sc, joints, ROW_RADIUS, ROW_FRONT, ROW_SIDE)
    hip, shoulder = joints["pelvis"], joints["sh_c"]
    spine = norm(sub(shoulder, hip))
    back = mul(v(0, -spine[2], spine[1]), 26)
    glow(sc, "mid_back", ROW_SIDE(add(lerp(hip, shoulder, 0.4), back)),
         ROW_SIDE(add(lerp(hip, shoulder, 0.83), back)), 0.15, 11)


def deadlift_pose(sc: Scene, channels: dict) -> None:
    joints = deadlift_skeleton(channels["u"])
    _views(sc, joints, DEADLIFT_RADIUS, FRONT, SIDE)
    for side, _ in SIDES:
        hip, knee = joints[f"hip{side}"], joints[f"knee{side}"]
        glow(sc, f"quad{side}", FRONT(lerp(hip, knee, 0.28)),
             FRONT(lerp(hip, knee, 0.68)), 0.005, 10)
    hip, knee = joints["hipl"], joints["kneel"]
    thigh = norm(sub(knee, hip))
    back = mul(v(0, thigh[2], -thigh[1]), 13)
    glow(sc, "hamstring", SIDE(add(lerp(hip, knee, 0.08), back)),
         SIDE(add(lerp(hip, knee, 0.65), back)), 0.56, 11)


ROW = {
    "slug": "bent-over-barbell-row",
    "name": "Bent Over Barbell Row",
    "muscles": "Mid back · lats · biceps · rear shoulders",
    "desc": (
        "Front and side views of a barbell row. With a slight bend in the knees, "
        "hinge forward and hold the back straight. Let the bar hang below the "
        "shoulders with an overhand grip. Draw the elbows back to bring the bar "
        "toward the abdomen, then lower it slowly without swinging the torso."
    ),
    "pose": row_pose,
    "start": {"u": 0},
    "floor": False,
    "steps": [
        (1.1, {}, "Hinge forward · overhand grip, arms long"),
        (1.2, {"u": 1}, "Draw your elbows back · keep your torso still"),
        (0.7, {}, "Pause at your abdomen"),
        (1.8, {"u": 0}, "Lower slowly until your arms are straight"),
    ],
    "path": "u",
    "track": "bore",
    "overlays": [(dual_labels(), None)],
}

DEADLIFT = {
    "slug": "barbell-deadlift",
    "name": "Barbell Deadlift",
    "muscles": "Glutes · hamstrings · quads · lower back",
    "desc": (
        "Front and side views of a conventional deadlift. Start with the bar on "
        "the floor over midfoot, hands just outside the legs. Brace and push "
        "through both feet. Hips and shoulders rise together with the arms "
        "straight and the bar close. Stand tall, then hinge back and bend the "
        "knees to lower the bar to the floor."
    ),
    "pose": deadlift_pose,
    "start": {"u": 0},
    "floor": False,
    "steps": [
        (1.0, {}, "Bar over midfoot · hands outside your legs"),
        (1.3, {"u": 1}, "Push the floor away · bar close, arms straight"),
        (0.6, {}, "Stand tall"),
        (1.7, {"u": 0}, "Send your hips back, then bend your knees"),
    ],
    "path": "u",
    "track": "bore",
    "overlays": [(dual_labels(), None)],
}

ALL = [ROW, DEADLIFT]
