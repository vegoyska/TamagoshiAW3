from build123d import *

# ==============================================================================
# TamagoshiAW3 - Apple Watch Series 3 (38 mm) Landscape Cloud-Critter Case
# Target printer: Bambu Lab (PLA, 0.4 mm nozzle, 0.16-0.20 mm layer height)
# Hardware: 2x M2x10 mm socket/pan head screws (rear-mounted, child-safe)
# ==============================================================================

# --- Named Parametric Dimensions (mm) ---
# Apple Watch Series 3 38 mm nominal: 38.6 x 33.3 x 11.4 mm (incl. 1.4 mm sensor dome)
WATCH_CAVITY_L = 39.0          # X-axis (lug-to-lug + 0.4 mm PLA fit clearance)
WATCH_CAVITY_W = 33.7          # Y-axis (width + 0.4 mm PLA fit clearance)
WATCH_CAVITY_R = 6.7           # XY corner radius matching 38 mm chassis

SCREEN_WIN_L = 33.2            # Front OLED window + full touch perimeter
SCREEN_WIN_W = 27.6
SCREEN_WIN_R = 4.8

# Z-stack (split mating plane at Z = 0.0)
FRONT_Z_H = 8.6                # Front shell Z: [0.0 .. +8.6]
FRONT_CAVITY_Z = 6.6           # Front cavity Z: [0.0 .. +6.6], bezel lip = 2.0 mm
BACK_Z_H = 8.2                 # Back shell Z: [-8.2 .. 0.0]
BACK_CAVITY_Z = 4.2            # Back cavity Z: [-4.2 .. 0.0], charger surround = 4.0 mm

# Magnetic Charger Puck Bay (Apple puck = 27.9-28.0 mm dia)
CHARGER_BAY_DIA = 28.8         # 0.4 mm radial slip-fit
CHARGER_CABLE_W = 5.8          # Bottom cable exit slot width

# Digital Crown (Top-Left in landscapeRight) & Anti-Press C-Collar
CROWN_X = -8.2
CROWN_WINDOW_W = 12.2          # Inner opening clearing the crown wheel
CROWN_THUMB_SCALLOP_W = 16.0   # Wide ergonomic top finger-scroll notch (for 6yo thumb!)
CROWN_THUMB_SCALLOP_R = 4.0    # Smooth rounded notch corners
CROWN_COLLAR_Y_INNER = WATCH_CAVITY_W / 2.0  # 16.85 mm (flush with inner watch wall)
CROWN_COLLAR_THICK_Y = 1.15    # Sits right behind crown wheel to block inward click
CROWN_COLLAR_Y_OUTER = CROWN_COLLAR_Y_INNER + CROWN_COLLAR_THICK_Y  # 18.00 mm
CROWN_STEM_SLOT_W = 4.0        # Clears crown stem (~3.2 mm dia) with zero drag

# Captive retention pocket for C-collar tabs (seated flush on BackShell pocket floor)
POCKET_X_W = 16.4
POCKET_Z_BOT = -1.10
POCKET_Z_TOP = 1.10

# Side Button Parent-Only Pinhole (Top-Right in landscapeRight)
SIDE_BTN_X = 5.5
PARENT_PINHOLE_DIA = 2.2

# Acoustic Speaker & Mic Slots (Bottom edge -Y)
SPEAKER_SLOT_OFFSETS = (-7.5, 0.0, 7.5)
SPEAKER_SLOT_W = 4.6
SPEAKER_SLOT_H = 2.2

# 2x M2x10 mm Child-Safe Rear Fasteners (X = +/- 25.5, Y = 0.0)
SCREW_X = 25.5
SCREW_Y = 0.0
M2_CLEARANCE_DIA = 2.3         # Back shell through-hole
M2_CBORE_DIA = 4.4             # Back shell counterbore for ISO 4762 / DIN 7985 M2 head
M2_CBORE_DEPTH = 2.8
M2_PILOT_DIA = 1.80            # Front shell self-tapping PLA pilot bore
M2_PILOT_DEPTH = 6.2           # Leaves 2.4 mm solid front wall

