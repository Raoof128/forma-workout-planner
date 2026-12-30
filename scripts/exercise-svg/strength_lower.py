"""Back squat and leg press calf press, each shown from two matched views."""
import math

from core import GLOW, glow, shadow
from exercises import HIP_Z, plate
from legs import FACE, FOOT, RAIL, hands_on
from rig import (
    FA, FLOOR, FRAME, INK, LINE, PAD, PLATE, SH, TH, TORSO, UA,
    add, draw_leg, ik, lerp, mul, side_body, sub, v,
)
from upper_b import STAND_FRONT, STAND_SIDE, draw_skeleton, dual_labels, torso_joints


def squat_skeleton(u):
    """Solve up from planted feet, keeping the bar over the middle of the foot."""
    thigh = math.radians(3 + 87 * u)
    shin = math.radians(2 + 25 * math.sin(thigh))
    # Each knee travels forward and out in line with the turned-out foot.
    forward = SH * math.sin(shin)
    outward = 0.25 * forward - 12 * math.cos(thigh)
    knee_x = 68 + outward
    knee_y = -24 - math.sqrt(SH**2 - forward**2 - outward**2)
    thigh_span = math.sqrt(TH**2 - (knee_x - 38)**2)
    pelvis = v(0, knee_y - thigh_span * math.cos(thigh),
               forward - thigh_span * math.sin(thigh))

    # The bar sits behind the shoulder centre, perpendicular to the spine.
    # Solve the angle of that fixed triangle instead of sliding the bar.
    offset = 35
    lean = math.atan2(offset, TORSO) + math.asin(
        (15 - pelvis[2]) / math.hypot(TORSO, offset)
    )
    spine, joints = torso_joints(pelvis, -math.degrees(lean))
    back = v(0, -math.sin(lean), -math.cos(lean))
    bar = add(joints["sh_c"], mul(back, offset))
    joints["bar"] = bar
    for side, sign in (("r", 1), ("l", -1)):
        joints[f"hip{side}"] = add(pelvis, v(38 * sign, 0))
        joints[f"knee{side}"] = v(knee_x * sign, knee_y, forward)
        joints[f"ankle{side}"] = v(68 * sign, -24)
        joints[f"toe{side}"] = v(80 * sign, -14, 48)
        shoulder = joints[f"sh{side}"]
        hand = add(bar, v(176 * sign, 0))
        joints[f"hd{side}"] = hand
        joints[f"el{side}"] = ik(shoulder, hand, UA, FA, sub(mul(back, 0.4), spine))
    return joints


def squat_pose(sc, c):
    joints = squat_skeleton(c["u"])
    for cam, tag, near in ((STAND_FRONT, "F", None), (STAND_SIDE, "S", "l")):
        shadow(sc, cam, f"{tag}shadow", v(0, 0, 15), 122, 84)
        draw_skeleton(sc, cam, tag, joints, near)
        for side in (("r", "l") if near is None else (near,)):
            # Keep a flat sole below the ankle joint through the entire rep.
            toe = joints[f"toe{side}"]
            heel = v(joints[f"ankle{side}"][0], toe[1], -7)
            sc.seg(f"{tag}sole{side}", cam(heel), cam(toe), 21, PLATE, 0.54)
            hip, knee = joints[f"hip{side}"], joints[f"knee{side}"]
            glow(sc, f"{tag}quad{side}", cam(lerp(hip, knee, 0.28)),
                 cam(lerp(hip, knee, 0.7)), 0.6 if near else 0.06, 10)

    bar = joints["bar"]
    sc.seg("bar", STAND_FRONT(add(bar, v(-274, 0))),
           STAND_FRONT(add(bar, v(274, 0))), 10, FRAME, -1)
    for sign in (-1, 1):
        centre = STAND_FRONT(add(bar, v(232 * sign, 0)))
        sc.box(f"plate{sign}", centre, 24, 88, 0, PLATE, -0.9)
    plate(sc, "side", STAND_SIDE(bar), 44, 1.1)


SQUAT = {
    "slug": "barbell-back-squat",
    "name": "Barbell back squat",
    "muscles": "Quads · glutes · adductors",
    "desc": (
        "Front and side views show the bar across the upper back. Brace your trunk "
        "and bend your hips and knees together, keeping your feet planted and knees "
        "in line with your toes. Push through both feet to stand."
    ),
    "pose": squat_pose,
    "start": {"u": 0},
    "floor": False,
    "steps": [
        (0.8, {}, "Brace with the bar across your upper back"),
        (2.0, {"u": 1}, "Sit down and back, knees tracking with toes"),
        (0.5, {}, "Keep both feet planted"),
        (1.2, {"u": 0}, "Push through both feet to stand"),
    ],
    "path": "u",
    "track": "sidei",
    "overlays": [(dual_labels(), None)],
}


# The entire leg stays still. Only the ankle turns, moving the sled along
# its rails as the forefoot rolls against the low end of the platform.
HIP = v(270, 510)
ANKLE = add(HIP, mul(RAIL, 313))
KNEE = ik(HIP, ANKLE, TH, SH, FACE)


