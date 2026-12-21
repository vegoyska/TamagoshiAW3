from build123d import *
import math
import os

# ==============================================================================
# TamagoshiAW3 - EXACT Concept A: 2-Color Kawaii Cat-Ear Tamagotchi Egg
#   - 100% UNBROKEN smooth egg outer contour (matches reference photo!)
#   - Watch rotated 180 deg from photo (landscapeLeft = -90 deg):
#       * Digital Crown exposed in a sculpted FRONT thumb-scroll window
#         at BOTTOM-RIGHT of screen (ergonomic right-hand thumb scrolling!)
#       * Captive C-Collar behind crown blocks clicking, allows smooth spinning
#       * Side Button covered with parent-only bottom-left pinhole
#       * Speaker/Mic vents cleanly at TOP edge between cat ears
#   - Rear: dead-center Ø 28.8 mm magnetic charger bay + dead-center bottom cable channel
#   - Hardware: 2x M2x10 mm rear-mounted screws (child-safe) + 4x alignment pins
#   - Target Printer: Bambu Lab H2D / AMS (2-color PLA: Pink + Lavender, zero supports)
# ==============================================================================

# --- Watch Cavity (Apple Watch Series 3 38 mm: 38.6 x 33.3 x 11.4 mm) ---
WATCH_CAVITY_L = 39.0          # X-axis (+0.4 mm PLA fit clearance)
WATCH_CAVITY_W = 33.7          # Y-axis (+0.4 mm PLA fit clearance)
WATCH_CAVITY_R = 6.7           # XY corner radius

SCREEN_WIN_L = 34.4            # Generous window framing screen + hint of rose-gold bezel
SCREEN_WIN_W = 28.8
SCREEN_WIN_R = 5.2

# --- Z-Stack (mating split plane at Z = 0.0) ---
FRONT_Z_H = 9.2                # Front shell Z: [0.0 .. +9.2]
FRONT_CAVITY_Z = 6.6           # Front cavity Z: [0.0 .. +6.6], backing wall = 1.2 mm Pink + 1.4 mm Lavender
INLAY_DEPTH = 1.4              # 2-color flush inlay depth (Z: +7.8 .. +9.2 mm = 9 layers @ 0.16)
BACK_Z_H = 8.2                 # Back shell Z: [-8.2 .. 0.0]
BACK_CAVITY_Z = 4.2            # Back cavity Z: [-4.2 .. 0.0], charger surround = 4.0 mm

# --- Unbroken Smooth Egg & Cat-Ear Geometry (matches reference image!) ---
EGG_CX, EGG_CY = 0.0, 0.5
EGG_RX, EGG_RY = 33.0, 36.5    # 66 x 73 mm chunky smooth unbroken egg

FACE_RX, FACE_RY = 25.5, 28.5  # Inner Pastel Lavender oval medallion (51 x 57 mm)

# Right-Side Lanyard Loop (cleanly separated below right cat ear)
LANYARD_X = 33.8
LANYARD_Y = 12.0
LANYARD_OUTER_R = 6.0
LANYARD_INNER_R = 2.6          # 5.2 mm hole, 3.4 mm sturdy PLA ring

# --- Digital Crown at BOTTOM-RIGHT (sculpted FRONT thumb-window inside egg!) ---
CROWN_X = 8.2                  # Bottom-right of watch screen (180 deg rotated from photo)
CROWN_WIN_W = 12.6             # Front thumb-access window width around the 7.2 mm crown
CROWN_WIN_Y_INNER = -WATCH_CAVITY_W / 2.0  # -16.85 mm (watch body edge)
CROWN_WIN_Y_OUTER = -22.8      # Exposes serrated crown wheel + thumb roll room inside unbroken egg!
CROWN_WIN_R = 2.6              # Smooth rounded pill corners on thumb pocket

# Captive Anti-Press C-Collar (blocks inward pushing +Y, allows smooth thumb spinning)
CROWN_COLLAR_THICK_Y = 1.15    # Fits behind crown wheel (-18.00 .. -16.85 mm)
CROWN_STEM_SLOT_W = 4.0        # Clears crown stem (~3.2 mm dia) with zero drag
POCKET_X_W = 16.4
POCKET_Z_BOT = -1.10
POCKET_Z_TOP = 1.10