# 4x Integrated Alignment Dowel Pins (Front -> Back pockets, zero shear/twist)
PIN_COORDS = [(-22.8, 12.0), (22.8, 12.0), (-22.8, -12.0), (22.8, -12.0)]
PIN_DIA = 2.6
PIN_H = 2.4
PIN_HOLE_DIA = 2.95            # 0.175 mm radial clearance for crisp PLA fit
PIN_HOLE_DEPTH = 2.8

# Integrated Lanyard Loop (Upper-Right cloud ear/lobe)
LANYARD_X = 32.5
LANYARD_Y = 16.5
LANYARD_OUTER_R = 6.4
LANYARD_INNER_R = 2.7          # 5.4 mm diameter eyelet, 3.7 mm thick PLA ring

# Outer Cloud Silhouette (9 smooth puffy lobes + central pillow body)
CLOUD_LOBES = [
    (-21.5,  13.0, 14.5),      # Top-left puff (frames crown)
    ( -7.5,  15.5, 13.0),      # Top-mid-left puff (gently frames crown notch)
    (  7.5,  16.5, 14.0),      # Top-mid-right puff (covers side button)
    ( 21.5,  13.0, 14.5),      # Top-right puff
    ( 25.5,   0.0, 13.5),      # Right cheek (houses right M2 boss)
    ( 20.5, -13.0, 14.0),      # Bottom-right puff
    (  0.0, -16.0, 14.5),      # Bottom-center puff (cable exit + speaker)
    (-20.5, -13.0, 14.0),      # Bottom-left puff
    (-25.5,   0.0, 13.5),      # Left cheek (houses left M2 boss)
]

def make_cloud_sketch():
    with BuildSketch() as sk:
        RectangleRounded(52.0, 38.0, 12.0)
        for lx, ly, lr in CLOUD_LOBES:
            with Locations((lx, ly)):
                Circle(lr)
        # Integrated lanyard loop outer ear
        with Locations((LANYARD_X, LANYARD_Y)):
            Circle(LANYARD_OUTER_R)
        # Smooth bridge connecting lanyard ear to top-right puff
        with Locations((27.0, 14.8)):
            RectangleRounded(12.0, 9.5, 3.5)
        # Ergonomic open thumb-scroll recess above Digital Crown (Y >= 18.6 mm)
        # Lets a 6-year-old roll the serrated crown effortlessly from the top!
        with Locations((CROWN_X, CROWN_COLLAR_Y_OUTER + 10.6)):
            RectangleRounded(CROWN_THUMB_SCALLOP_W, 20.0, CROWN_THUMB_SCALLOP_R, mode=Mode.SUBTRACT)
    return sk.sketch

