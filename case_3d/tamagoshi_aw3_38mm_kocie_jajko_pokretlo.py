"""Kocie jajko z dolnym pokretlem - Apple Watch Series 3, 38 mm (build123d).

Uklad: X w prawo, Y w strone uszu, Z od plecow do ekranu, (0, 0) = srodek zegarka.
Zegarek jest obrocony o 180 stopni wzgledem pierwszego wydruku: koronka u dolu po prawej.

Pokretlo przenosi obrot, ale nie nacisk: jego kolnierz opiera sie o scianke korpusu
AXIAL_PLAY przed tym, zanim dno kubka mogloby dosiegnac koronki (CROWN_AIR_GAP).
Klik wyzwala juz ok. 0.15 mm ruchu, mniej niz luz osiowy, wiec koronki nie trzyma samo pokretlo,
tylko sprezysty klips C z PETG/PLA. Klips jest krotszy niz gniazdo: przy pierwszym docisnieciu
ustawia sie na koronce, a pozniej ruch osiowy pokretla juz go nie dosiega (CLIP_L). Obrot przenosi
wypust klipsa w szczelinie kubka.

Uzycie: python tamagoshi_aw3_38mm_kocie_jajko_pokretlo.py [katalog_wyjsciowy]
"""
import math
import os
import sys

from build123d import *

# --- Zegarek. APPLE = dane producenta, FOTO = odczyt ze zdjec (sprawdz suwmiarka) ---
WATCH_X, WATCH_Y, WATCH_R = 38.6, 33.3, 6.45   # APPLE (obrys), promien z poprzedniego modelu
WATCH_TOTAL_H = 11.4                           # APPLE, razem z wypukloscia czujnika
CROWN_D = 7.5                                  # FOTO, +/- 0.3
CROWN_PROTRUSION = 2.5                         # FOTO, +/- 0.4
CROWN_X = 7.4                                  # FOTO, +/- 0.3
CROWN_AXIS_H = 4.0                             # ZALOZENIE: os koronki nad plaskim spodem koperty
BUTTON_X, BUTTON_L = -6.1, 10.8                # FOTO

# --- Skorupa ---
FIT = 0.5                      # luz gniazda na calej szerokosci
CAV_X, CAV_Y, CAV_R = WATCH_X + FIT, WATCH_Y + FIT, WATCH_R + FIT / 2
FLOOR = 5.6                    # plaski spod koperty; tyle, by duzy uchwyt nie wystawal pod spod
LIP_Z = FLOOR + WATCH_TOTAL_H + 0.1   # spod ramki nigdy nie siegnie szkla
LIP_T = 1.6
TOP = LIP_Z + LIP_T
SPLIT = FLOOR + 8.0                   # czerwona polka, na ktorej opiera sie niebieska ramka
WIN_X, WIN_Y, WIN_R = 34.0, 28.6, 4.8
EGG_CY = -1.5
EGG_RX, EGG_RY = 31.3, 33.0
BEZ_RX, BEZ_RY, BEZ_TOL = 26.2, 26.5, 0.2
EAR_X, EAR_Y, EAR_H = EGG_RX * 0.60, 24.4, TOP - 1.2

# --- Pokretlo; d = odleglosc od boku koperty (Y = -WATCH_Y/2) na zewnatrz ---
AX_Z = FLOOR + CROWN_AXIS_H
D0 = -WATCH_Y / 2
CUP_OD = 12.4
CUP_MOUTH, CUP_BOTTOM, CUP_END = 0.7, 3.9, 5.2
AXIAL_PLAY = 0.3               # na strone
WALL_IN, WALL_OUT = CUP_END + AXIAL_PLAY, 8.7
KNOB_IN, KNOB_END = WALL_OUT + AXIAL_PLAY, 20.6   # wystaje poza jajko, zeby dalo sie je chwycic
SHAFT_D, KNOB_D = 7.0, 2 * (TOP - AX_Z)   # wierzch uchwytu rowno z wierzchem ramki
CROWN_AIR_GAP = CUP_BOTTOM - CROWN_PROTRUSION
FLOAT = 0.5                    # luz walka na strone: pokretlo ustawia sie do osi koronki
CUP_GAP, KNOB_GAP = 0.65, 0.9  # luz promieniowy kubka i uchwytu
CUP_BORE_R = 5.4               # miejsce na rozchylenie klipsa i mimosrod
CLIP_L = 2.6                   # dlugosc klipsa wzdluz osi
CLIP_CONTACT_R = 3.5           # 3 punkty styku (0, +/-120 st.), wcisk 0.25 mm na promieniu
CLIP_IN_R = 3.85               # wewnetrzny promien ramion
CLIP_LUG_R, CLIP_LUG_W, CLIP_SLOT_W = 6.0, 2.0, 2.4
CLIP_WALLS = (0.6, 0.8, 1.0)   # grubosc ramion: miekki, sredni, twardy