# --- Side Button Parent-Only Pinhole (BOTTOM-LEFT edge, hidden from child) ---
SIDE_BTN_X = -5.5
PARENT_PINHOLE_DIA = 2.2

# --- Acoustic Speaker & Mic Slots (TOP edge +Y, pointing toward child!) ---
SPEAKER_SLOT_OFFSETS = (-7.5, 0.0, 7.5)
SPEAKER_SLOT_W = 4.6
SPEAKER_SLOT_H = 2.2

# --- Dead-Center Magnetic Charger Puck Bay (Rear) & Dead-Center Cable Exit ---
CHARGER_BAY_DIA = 28.8         # Apple Watch puck (27.9-28.0 mm) + 0.4 mm radial slip-fit
CHARGER_CABLE_X = 0.0          # Dead-center bottom exit (100% symmetrical, matches Concept A Back!)
CHARGER_CABLE_W = 5.8

# --- 2x M2x10 mm Rear-Mounted Child-Safe Screws ---
SCREW_X = 25.5
SCREW_Y = 0.5
M2_CLEARANCE_DIA = 2.3
M2_CBORE_DIA = 4.4
M2_CBORE_DEPTH = 2.8
M2_PILOT_DIA = 1.80
M2_PILOT_DEPTH = 6.2           # Leaves 3.0 mm solid front wall

# --- 4x Integrated Alignment Dowel Pins ---
PIN_COORDS = [(-24.2, 12.5), (24.2, 12.5), (-24.2, -11.5), (24.2, -11.5)]
PIN_DIA = 2.6
PIN_H = 2.4
PIN_HOLE_DIA = 2.95
PIN_HOLE_DEPTH = 2.8


def make_cat_ear_sketch(side: float, scale: float = 1.0):
    """Cute rounded triangular cat ear matching Concept A reference photo."""
    if scale == 1.0:
        pts = [
            (side * 8.0, 26.5),
            (side * 27.5, 17.5),
            (side * 24.5, 47.0),
        ]
        rad = 3.8
    else:
        pts = [
            (side * 14.8, 32.2),
            (side * 24.2, 29.2),
            (side * 22.8, 41.2),
        ]
        rad = 1.6
    with BuildSketch() as sk:
        with BuildLine():
            Polyline(*pts, close=True)
        make_face()
        fillet(sk.vertices(), radius=rad)
    return sk.sketch


def make_egg_outer_sketch():
    """100% UNBROKEN smooth Concept A Cat-Ear Egg + right lanyard loop."""
    with BuildSketch() as sk:
        with Locations((EGG_CX, EGG_CY)):
            Ellipse(EGG_RX, EGG_RY)
        insert(make_cat_ear_sketch(-1.0, 1.0))
        insert(make_cat_ear_sketch(1.0, 1.0))
        with Locations((LANYARD_X, LANYARD_Y)):
            Circle(LANYARD_OUTER_R)
    return sk.sketch


def make_crown_front_window_sketch():
    """Sculpted rounded pill pocket in front bezel exposing bottom-right Digital Crown for right thumb."""
    win_h = abs(CROWN_WIN_Y_OUTER - (CROWN_WIN_Y_INNER + 3.0))
    win_cy = (CROWN_WIN_Y_OUTER + (CROWN_WIN_Y_INNER + 3.0)) / 2.0
    with BuildSketch() as sk:
        with Locations((CROWN_X, win_cy)):
            RectangleRounded(CROWN_WIN_W, win_h, CROWN_WIN_R)
    return sk.sketch


def make_faceplate_inlay_sketch():
    """Inner Pastel Lavender egg medallion framing the watch screen AND bottom-right crown thumb window."""
    with BuildSketch() as sk:
        with Locations((EGG_CX, EGG_CY)):
            Ellipse(FACE_RX, FACE_RY)
        # Subtract watch display window
        RectangleRounded(SCREEN_WIN_L, SCREEN_WIN_W, SCREEN_WIN_R, mode=Mode.SUBTRACT)
        # Subtract bottom-right Digital Crown thumb window (joins smoothly with watch screen opening!)
        insert(make_crown_front_window_sketch(), mode=Mode.SUBTRACT)
    return sk.sketch