# ------------------------------------------------------------------------------
# 1. FRONT SHELL (Z: 0.0 .. +8.6 mm, prints face-down on Bambu PEI plate)
# ------------------------------------------------------------------------------
with BuildPart() as front_bp:
    with BuildSketch(Plane.XY):
        insert(make_cloud_sketch())
    extrude(amount=FRONT_Z_H)

    # Soft pillowy fillet on outer front face perimeter (+Z)
    top_edges = front_bp.faces().sort_by(Axis.Z)[-1].edges()
    fillet(top_edges, radius=2.2)

    # Cut lanyard hole right through front shell
    with BuildSketch(Plane.XY):
        with Locations((LANYARD_X, LANYARD_Y)):
            Circle(LANYARD_INNER_R)
    extrude(amount=FRONT_Z_H, mode=Mode.SUBTRACT)

    # Cut watch cavity from split plane Z=0 up to Z=FRONT_CAVITY_Z
    with BuildSketch(Plane.XY):
        RectangleRounded(WATCH_CAVITY_L, WATCH_CAVITY_W, WATCH_CAVITY_R)
    extrude(amount=FRONT_CAVITY_Z, mode=Mode.SUBTRACT)

    # Cut front display window all the way through front bezel
    with BuildSketch(Plane.XY):
        RectangleRounded(SCREEN_WIN_L, SCREEN_WIN_W, SCREEN_WIN_R)
    extrude(amount=FRONT_Z_H, mode=Mode.SUBTRACT)

    # Chamfer inner screen bezel on front face (+Z) for smooth finger swipes
    front_face = front_bp.faces().sort_by(Axis.Z)[-1]
    inner_win_edges = [
        e for e in front_face.edges()
        if abs(e.center().X) < (SCREEN_WIN_L / 2.0 + 1.0)
        and abs(e.center().Y) < (SCREEN_WIN_W / 2.0 + 1.0)
    ]
    if inner_win_edges:
        chamfer(inner_win_edges, length=1.1)

    # Cut upper half of Digital Crown wheel pass-through opening (Z = 0 .. +4.6 mm)
    with Locations((CROWN_X, CROWN_COLLAR_Y_INNER + 3.0, 2.3)):
        Box(CROWN_WINDOW_W, 8.0, 4.6, mode=Mode.SUBTRACT)

    # Cut captive retention pocket for Anti-Press C-Collar tabs (Z = 0 .. +1.10 mm)
    # Pocket inner wall flush at Y = CROWN_COLLAR_Y_INNER, outer clearance +0.15 mm for easy insertion
    with Locations((CROWN_X, CROWN_COLLAR_Y_INNER + (CROWN_COLLAR_THICK_Y + 0.15) / 2.0, POCKET_Z_TOP / 2.0)):
        Box(POCKET_X_W, CROWN_COLLAR_THICK_Y + 0.15, POCKET_Z_TOP, mode=Mode.SUBTRACT)

    # Cut Side Button parent-only pinhole (top-right wall, recessed for toothpick/SIM pin)
    with Locations(Pos(SIDE_BTN_X, WATCH_CAVITY_W / 2.0 + 10.0, 0.4) * Rot(90, 0, 0)):
        Cylinder(radius=PARENT_PINHOLE_DIA / 2.0, height=22.0, mode=Mode.SUBTRACT)

    # Cut bottom acoustic speaker/mic channels (upper half on split plane)
    for sx in SPEAKER_SLOT_OFFSETS:
        with Locations((sx, -(WATCH_CAVITY_W / 2.0 + 10.0), SPEAKER_SLOT_H / 4.0)):
            Box(SPEAKER_SLOT_W, 22.0, SPEAKER_SLOT_H / 2.0, mode=Mode.SUBTRACT)

    # Cut 2x M2 self-tapping pilot bores from Z=0 up to Z=M2_PILOT_DEPTH
    for sx in (-SCREW_X, SCREW_X):
        with Locations((sx, SCREW_Y, M2_PILOT_DEPTH / 2.0)):
            Cylinder(radius=M2_PILOT_DIA / 2.0, height=M2_PILOT_DEPTH, mode=Mode.SUBTRACT)

    # Add 4x integrated alignment dowel pins protruding into -Z (from Z=0 to Z=-PIN_H)
    for px, py in PIN_COORDS:
        with Locations((px, py, -PIN_H / 2.0)):
            Cylinder(radius=PIN_DIA / 2.0, height=PIN_H)
        pin_tip_edges = [
            e for e in front_bp.edges()
            if abs(e.center().X - px) < PIN_DIA
            and abs(e.center().Y - py) < PIN_DIA
            and abs(e.center().Z + PIN_H) < 0.1
        ]
        if pin_tip_edges:
            chamfer(pin_tip_edges, length=0.4)

front_shell = front_bp.part
front_shell.label = "FrontShell_Cloud"
front_shell.color = Color(0.98, 0.78, 0.86)  # Pastel Kawaii Pink