SCREWS = [(-23.0, 3.0), (23.0, 3.0), (-13.0, -21.0), (17.6, -19.0)]
SCREW_HEAD_Z = SPLIT - 6             # M2x10: 6 mm w czerwonym, 4 mm w niebieskim


def egg(rx, ry, z, cy=EGG_CY):
    pts = []
    for i in range(64):
        t = 2 * math.pi * i / 64
        pts.append((rx * math.cos(t) * (1 - 0.075 * math.sin(t)), ry * math.sin(t) + cy))
    with BuildSketch(Plane.XY.offset(z)) as sk:
        with BuildLine():
            Spline(pts, periodic=True)
        make_face()
    return sk.sketch


def ear(s, z, scale):
    cx, cy = s * EAR_X, EAR_Y
    with BuildSketch(Plane.XY.offset(z)) as sk:
        Polygon((cx - 8 * s * scale, cy - 4 * scale), (cx + 1.8 * s * scale, cy + 10.8 * scale),
                (cx + 7.6 * s * scale, cy - 5 * scale), align=None)
        fillet(sk.vertices(), radius=2.4 * scale)
    return sk.sketch


def rrect(w, h, r, z, height):
    return extrude(Plane.XY.offset(z) * RectangleRounded(w, h, r), amount=height)


def box(x0, x1, y0, y1, z0, z1):
    return Pos((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2) * Box(x1 - x0, y1 - y0, z1 - z0)


def rod(r, d0, d1, x=CROWN_X, z=AX_Z):
    """Walec wzdluz osi koronki, od d0 do d1 na zewnatrz od koperty."""
    return Pos(x, D0 - (d0 + d1) / 2, z) * Rot(90, 0, 0) * Cylinder(r, d1 - d0)


def channel(r, d0, d1, ztop):
    """Rowek U otwarty do gory, w ktory pokretlo wklada sie razem z zegarkiem."""
    return rod(r, d0, d1) + box(CROWN_X - r, CROWN_X + r, D0 - d1, D0 - d0, AX_Z, ztop)


def vcyl(x, y, r, z0, z1):
    return Pos(x, y, (z0 + z1) / 2) * Cylinder(r, z1 - z0)


def edges_at(part, z):
    return part.edges().filter_by(lambda e: abs(e.center().Z - z) < 0.02 and abs(e.bounding_box().size.Z) < 0.02)


cup_pocket = channel(CUP_OD / 2 + CUP_GAP, -0.6, WALL_IN, AX_Z + CUP_OD / 2 + FLOAT + 0.3)
shaft_slot = channel(SHAFT_D / 2 + FLOAT, WALL_IN - 0.5, WALL_OUT + 0.5, SPLIT)
knob_slot = box(CROWN_X - KNOB_D / 2 - KNOB_GAP, CROWN_X + KNOB_D / 2 + KNOB_GAP, D0 - 30, D0 - WALL_OUT, -1, TOP + 1)
button_relief = box(BUTTON_X - BUTTON_L / 2 - 1, BUTTON_X + BUTTON_L / 2 + 0.6, D0 - 1.1, D0 + 1, FLOOR + 1, LIP_Z)
sound_trench = box(-7.5, 7.5, CAV_Y / 2 - 1, CAV_Y / 2 + 3.4, FLOOR + 1.4, LIP_Z)

# ===== 1. Korpus czerwony =====
red = extrude(egg(EGG_RX, EGG_RY, 0), amount=TOP)
red = chamfer(edges_at(red, TOP), 1.6)
red = chamfer(edges_at(red, 0), 1.2)
for s in (-1, 1):
    red += extrude(ear(s, 0, 1.0), amount=EAR_H)
loop_x, loop_y = EGG_RX * 0.97, 12.0
red += vcyl(loop_x, loop_y, 4.8, 0, 8.4)          # do samego stolu: druk bez podpor
red -= vcyl(loop_x, loop_y, 2.3, -1, 8.6)
red -= extrude(egg(BEZ_RX + BEZ_TOL, BEZ_RY + BEZ_TOL, SPLIT), amount=10)
red -= rrect(CAV_X, CAV_Y, CAV_R, FLOOR, 20)
red -= vcyl(0, 0, 14.3, -1, FLOOR + 1)                      # ladowarka
red -= box(-2.2, 2.2, 10, 45, -1, FLOOR - 1)                      # kabel wychodzi gora, z dala od pokretla
red -= cup_pocket
red -= shaft_slot
red -= knob_slot
red -= button_relief
red -= sound_trench
# otwor serwisowy w osi nacisku bocznego przycisku (spinacz), od dolnej krawedzi
red -= rod(1.0, 0, 30, x=BUTTON_X, z=AX_Z)
for x, y in SCREWS:
    red -= vcyl(x, y, 1.2, -1, SPLIT + 1)
    red -= vcyl(x, y, 2.2, -1, SCREW_HEAD_Z)
for s in (-1, 1):
    red -= extrude(ear(s, EAR_H - 1.5, 0.58), amount=3)
red.label = "01_korpus_czerwony"

# ===== 2. Ramka niebieska =====
blue = extrude(egg(BEZ_RX, BEZ_RY, SPLIT), amount=TOP - SPLIT)
blue = chamfer(edges_at(blue, TOP), 0.8)
blue -= rrect(CAV_X, CAV_Y, CAV_R, SPLIT - 1, LIP_Z - SPLIT + 1)
blue -= rrect(WIN_X, WIN_Y, WIN_R, SPLIT, 20)
blue = chamfer(edges_at(blue, TOP).filter_by(
    lambda e: abs(e.center().X) < WIN_X / 2 + 0.1 and abs(e.center().Y) < WIN_Y / 2 + 0.1), 0.8)
blue -= cup_pocket
blue -= knob_slot
blue -= button_relief
blue -= sound_trench
for sx in (-5, 0, 5):
    blue -= Pos(sx, CAV_Y / 2 + 2.1, TOP) * extrude(RectangleRounded(3.4, 1.8, 0.85), amount=8, both=True)
for x, y in SCREWS:
    blue -= vcyl(x, y, 0.85, SPLIT - 1, SPLIT + 4.4)
blue.label = "02_ramka_niebieska"

# ===== 3. Pokretlo (jedna bryla) =====
knob = rod(KNOB_D / 2, KNOB_IN, KNOB_END)
knob = chamfer(knob.edges().filter_by(GeomType.CIRCLE).sort_by(Axis.Y)[0], 1.0)
for i in range(24):
    a = math.radians(15 * i)
    knob -= rod(0.75, KNOB_IN - 1, KNOB_END + 1, x=CROWN_X + (KNOB_D / 2 + 0.2) * math.cos(a),
                z=AX_Z + (KNOB_D / 2 + 0.2) * math.sin(a))
knob += rod(SHAFT_D / 2, CUP_END - 0.5, KNOB_IN + 0.5)
knob += rod(CUP_OD / 2, CUP_MOUTH, CUP_END)


# gniazdo klipsa ze szczelina na wypust
knob -= rod(CUP_BORE_R, CUP_MOUTH - 1, CUP_BOTTOM)
knob -= box(CROWN_X, CROWN_X + CUP_OD, D0 - CUP_BOTTOM, D0 - CUP_MOUTH + 1, AX_Z - CLIP_SLOT_W / 2, AX_Z + CLIP_SLOT_W / 2)
knob.label = "03_pokretlo"

# ===== 4. Klipsy PETG/PLA (rozna sztywnosc) =====
CLIP_D1 = CUP_BOTTOM - AXIAL_PLAY - FIT / 2   # polozenie po pierwszym docisnieciu (najgorszy przypadek)
CLIP_D0 = CLIP_D1 - CLIP_L


def make_clip(t):
    def at(radius, deg):
        return radius * math.cos(math.radians(deg)), radius * math.sin(math.radians(deg))
    with BuildSketch() as sk:
        Circle(CLIP_IN_R + t)
        Circle(CLIP_IN_R, mode=Mode.SUBTRACT)
        Polygon((0, 0), at(20, 124), at(20, 180), at(20, 236), align=None, mode=Mode.SUBTRACT)
        for deg in (0, 120, 240):
            with Locations(at(CLIP_CONTACT_R + 0.5, deg)):
                Circle(0.5)
        with Locations(((CLIP_IN_R + 0.2 + CLIP_LUG_R) / 2, 0)):
            Rectangle(CLIP_LUG_R - CLIP_IN_R - 0.2, CLIP_LUG_W)
    return Pos(CROWN_X, D0 - (CLIP_D0 + CLIP_D1) / 2, AX_Z) * Rot(90, 0, 0) * extrude(sk.sketch, amount=CLIP_L / 2, both=True)


clips = {}
for t in CLIP_WALLS:
    clips[t] = make_clip(t)
    clips[t].label = f"04_klips_{t:.1f}"

# ===== 5. Wkladki uszu =====
ears = [extrude(ear(s, EAR_H - 1.45, 0.54), amount=1.45) for s in (-1, 1)]

# ===== Atrapa zegarka do kontroli kolizji =====
crown = rod(CROWN_D / 2, 0.3, CROWN_PROTRUSION)
watch = rrect(WATCH_X, WATCH_Y, WATCH_R, FLOOR, WATCH_TOTAL_H - 1.0) + crown + rod(1.6, -1, 1) \
    + box(BUTTON_X - BUTTON_L / 2, BUTTON_X + BUTTON_L / 2, D0 - 0.4, D0 + 1, AX_Z - 1.5, AX_Z + 1.5)

# Maly wycinek korpusu wokol koronki do proby pasowania przed pelnym drukiem
test_piece = red & box(-5, 24, -40, -8, -1, SPLIT)
test_piece.label = "00_proba_koronki"


def vol(shape):
    return 0.0 if shape is None else sum(s.volume for s in shape.solids()) if hasattr(shape, "solids") else 0.0


def hit(a, b):
    r = a & b
    if r is None:
        return 0.0
    return sum(s.volume for x in (r if isinstance(r, (list, tuple, ShapeList)) else [r]) for s in x.solids())


def grip(t, e_mod, mu, crown_d=CROWN_D):
    """(sila poslizgu [N], naprezenie [MPa]); ramie = zakrzywiony wspornik 120 st. Szacunek, nie pomiar."""
    th, rm = math.radians(120), CLIP_IN_R + t / 2
    defl = 1.5 * max(0.0, crown_d / 2 - CLIP_CONTACT_R)   # klips sam sie centruje na 3 punktach
    force = defl * e_mod * CLIP_L * t ** 3 / 12 / (rm ** 3 * (th / 2 - math.sin(2 * th) / 4))
    return 3 * mu * force, 6 * force * rm / (CLIP_L * t ** 2)


def verify():
    ok = True

    def check(name, cond, info=""):
        nonlocal ok
        ok &= bool(cond)
        print(("OK   " if cond else "BLAD ") + name, info)

    parts = {"korpus": red, "ramka": blue, "pokretlo": knob, "proba": test_piece}
    for n, p in parts.items():
        check(f"{n}: jedna poprawna bryla", p.is_valid and len(p.solids()) == 1, f"V={p.volume:.0f} mm3")
    for n, a, b in (("korpus-ramka", red, blue), ("korpus-pokretlo", red, knob), ("ramka-pokretlo", blue, knob),
                    ("korpus-zegarek", red, watch), ("ramka-zegarek", blue, watch), ("pokretlo-zegarek", knob, watch)):
        v = hit(a, b)
        check(f"brak kolizji {n}", v < 0.01, f"{v:.3f} mm3")
    # kierunek +Y = w strone koronki
    pressed = Pos(0, AXIAL_PLAY + 0.1, 0) * knob
    check("docisniete pokretlo opiera sie o korpus", hit(pressed, red) > 1, f"{hit(pressed, red):.1f} mm3 nakladania")
    seated = Pos(0, AXIAL_PLAY, 0) * knob
    check("przy oparciu nie dotyka zegarka", hit(seated, watch) < 0.01)
    check("zapas do czola koronki >= 0.5 mm", CROWN_AIR_GAP - AXIAL_PLAY >= 0.5, f"{CROWN_AIR_GAP - AXIAL_PLAY:.2f} mm")
    pulled = Pos(0, -AXIAL_PLAY - 0.1, 0) * knob
    check("pokretla nie da sie wyciagnac", hit(pulled, red) > 1, f"{hit(pulled, red):.1f} mm3 nakladania")
    for dx, dz in ((0, -0.45), (0, 0.45), (-0.45, 0), (0.45, 0), (0.3, -0.3), (-0.3, -0.3)):
        m = Pos(dx, 0, dz) * knob
        check(f"plywanie osi x{dx:+.2f} z{dz:+.2f} mm", hit(m, red) + hit(m, blue) < 0.01)
    axis = Axis((CROWN_X, 0, AX_Z), (0, 1, 0))
    check("pelny obrot bez kolizji", all(hit(k, red) + hit(k, blue) < 0.01
                                         for k in (knob.rotate(axis, a) for a in range(5, 95, 10))))
    shifted = Pos(0, -FIT / 2, 0) * watch   # zegarek przesuniety w gniezdzie do pokretla
    check("docisk + zegarek przesuniety: brak styku", hit(seated, shifted) < 0.01)
    long_crown = Pos(0, -FIT / 2, 0) * rod(CROWN_D / 2 + 0.15, 0.3, CROWN_PROTRUSION + 0.4)
    check("jak wyzej, koronka +0.4 mm dluzsza", hit(seated, long_crown) < 0.01)
    check("klips odsprzegniety osiowo: miesci sie miedzy zegarkiem a docisnietym pokretlem", CLIP_D0 >= 0.2, f"{CLIP_D0:.2f} mm zapasu")
    check("dlugosc styku z koronka >= 1.2 mm (tez koronka -0.4 mm)", CROWN_PROTRUSION - 0.4 - CLIP_D0 >= 1.2)
    for t, c in clips.items():
        check(f"klips {t}: jedna bryla, wchodzi w kubek", c.is_valid and len(c.solids()) == 1 and hit(c, knob) < 0.01)
        check(f"klips {t}: mimosrod 0.35 mm bez kolizji", all(hit(Pos(x, 0, z) * c, knob) < 0.01 for x, z in ((.35, 0), (-.35, 0))))
        check(f"klips {t}: wypust przenosi obrot, tez przy mimosrodzie", all(
            hit((Pos(x, 0, 0) * c).rotate(axis, a), knob) > 0.02 for x in (0, -0.35) for a in (-10, 10)))
        room = CUP_BORE_R - (CLIP_IN_R + t) - 1.5 * (CROWN_D / 2 + 0.15 - CLIP_CONTACT_R)
        check(f"klips {t}: ramie nie opiera sie o kubek przy koronce 7.8 mm", room >= -0.06, f"{room:.2f} mm")
        for name, e in (("PETG", 1700), ("PLA", 2600)):
            print(f"     klips {t} {name}: koronka 7.2/7.5/7.8 mm -> poslizg",
                  " / ".join(f"{grip(t, e, 0.25, d)[0]:.2f}" for d in (7.2, 7.5, 7.8)), "N, naprezenie",
                  " / ".join(f"{grip(t, e, 0.25, d)[1]:.0f}" for d in (7.2, 7.5, 7.8)), "MPa")
    check("ramka powyzej pelnej grubosci zegarka", LIP_Z >= FLOOR + WATCH_TOTAL_H, f"{LIP_Z - FLOOR:.1f} mm")
    # montaz od gory: pokretlo z zegarkiem wsuwane wzdluz Z do korpusu
    kb = knob.bounding_box()
    check("uchwyt rowno z wierzchem ramki", abs(kb.max.Z - TOP) < 0.05, f"{kb.max.Z:.2f} / {TOP:.2f} mm")
    check("uchwyt nie wystaje pod spod, tez opuszczony", kb.min.Z - FLOAT > -0.02, f"{kb.min.Z:.2f} mm nad stolem")
    check("montaz od gory", all(hit(Pos(0, 0, h) * knob, red) < 0.01 for h in (2, 4, 6, 9, 12)))
    return ok


def export(out):
    os.makedirs(out, exist_ok=True)

    def save(shape, name):
        bb = shape.bounding_box()
        flat = Pos(-bb.center().X, -bb.center().Y, -bb.min.Z) * shape
        assert export_stl(flat, os.path.join(out, name + ".stl"), tolerance=0.02, angular_tolerance=0.1)
        print("STL", name, [round(v, 1) for v in flat.bounding_box().size])

    save(test_piece, "00_PROBA_wycinek_korpusu")
    save(red, "01_korpus_czerwony")
    save(Rot(180, 0, 0) * blue, "02_ramka_niebieska")
    save(Rot(90, 0, 0) * knob if (Rot(90, 0, 0) * knob).faces().sort_by(Axis.Z)[0].area > 60
         else Rot(-90, 0, 0) * knob, "03_pokretlo")
    for t, c in clips.items():
        save(Rot(90, 0, 0) * c, f"04_klips_{t:.1f}mm")
    save(ears[0], "05_ucho_lewe_niebieskie")
    save(ears[1], "05_ucho_prawe_niebieskie")
    export_step(Compound(children=[red, blue, knob, clips[0.8], *ears]), os.path.join(out, "zlozenie.step"))


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    good = verify()
    export(sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "kocie_jajko_pokretlo_v4"))
    sys.exit(0 if good else 1)