# ==============================================================================
# 1. COLOR 2 (LAVENDER) FRONT INLAYS: Medallion + Left/Right Inner Cat Ears
# ==============================================================================
inlay_z0 = FRONT_Z_H - INLAY_DEPTH

with BuildPart() as face_inlay_bp:
    with BuildSketch(Plane.XY.offset(inlay_z0)):
        insert(make_faceplate_inlay_sketch())
    extrude(amount=INLAY_DEPTH)

front_medallion = face_inlay_bp.part
front_medallion.label = "FrontEgg_Faceplate_Lavender"
front_medallion.color = Color(0.76, 0.70, 0.94)  # Pastel Lavender

with BuildPart() as left_ear_bp:
    with BuildSketch(Plane.XY.offset(inlay_z0)):
        insert(make_cat_ear_sketch(-1.0, 0.52))
    extrude(amount=INLAY_DEPTH)
left_ear_inlay = left_ear_bp.part
left_ear_inlay.label = "LeftEar_Inlay_Lavender"
left_ear_inlay.color = Color(0.76, 0.70, 0.94)

with BuildPart() as right_ear_bp:
    with BuildSketch(Plane.XY.offset(inlay_z0)):
        insert(make_cat_ear_sketch(1.0, 0.52))
    extrude(amount=INLAY_DEPTH)
right_ear_inlay = right_ear_bp.part
right_ear_inlay.label = "RightEar_Inlay_Lavender"
right_ear_inlay.color = Color(0.76, 0.70, 0.94)