def calf_press_foot(u):
    angle = math.radians(30 * u)
    travel = FOOT * math.sin(angle)
    ball = add(mul(FACE, FOOT * math.cos(angle)), mul(RAIL, travel))
    toe = add(ball, mul(FACE, 18))
    # Plate centreline is one foot radius plus half a plate behind contact.
    plate_axis = mul(RAIL, travel + 11 + 9)
    return ball, toe, plate_axis


def calf_press_pose(sc, c):
    ball, toe, axis = calf_press_foot(c["u"])
    shoulder = add(HIP, mul(FACE, TORSO))
    pad = sub(HIP, mul(RAIL, 44))
    sc.seg("base", v(68, FLOOR - 7), v(588, FLOOR - 7), 14, FRAME, -3)
    sc.seg("seatpost", pad, v(pad[0], FLOOR - 7), 18, FRAME, -3)
    sc.seg("backpad", pad, add(pad, mul(FACE, TORSO + 50)), 30, PAD, -2)
    sc.box("seat", add(HIP, v(4, 41)), 120, 22, 0, PAD, -2)
    side_body(sc, HIP, shoulder)
    grip = add(HIP, v(-28, 20))
    sc.seg("handle", add(grip, v(-26, 0)), add(grip, v(26, 0)), 16, FRAME, 0.8)
    hands_on(sc, shoulder, grip, (-1, 1, 0.6))

    rail = sub(ANKLE, mul(FACE, 34))
    sc.seg("rail", sub(rail, mul(RAIL, 438)), add(rail, mul(RAIL, 102)), 14, FRAME, -3)
    carriage = add(rail, add(axis, mul(RAIL, 34)))
    sc.seg("sled", carriage, add(carriage, mul(FACE, 120)), 24, PAD, -2.6)
    sc.seg("mount", add(carriage, mul(FACE, 120)),
           add(ANKLE, add(axis, mul(FACE, 86))), 22, PAD, -2.6)
    plate(sc, "weight", add(carriage, mul(FACE, 100)), 42, -2.4)

    for side, z in (("f", -HIP_Z), ("n", HIP_Z)):
        offset = v(0, 0, z)
        ankle = add(ANKLE, offset)
        draw_leg(sc, side, add(HIP, offset), add(KNEE, offset), ankle,
                 add(ankle, ball), 0.5 if z > 0 else -1)
    glow(sc, "calf", lerp(KNEE, ANKLE, 0.24), lerp(KNEE, ANKLE, 0.58), 0.6, 10)

    # Use the same foot and plate geometry in the enlarged side view.
    detail = v(838, 407)
    zoom = 2.5
    sc.seg("shin", add(detail, mul(sub(KNEE, ANKLE), 0.38 * zoom)),
           detail, 36 * zoom, INK)
    sc.seg("instep", detail, add(detail, mul(ball, zoom)), 22 * zoom, INK, 0.5)
    sc.dot("pivot", detail, 10, GLOW, 1)
    for tag, origin, scale, length in (("main", ANKLE, 1, 150), ("zoom", detail, zoom, 78)):
        centre = add(origin, mul(add(axis, mul(FACE, 27 + length / 2)), scale))
        sc.box(f"{tag}plate", centre, 18 * scale, length * scale, -math.pi / 4, FRAME, -2)
        sc.seg(f"{tag}toes", add(origin, mul(ball, scale)),
               add(origin, mul(toe, scale)), 22 * scale, PLATE, 0.7)
        edge = add(origin, mul(RAIL, 11 * scale))
        sc.seg(f"{tag}contact", add(edge, mul(ball, scale)),
               add(edge, mul(toe, scale)), 3 * scale, GLOW, 0.8)


CALF_PRESS = {
    "slug": "calf-press-on-the-leg-press-machine",
    "name": "Calf Press On The Leg Press Machine",
    "muscles": "Calves",
    "desc": (
        "Sit with your back supported, the balls of your feet on the lower part "
        "of the plate and heels free. With knees slightly bent and still, extend "
        "your ankles to press the plate away. Pause and slowly return. "
        "A close-up shows the ankle motion."
    ),
    "pose": calf_press_pose,
    "start": {"u": 0},
    "steps": [
        (0.9, {}, "Balls of the feet on the plate, heels free"),
        (1.2, {"u": 1}, "Press through your forefeet, knees still"),
        (1.0, {}, "Hold the calf contraction"),
        (2.0, {"u": 0}, "Lower your heels under control"),
    ],
    "path": None,
    "track": None,
    "overlays": [(
        f'<line x1="610" x2="610" y1="130" y2="600" stroke="{LINE}" stroke-width="3" '
        'stroke-dasharray="2 10" stroke-linecap="round"/>'
        '<text class="t" x="785" y="598" font-size="18" font-weight="700" '
        'text-anchor="middle" letter-spacing="2" style="fill:#59635d">ANKLE DETAIL</text>',
        None,
    )],
}

ALL = [SQUAT, CALF_PRESS]