# ------------------------------------------------------------------------------
# 2. BACK SHELL (Z: -8.2 .. 0.0 mm, prints back-down on Bambu PEI plate)
# ------------------------------------------------------------------------------
with BuildPart() as back_bp:
    with BuildSketch(Plane.XY):
        insert(make_cloud_sketch())
    extrude(amount=-BACK_Z_H)

    # Soft pillowy fillet on outer rear face perimeter (-Z)
    bot_edges = back_bp.faces().sort_by(Axis.Z)[0].edges()
    fillet(bot_edges, radius=2.2)

    # Cut lanyard hole right through back shell
    with BuildSketch(Plane.XY):
        with Locations((LANYARD_X, LANYARD_Y)):
            Circle(LANYARD_INNER_R)
    extrude(amount=-BACK_Z_H, mode=Mode.SUBTRACT)

    # Cut lower watch cavity from split plane Z=0 down to Z=-BACK_CAVITY_Z
    with BuildSketch(Plane.XY):
        RectangleRounded(WATCH_CAVITY_L, WATCH_CAVITY_W, WATCH_CAVITY_R)
    extrude(amount=-BACK_CAVITY_Z, mode=Mode.SUBTRACT)

    # Cut central Ø 28.8 mm magnetic charger puck bay all the way through rear wall
    with BuildSketch(Plane.XY):
        Circle(CHARGER_BAY_DIA / 2.0)
    extrude(amount=-BACK_Z_H, mode=Mode.SUBTRACT)

    # Chamfer rear edge of charger bay for smooth magnetic puck drop-in
    back_face = back_bp.faces().sort_by(Axis.Z)[0]
    charger_rim_edges = [
        e for e in back_face.edges()
        if abs(e.center().X) < (CHARGER_BAY_DIA / 2.0 + 1.0)
        and abs(e.center().Y) < (CHARGER_BAY_DIA / 2.0 + 1.0)
        and e.geom_type == GeomType.CIRCLE
    ]
    if charger_rim_edges:
        chamfer(charger_rim_edges, length=0.8)

    # Cut vertical magnetic charger cable exit groove running downward (-Y)
    with Locations((0.0, -21.0, -(BACK_Z_H + 3.4) / 2.0)):
        Box(CHARGER_CABLE_W, 28.0, BACK_Z_H - 3.4, mode=Mode.SUBTRACT)

    # Cut lower half of Digital Crown wheel pass-through opening (Z = -3.6 .. 0 mm)
    with Locations((CROWN_X, CROWN_COLLAR_Y_INNER + 3.0, -1.8)):
        Box(CROWN_WINDOW_W, 8.0, 3.6, mode=Mode.SUBTRACT)

    # Cut captive retention pocket for Anti-Press C-Collar tabs (Z = -1.10 .. 0 mm)
    with Locations((CROWN_X, CROWN_COLLAR_Y_INNER + (CROWN_COLLAR_THICK_Y + 0.15) / 2.0, POCKET_Z_BOT / 2.0)):
        Box(POCKET_X_W, CROWN_COLLAR_THICK_Y + 0.15, abs(POCKET_Z_BOT), mode=Mode.SUBTRACT)

    # Cut Side Button parent-only pinhole (matches front shell)
    with Locations(Pos(SIDE_BTN_X, WATCH_CAVITY_W / 2.0 + 10.0, 0.4) * Rot(90, 0, 0)):
        Cylinder(radius=PARENT_PINHOLE_DIA / 2.0, height=22.0, mode=Mode.SUBTRACT)

    # Cut bottom acoustic speaker/mic channels (lower half on split plane)
    for sx in SPEAKER_SLOT_OFFSETS:
        with Locations((sx, -(WATCH_CAVITY_W / 2.0 + 10.0), -SPEAKER_SLOT_H / 4.0)):
            Box(SPEAKER_SLOT_W, 22.0, SPEAKER_SLOT_H / 2.0, mode=Mode.SUBTRACT)

    # Cut 2x M2 rear-mounted counterbored screw holes
    for sx in (-SCREW_X, SCREW_X):
        with Locations((sx, SCREW_Y, -BACK_Z_H / 2.0)):
            Cylinder(radius=M2_CLEARANCE_DIA / 2.0, height=BACK_Z_H, mode=Mode.SUBTRACT)
        with Locations((sx, SCREW_Y, -BACK_Z_H + M2_CBORE_DEPTH / 2.0)):
            Cylinder(radius=M2_CBORE_DIA / 2.0, height=M2_CBORE_DEPTH, mode=Mode.SUBTRACT)

    # Cut 4x alignment pin receiving pockets on split plane Z=0 -> -PIN_HOLE_DEPTH
    for px, py in PIN_COORDS:
        with Locations((px, py, -PIN_HOLE_DEPTH / 2.0)):
            Cylinder(radius=PIN_HOLE_DIA / 2.0, height=PIN_HOLE_DEPTH, mode=Mode.SUBTRACT)