# ==============================================================================
# 2. COLOR 1 (PINK) FRONT EGG SHELL (Z: 0.0 .. +9.2 mm, 100% UNBROKEN EGG!)
# ==============================================================================
with BuildPart() as front_bp:
    with BuildSketch(Plane.XY):
        insert(make_egg_outer_sketch())
    extrude(amount=FRONT_Z_H)

    # Smooth concave junctions where cat ears and lanyard loop meet egg
    vert_edges = front_bp.edges().filter_by(Axis.Z)
    fillet(vert_edges, radius=1.8)

    # Soft rounded pillowy outer edge on front face (+Z)
    top_edges = front_bp.faces().sort_by(Axis.Z)[-1].edges()
    fillet(top_edges, radius=1.5)

    # Subtract exact footprints of the 3 flush Lavender inlays (zero overlap, true mating!)
    with BuildSketch(Plane.XY.offset(inlay_z0)):
        insert(make_faceplate_inlay_sketch())
    extrude(amount=INLAY_DEPTH + 0.5, mode=Mode.SUBTRACT)

    with BuildSketch(Plane.XY.offset(inlay_z0)):
        insert(make_cat_ear_sketch(-1.0, 0.52))
    extrude(amount=INLAY_DEPTH + 0.5, mode=Mode.SUBTRACT)

    with BuildSketch(Plane.XY.offset(inlay_z0)):
        insert(make_cat_ear_sketch(1.0, 0.52))
    extrude(amount=INLAY_DEPTH + 0.5, mode=Mode.SUBTRACT)

    # Lanyard through-hole
    with BuildSketch(Plane.XY):
        with Locations((LANYARD_X, LANYARD_Y)):
            Circle(LANYARD_INNER_R)
    extrude(amount=FRONT_Z_H, mode=Mode.SUBTRACT)

    # Watch cavity (Z: 0.0 .. +6.6 mm)
    with BuildSketch(Plane.XY):
        RectangleRounded(WATCH_CAVITY_L, WATCH_CAVITY_W, WATCH_CAVITY_R)
    extrude(amount=FRONT_CAVITY_Z, mode=Mode.SUBTRACT)

    # Front display window through Pink backing bezel
    with BuildSketch(Plane.XY):
        RectangleRounded(SCREEN_WIN_L, SCREEN_WIN_W, SCREEN_WIN_R)
    extrude(amount=FRONT_Z_H, mode=Mode.SUBTRACT)

    # Sculpted Front Thumb-Scroll Window for Bottom-Right Digital Crown (all the way from Z=0 to Z=+9.2!)
    with BuildSketch(Plane.XY):
        insert(make_crown_front_window_sketch())
    extrude(amount=FRONT_Z_H, mode=Mode.SUBTRACT)

    # Captive C-Collar retention pocket (flush inner wall at Y = -16.85, outer +0.15 mm clearance)
    with Locations((CROWN_X, CROWN_WIN_Y_INNER - (CROWN_COLLAR_THICK_Y + 0.15) / 2.0, POCKET_Z_TOP / 2.0)):
        Box(POCKET_X_W, CROWN_COLLAR_THICK_Y + 0.15, POCKET_Z_TOP, mode=Mode.SUBTRACT)

    # Bottom-Left Side Button parent-only pinhole (straight in from bottom egg rim)
    with Locations(Pos(SIDE_BTN_X, -(WATCH_CAVITY_W / 2.0 + 12.0), 0.4) * Rot(90, 0, 0)):
        Cylinder(radius=PARENT_PINHOLE_DIA / 2.0, height=28.0, mode=Mode.SUBTRACT)

    # Top acoustic speaker/mic channels (radiate upward between cat ears!)
    for sx in SPEAKER_SLOT_OFFSETS:
        with Locations((sx, WATCH_CAVITY_W / 2.0 + 12.0, SPEAKER_SLOT_H / 4.0)):
            Box(SPEAKER_SLOT_W, 28.0, SPEAKER_SLOT_H / 2.0, mode=Mode.SUBTRACT)

    # 2x M2 self-tapping pilot bores
    for sx in (-SCREW_X, SCREW_X):
        with Locations((sx, SCREW_Y, M2_PILOT_DEPTH / 2.0)):
            Cylinder(radius=M2_PILOT_DIA / 2.0, height=M2_PILOT_DEPTH, mode=Mode.SUBTRACT)

    # 4x integrated alignment dowel pins protruding into -Z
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
front_shell.label = "FrontEgg_Outer_Pink"
front_shell.color = Color(0.98, 0.76, 0.85)  # Pastel Kawaii Pink

# ==============================================================================
# 3. COLOR 1 (PINK) BACK EGG SHELL (Z: -8.2 .. 0.0 mm, UNBROKEN SYMMETRICAL BACK!)
# ==============================================================================
with BuildPart() as back_bp:
    with BuildSketch(Plane.XY):
        insert(make_egg_outer_sketch())
    extrude(amount=-BACK_Z_H)

    # Smooth concave junctions (exact match with FrontEgg silhouette)
    vert_edges = back_bp.edges().filter_by(Axis.Z)
    fillet(vert_edges, radius=1.8)

    # Soft rounded outer edge on rear face (-Z)
    bot_edges = back_bp.faces().sort_by(Axis.Z)[0].edges()
    fillet(bot_edges, radius=1.5)

    # Lanyard through-hole
    with BuildSketch(Plane.XY):
        with Locations((LANYARD_X, LANYARD_Y)):
            Circle(LANYARD_INNER_R)
    extrude(amount=-BACK_Z_H, mode=Mode.SUBTRACT)

    # Lower watch cavity (Z: -4.2 .. 0.0 mm)
    with BuildSketch(Plane.XY):
        RectangleRounded(WATCH_CAVITY_L, WATCH_CAVITY_W, WATCH_CAVITY_R)
    extrude(amount=-BACK_CAVITY_Z, mode=Mode.SUBTRACT)

    # Central Ø 28.8 mm magnetic charger puck bay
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

    # Dead-center vertical magnetic charger cable exit groove (matches Concept A Back View!)
    with Locations((CHARGER_CABLE_X, -24.0, -(BACK_Z_H + 3.4) / 2.0)):
        Box(CHARGER_CABLE_W, 30.0, BACK_Z_H - 3.4, mode=Mode.SUBTRACT)

    # Symmetrical cute decorative embossed dot ring around charger bay (0.5 mm deep)
    for deg in [30, 60, 90, 120, 150, 210, 240, 300, 330]:
        rad = math.radians(deg)
        hx = 21.5 * math.cos(rad)
        hy = 21.5 * math.sin(rad) + 0.5
        if math.hypot(hx - SCREW_X, hy - SCREW_Y) > 5.5 and math.hypot(hx + SCREW_X, hy - SCREW_Y) > 5.5:
            with Locations((hx, hy, -BACK_Z_H + 0.25)):
                Cylinder(radius=1.4, height=0.55, mode=Mode.SUBTRACT)

    # Lower pocket under bottom-right Digital Crown (clears lower half of crown wheel while keeping back SOLID!)
    with BuildSketch(Plane.XY):
        insert(make_crown_front_window_sketch())
    extrude(amount=-3.8, mode=Mode.SUBTRACT)

    # Captive C-Collar retention pocket (Z: -1.10 .. 0.0 mm)
    with Locations((CROWN_X, CROWN_WIN_Y_INNER - (CROWN_COLLAR_THICK_Y + 0.15) / 2.0, POCKET_Z_BOT / 2.0)):
        Box(POCKET_X_W, CROWN_COLLAR_THICK_Y + 0.15, abs(POCKET_Z_BOT), mode=Mode.SUBTRACT)

    # Bottom-Left Side Button parent-only pinhole (matches front shell)
    with Locations(Pos(SIDE_BTN_X, -(WATCH_CAVITY_W / 2.0 + 12.0), 0.4) * Rot(90, 0, 0)):
        Cylinder(radius=PARENT_PINHOLE_DIA / 2.0, height=28.0, mode=Mode.SUBTRACT)

    # Top acoustic speaker/mic channels (lower half)
    for sx in SPEAKER_SLOT_OFFSETS:
        with Locations((sx, WATCH_CAVITY_W / 2.0 + 12.0, -SPEAKER_SLOT_H / 4.0)):
            Box(SPEAKER_SLOT_W, 28.0, SPEAKER_SLOT_H / 2.0, mode=Mode.SUBTRACT)

    # 2x M2 rear-mounted counterbored screw holes
    for sx in (-SCREW_X, SCREW_X):
        with Locations((sx, SCREW_Y, -BACK_Z_H / 2.0)):
            Cylinder(radius=M2_CLEARANCE_DIA / 2.0, height=BACK_Z_H, mode=Mode.SUBTRACT)
        with Locations((sx, SCREW_Y, -BACK_Z_H + M2_CBORE_DEPTH / 2.0)):
            Cylinder(radius=M2_CBORE_DIA / 2.0, height=M2_CBORE_DEPTH, mode=Mode.SUBTRACT)

    # 4x alignment pin receiving pockets
    for px, py in PIN_COORDS:
        with Locations((px, py, -PIN_HOLE_DEPTH / 2.0)):
            Cylinder(radius=PIN_HOLE_DIA / 2.0, height=PIN_HOLE_DEPTH, mode=Mode.SUBTRACT)

back_shell = back_bp.part
back_shell.label = "BackEgg_Pink"
back_shell.color = Color(0.98, 0.76, 0.85)  # Matching Pastel Pink

# ==============================================================================
# 4. CAPTIVE ANTI-PRESS DIGITAL CROWN C-COLLAR (BOTTOM-RIGHT)
# ==============================================================================
with BuildPart() as collar_bp:
    collar_y_center = CROWN_WIN_Y_INNER - CROWN_COLLAR_THICK_Y / 2.0
    # Central plate spanning bottom-right crown opening
    with Locations((CROWN_X, collar_y_center, 0.5)):
        Box(12.2, CROWN_COLLAR_THICK_Y, 7.6)
    # Retention tabs seated flush on Z = POCKET_Z_BOT (-1.10 mm) up to Z = +0.95 mm
    tab_h = 2.05
    with Locations((CROWN_X, collar_y_center, POCKET_Z_BOT + tab_h / 2.0)):
        Box(16.0, CROWN_COLLAR_THICK_Y, tab_h)
    # U/C-slot open downward (-Z) so collar drops cleanly around Digital Crown stem
    with Locations((CROWN_X, collar_y_center, -1.7)):
        Box(CROWN_STEM_SLOT_W, CROWN_COLLAR_THICK_Y + 1.0, 4.6, mode=Mode.SUBTRACT)
    with Locations(Pos(CROWN_X, collar_y_center, 0.6) * Rot(90, 0, 0)):
        Cylinder(radius=CROWN_STEM_SLOT_W / 2.0, height=CROWN_COLLAR_THICK_Y + 1.0, mode=Mode.SUBTRACT)