back_shell = back_bp.part
back_shell.label = "BackShell_Cloud"
back_shell.color = Color(0.80, 0.74, 0.96)  # Pastel Kawaii Lavender

# ------------------------------------------------------------------------------
# 3. CAPTIVE ANTI-PRESS DIGITAL CROWN C-COLLAR (blocks clicking, allows spinning)
# ------------------------------------------------------------------------------
# Seated flush on BackShell pocket floor (Z = -1.10 mm) with retention ears captured
# between FrontShell and BackShell so a child can NEVER remove it.
with BuildPart() as collar_bp:
    collar_y_center = CROWN_COLLAR_Y_INNER + CROWN_COLLAR_THICK_Y / 2.0
    # Central plate spanning the crown wheel opening (width 11.8 mm, Z: -3.4 .. +4.4 mm)
    with Locations((CROWN_X, collar_y_center, 0.5)):
        Box(11.8, CROWN_COLLAR_THICK_Y, 7.8)
    # Retention tabs seated flush on Z = POCKET_Z_BOT (-1.10 mm) up to Z = +0.95 mm
    tab_h = 2.05
    with Locations((CROWN_X, collar_y_center, POCKET_Z_BOT + tab_h / 2.0)):
        Box(16.0, CROWN_COLLAR_THICK_Y, tab_h)
    # U/C-slot open downward (-Z) so collar drops cleanly around the Digital Crown stem
    with Locations((CROWN_X, collar_y_center, -1.7)):
        Box(CROWN_STEM_SLOT_W, CROWN_COLLAR_THICK_Y + 1.0, 4.6, mode=Mode.SUBTRACT)
    with Locations(Pos(CROWN_X, collar_y_center, 0.6) * Rot(90, 0, 0)):
        Cylinder(radius=CROWN_STEM_SLOT_W / 2.0, height=CROWN_COLLAR_THICK_Y + 1.0, mode=Mode.SUBTRACT)

crown_collar = collar_bp.part
crown_collar.label = "CrownBlocker_C_Collar"
crown_collar.color = Color(0.99, 0.92, 0.62)  # Pastel Cream Yellow

# ==============================================================================
# Programmatic Engineering Assertions (Zero-Guess Verification)
# ==============================================================================
assert front_shell.is_valid, "FrontShell B-Rep invalid!"
assert back_shell.is_valid, "BackShell B-Rep invalid!"
assert crown_collar.is_valid, "CrownBlocker_C_Collar B-Rep invalid!"

min_screw_to_cavity = (SCREW_X - M2_CBORE_DIA / 2.0) - (WATCH_CAVITY_L / 2.0)
assert min_screw_to_cavity >= 3.5, f"Screw too close to watch cavity: {min_screw_to_cavity:.2f} mm"

bb_f = front_shell.bounding_box()
bb_b = back_shell.bounding_box()
assert abs(bb_f.max.Z - FRONT_Z_H) < 0.05
assert abs(bb_b.min.Z + BACK_Z_H) < 0.05

# Export individual print-ready STLs oriented FLAT on the Bambu Lab build plate!
# NOTE: Always use Pos(...)/Rot(...) (non-mutating copy) so assembly solids stay at their exact Z coordinates!
import os
out_dir = r"C:\Users\marci\TamagoshiAW3\case_3d"
os.makedirs(out_dir, exist_ok=True)

front_print = Rot(180, 0, 0) * front_shell
front_print = Pos(0, 0, -front_print.bounding_box().min.Z) * front_print
export_stl(front_print, os.path.join(out_dir, "01_FrontShell_Cloud_PRINT_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)

back_print = Pos(0, 0, -back_shell.bounding_box().min.Z) * back_shell
export_stl(back_print, os.path.join(out_dir, "02_BackShell_Cloud_PRINT_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)

collar_print = Rot(90, 0, 0) * crown_collar
collar_print = Pos(0, 0, -collar_print.bounding_box().min.Z) * collar_print
export_stl(collar_print, os.path.join(out_dir, "03_CrownBlocker_C_Collar_PRINT_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)

result = Compound(
    label="TamagoshiAW3_38mm_CloudCase",
    children=[front_shell, back_shell, crown_collar],
)