crown_collar = collar_bp.part
crown_collar.label = "CrownBlocker_C_Collar"
crown_collar.color = Color(0.99, 0.92, 0.62)  # Pastel Cream Yellow

# ==============================================================================
# Engineering Assertions
# ==============================================================================
for p in (front_shell, front_medallion, left_ear_inlay, right_ear_inlay, back_shell, crown_collar):
    assert p.is_valid, f"Invalid B-Rep solid: {p.label}"

# ==============================================================================
# Export Ready-to-Slice Bambu Studio Files (Flat on Build Plate!)
# ==============================================================================
out_dir = r"C:\Users\marci\TamagoshiAW3\case_3d\concept_A_cat_egg_2color"
os.makedirs(out_dir, exist_ok=True)

front_rot = Rot(180, 0, 0)
front_z_shift = -((front_rot * front_shell).bounding_box().min.Z)
front_xform = Pos(0, 0, front_z_shift) * front_rot

front_outer_flat = front_xform * front_shell
front_outer_flat.label = "01A_FrontEgg_Outer_Pink"
front_outer_flat.color = front_shell.color

front_med_flat = front_xform * front_medallion
front_med_flat.label = "01B_FrontEgg_Faceplate_Lavender"
front_med_flat.color = front_medallion.color

left_ear_flat = front_xform * left_ear_inlay
left_ear_flat.label = "01C_LeftEar_Inlay_Lavender"
left_ear_flat.color = left_ear_inlay.color

right_ear_flat = front_xform * right_ear_inlay
right_ear_flat.label = "01D_RightEar_Inlay_Lavender"
right_ear_flat.color = right_ear_inlay.color

front_2color_plate = Compound(
    label="FrontEgg_2Color_PRINT_FLAT",
    children=[front_outer_flat, front_med_flat, left_ear_flat, right_ear_flat],
)
export_step(front_2color_plate, os.path.join(out_dir, "01_FrontEgg_2COLOR_PRINT_FLAT.step"))

export_stl(front_outer_flat, os.path.join(out_dir, "01A_FrontEgg_Outer_Pink_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)
export_stl(front_med_flat, os.path.join(out_dir, "01B_FrontEgg_Faceplate_Lavender_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)
export_stl(left_ear_flat, os.path.join(out_dir, "01C_LeftEar_Inlay_Lavender_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)
export_stl(right_ear_flat, os.path.join(out_dir, "01D_RightEar_Inlay_Lavender_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)

back_flat = Pos(0, 0, -back_shell.bounding_box().min.Z) * back_shell
back_flat.label = "02_BackEgg_Pink"
export_stl(back_flat, os.path.join(out_dir, "02_BackEgg_Pink_PRINT_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)
export_step(back_flat, os.path.join(out_dir, "02_BackEgg_Pink_PRINT_FLAT.step"))

collar_rot = Rot(90, 0, 0) * crown_collar
collar_flat = Pos(0, 0, -collar_rot.bounding_box().min.Z) * collar_rot
collar_flat.label = "03_CrownBlocker_C_Collar"
export_stl(collar_flat, os.path.join(out_dir, "03_CrownBlocker_C_Collar_PRINT_FLAT.stl"), tolerance=0.02, angular_tolerance=0.1)

result = Compound(
    label="TamagoshiAW3_38mm_CatEgg_2Color",
    children=[front_shell, front_medallion, left_ear_inlay, right_ear_inlay, back_shell, crown_collar],
)
