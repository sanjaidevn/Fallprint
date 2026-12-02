"""Generate bespoke architectural TTF fonts (FallprintDisplay, FallprintUI) and 5x7 bitmap pixel_font."""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont
from fontTools.fontBuilder import FontBuilder
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import newTable
from fontTools.ttLib.tables._k_e_r_n import KernTable_format_0

ROOT = Path(__file__).resolve().parents[1]
FONTS_DIR = ROOT / "art" / "fonts"
FONTS_DIR.mkdir(parents=True, exist_ok=True)


def _signed_area(pts):
    area = 0.0
    n = len(pts)
    for i in range(n):
        x1, y1 = pts[i]
        x2, y2 = pts[(i + 1) % n]
        area += x1 * y2 - x2 * y1
    return area * 0.5


def _ensure_winding(pts, clockwise=True):
    # TrueType outer contours must be clockwise (signed area < 0 in y-up coords);
    # holes must be counter-clockwise (signed area > 0).
    a = _signed_area(pts)
    if clockwise and a > 0:
        return list(reversed(pts))
    if not clockwise and a < 0:
        return list(reversed(pts))
    return list(pts)


def _rect(x0, y0, x1, y1, cw=True):
    pts = [(x0, y0), (x0, y1), (x1, y1), (x1, y0)]
    return _ensure_winding(pts, cw)


def _chamfer_rect(x0, y0, x1, y1, c_bl=0, c_tl=0, c_tr=0, c_br=0, cw=True):
    pts = []
    if c_bl > 0:
        pts.extend([(x0 + c_bl, y0), (x0, y0 + c_bl)])
    else:
        pts.append((x0, y0))
    if c_tl > 0:
        pts.extend([(x0, y1 - c_tl), (x0 + c_tl, y1)])
    else:
        pts.append((x0, y1))
    if c_tr > 0:
        pts.extend([(x1 - c_tr, y1), (x1, y1 - c_tr)])
    else:
        pts.append((x1, y1))
    if c_br > 0:
        pts.extend([(x1, y0 + c_br), (x1 - c_br, y0)])
    else:
        pts.append((x1, y0))
    # Deduplicate consecutive points
    out = []
    for p in pts:
        rp = (int(round(p[0])), int(round(p[1])))
        if not out or out[-1] != rp:
            out.append(rp)
    if len(out) > 1 and out[0] == out[-1]:
        out.pop()
    return _ensure_winding(out, cw)


def _poly(pts, cw=True):
    out = []
    for p in pts:
        rp = (int(round(p[0])), int(round(p[1])))
        if not out or out[-1] != rp:
            out.append(rp)
    if len(out) > 1 and out[0] == out[-1]:
        out.pop()
    return _ensure_winding(out, cw)


def _build_glyphs(display=False):
    # Metrics in 1000 UPM (y-up)
    CAP = 720 if display else 700
    XH = 530 if display else 515
    DESC = -180
    ASC = 750 if display else 740
    S = 122 if display else 76        # vertical stem thickness
    H = 108 if display else 70        # horizontal bar thickness
    SB = 56 if display else 62        # standard sidebearing
    C = 80 if display else 60         # outer chamfer
    IC = 40 if display else 32        # inner chamfer

    glyphs = {}  # char -> (advance, [contours])

    def add(ch, adv, contours):
        glyphs[ch] = (int(adv), contours)

    # Space & non-breaking space
    add(" ", 300 if display else 270, [])
    add("\u00a0", 300 if display else 270, [])

    def box_o(w, top=CAP, bot=0, c=C, ic=IC, s=S, h=H):
        outer = _chamfer_rect(SB, bot, SB + w, top, c, c, c, c, True)
        inner = _chamfer_rect(SB + s, bot + h, SB + w - s, top - h, ic, ic, ic, ic, False)
        return [outer, inner]

    # ---- UPPERCASE A-Z ----
    # A
    w = 560 if display else 520
    cx = SB + w // 2
    add("A", w + SB * 2, [
        _poly([(SB, 0), (SB + 115, CAP), (SB + w - 115, CAP), (SB + w, 0),
               (SB + w - S, 0), (SB + w - S - 36, 200), (SB + S + 36, 200), (SB + S, 0)], True),
        _poly([(SB + S + 50, 200 + H), (cx - 48, CAP - H), (cx + 48, CAP - H), (SB + w - S - 50, 200 + H)], False),
    ])
    # B
    w = 540 if display else 490
    mid = int(CAP * 0.52)
    b_out = _poly([
        (SB, 0), (SB, CAP), (SB + w - C - 20, CAP), (SB + w - 20, CAP - C),
        (SB + w - 20, mid + 35), (SB + w - 62, mid), (SB + w, mid - 38),
        (SB + w, C), (SB + w - C, 0)
    ], True)
    b_top = _chamfer_rect(SB + S, mid + H // 2, SB + w - 20 - S, CAP - H, 0, 0, IC, IC, False)
    b_bot = _chamfer_rect(SB + S, H, SB + w - S, mid - H // 2, 0, 0, IC, IC, False)
    add("B", w + SB * 2, [b_out, b_top, b_bot])
    # C
    w = 520 if display else 480
    gap = 195
    add("C", w + SB * 2, [_poly([
        (SB + C, 0), (SB, C), (SB, CAP - C), (SB + C, CAP),
        (SB + w - C, CAP), (SB + w, CAP - C), (SB + w, CAP - gap),
        (SB + w - S, CAP - gap), (SB + w - S, CAP - H - 15), (SB + w - S - IC, CAP - H),
        (SB + S + IC, CAP - H), (SB + S, CAP - H - IC),
        (SB + S, H + IC), (SB + S + IC, H),
        (SB + w - S - IC, H), (SB + w - S, H + 15), (SB + w - S, gap),
        (SB + w, gap), (SB + w, C), (SB + w - C, 0)
    ], True)])
    # D
    w = 540 if display else 500
    d_c = C + 45
    d_ic = IC + 28
    add("D", w + SB * 2, [
        _chamfer_rect(SB, 0, SB + w, CAP, 0, 0, d_c, d_c, True),
        _chamfer_rect(SB + S, H, SB + w - S, CAP - H, 0, 0, d_ic, d_ic, False),
    ])
    # E
    w = 480 if display else 440
    mid = int(CAP * 0.52)
    add("E", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + w, CAP), (SB + w, CAP - H),
        (SB + S, CAP - H), (SB + S, mid + H // 2), (SB + w - 45, mid + H // 2),
        (SB + w - 45, mid - H // 2), (SB + S, mid - H // 2), (SB + S, H),
        (SB + w, H), (SB + w, 0)
    ], True)])
    # F
    w = 460 if display else 420
    mid = int(CAP * 0.50)
    add("F", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + w, CAP), (SB + w, CAP - H),
        (SB + S, CAP - H), (SB + S, mid + H // 2), (SB + w - 50, mid + H // 2),
        (SB + w - 50, mid - H // 2), (SB + S, mid - H // 2), (SB + S, 0)
    ], True)])
    # G
    w = 550 if display else 500
    add("G", w + SB * 2, [_poly([
        (SB + C, 0), (SB, C), (SB, CAP - C), (SB + C, CAP),
        (SB + w - C, CAP), (SB + w, CAP - C), (SB + w, CAP - 190),
        (SB + w - S, CAP - 190), (SB + w - S, CAP - H - 15), (SB + w - S - IC, CAP - H),
        (SB + S + IC, CAP - H), (SB + S, CAP - H - IC),
        (SB + S, H + IC), (SB + S + IC, H),
        (SB + w - S - IC, H), (SB + w - S, H + IC), (SB + w - S, int(CAP * 0.40)),
        (SB + w // 2 + 10, int(CAP * 0.40)), (SB + w // 2 + 10, int(CAP * 0.40) + H),
        (SB + w, int(CAP * 0.40) + H), (SB + w, C), (SB + w - C, 0)
    ], True)])
    # H
    w = 540 if display else 490
    mid = int(CAP * 0.52)
    add("H", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + S, CAP), (SB + S, mid + H // 2),
        (SB + w - S, mid + H // 2), (SB + w - S, CAP), (SB + w, CAP), (SB + w, 0),
        (SB + w - S, 0), (SB + w - S, mid - H // 2), (SB + S, mid - H // 2), (SB + S, 0)
    ], True)])
    # I
    w = 290 if display else 230
    if display:
        add("I", w + SB * 2, [_poly([
            (SB, 0), (SB, H), (SB + (w - S) // 2, H), (SB + (w - S) // 2, CAP - H),
            (SB, CAP - H), (SB, CAP), (SB + w, CAP), (SB + w, CAP - H),
            (SB + (w + S) // 2, CAP - H), (SB + (w + S) // 2, H), (SB + w, H), (SB + w, 0)
        ], True)])
    else:
        add("I", S + SB * 2, [_rect(SB, 0, SB + S, CAP)])
    # J
    w = 440 if display else 390
    add("J", w + SB * 2, [_poly([
        (SB + C, 0), (SB, C), (SB, 195), (SB + S, 195), (SB + S, H + IC),
        (SB + S + IC, H), (SB + w - S - IC, H), (SB + w - S, H + IC),
        (SB + w - S, CAP), (SB + w, CAP), (SB + w, C), (SB + w - C, 0)
    ], True)])
    # K
    w = 530 if display else 480
    mid = int(CAP * 0.48)
    add("K", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + S, CAP), (SB + S, mid + 52),
        (SB + w - S - 10, CAP), (SB + w, CAP), (SB + S + 115, mid + 10),
        (SB + w, 0), (SB + w - S - 16, 0), (SB + S + 45, mid - 55),
        (SB + S, mid - 85), (SB + S, 0)
    ], True)])
    # L
    w = 450 if display else 410
    add("L", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + S, CAP), (SB + S, H), (SB + w, H), (SB + w, 0)
    ], True)])
    # M
    w = 660 if display else 610
    cx = SB + w // 2
    add("M", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + S + 25, CAP), (cx, 250), (SB + w - S - 25, CAP),
        (SB + w, CAP), (SB + w, 0), (SB + w - S, 0), (SB + w - S, CAP - 190),
        (cx + S // 2 - 5, 110), (cx - S // 2 + 5, 110), (SB + S, CAP - 190), (SB + S, 0)
    ], True)])
    # N
    w = 560 if display else 510
    add("N", w + SB * 2, [_poly([
        (SB, 0), (SB, CAP), (SB + S + 18, CAP), (SB + w - S, 185),
        (SB + w - S, CAP), (SB + w, CAP), (SB + w, 0), (SB + w - S - 18, 0),
        (SB + S, CAP - 185), (SB + S, 0)
    ], True)])
    # O
    w = 560 if display else 510
    add("O", w + SB * 2, box_o(w))
    # P
    w = 510 if display else 460
    mid = int(CAP * 0.44)
    add("P", w + SB * 2, [
        _poly([(SB, 0), (SB, CAP), (SB + w - C, CAP), (SB + w, CAP - C),
               (SB + w, mid + C), (SB + w - C, mid), (SB + S, mid), (SB + S, 0)], True),
        _chamfer_rect(SB + S, mid + H, SB + w - S, CAP - H, 0, 0, IC, IC, False),
    ])
    # Q
    w = 560 if display else 510
    add("Q", w + SB * 2, [
        _chamfer_rect(SB, 0, SB + w, CAP, C, C, C, C, True),
        _chamfer_rect(SB + S, H, SB + w - S, CAP - H, IC, IC, IC, IC, False),
        _poly([(SB + w - 165, 145), (SB + w - 70, 145), (SB + w + 25, -80), (SB + w - 65, -80)], True),
    ])
    # R
    w = 530 if display else 490
    mid = int(CAP * 0.45)
    add("R", w + SB * 2, [
        _poly([(SB, 0), (SB, CAP), (SB + w - C, CAP), (SB + w, CAP - C),
               (SB + w, mid + C), (SB + w - C, mid), (SB + w - 90, mid),
               (SB + w + 8, 0), (SB + w - S - 12, 0), (SB + w - 185, mid),
               (SB + S, mid), (SB + S, 0)], True),
        _chamfer_rect(SB + S, mid + H, SB + w - S, CAP - H, 0, 0, IC, IC, False),
    ])
    # S
    w = 510 if display else 460
    mid = int(CAP * 0.51)
    add("S", w + SB * 2, [_poly([
        (SB + C, 0), (SB, C), (SB, 190), (SB + S, 190), (SB + S, H + IC), (SB + S + IC, H),
        (SB + w - S - IC, H), (SB + w - S, H + IC), (SB + w - S, mid - H // 2 - IC),
        (SB + w - S - IC, mid - H // 2), (SB + C, mid - H // 2), (SB, mid - H // 2 + C),
        (SB, CAP - C), (SB + C, CAP), (SB + w - C, CAP), (SB + w, CAP - C),
        (SB + w, CAP - 190), (SB + w - S, CAP - 190), (SB + w - S, CAP - H - IC),
        (SB + w - S - IC, CAP - H), (SB + S + IC, CAP - H), (SB + S, CAP - H - IC),
        (SB + S, mid + H // 2 + IC), (SB + S + IC, mid + H // 2),
        (SB + w - C, mid + H // 2), (SB + w, mid + H // 2 - C),
        (SB + w, C), (SB + w - C, 0)
    ], True)])
    # T
    w = 520 if display else 470
    cx = SB + w // 2
    add("T", w + SB * 2, [_poly([
        (cx - S // 2, 0), (cx - S // 2, CAP - H), (SB, CAP - H), (SB, CAP),
        (SB + w, CAP), (SB + w, CAP - H), (cx + S // 2, CAP - H), (cx + S // 2, 0)
    ], True)])
    # U
    w = 540 if display else 490
    add("U", w + SB * 2, [_poly([
        (SB + C, 0), (SB, C), (SB, CAP), (SB + S, CAP), (SB + S, H + IC),
        (SB + S + IC, H), (SB + w - S - IC, H), (SB + w - S, H + IC),
        (SB + w - S, CAP), (SB + w, CAP), (SB + w, C), (SB + w - C, 0)
    ], True)])
    # V
    w = 540 if display else 490
    cx = SB + w // 2
    add("V", w + SB * 2, [_poly([
        (cx - 56, 0), (SB, CAP), (SB + S + 10, CAP), (cx, 185),
        (SB + w - S - 10, CAP), (SB + w, CAP), (cx + 56, 0)
    ], True)])
    # W
    w = 720 if display else 660
    q1 = SB + int(w * 0.27)
    cx = SB + w // 2
    q3 = SB + int(w * 0.73)
    add("W", w + SB * 2, [_poly([
        (q1 - 45, 0), (SB, CAP), (SB + S, CAP), (q1, 195),
        (cx - 42, CAP), (cx + 42, CAP), (q3, 195),
        (SB + w - S, CAP), (SB + w, CAP), (q3 + 45, 0), (q3 - 45, 0),
        (cx, CAP - 190), (q1 + 45, 0)
    ], True)])
    # X
    w = 530 if display else 480
    cx = SB + w // 2
    cy = CAP // 2
    add("X", w + SB * 2, [_poly([
        (SB, 0), (cx - 64, cy), (SB, CAP), (SB + S + 18, CAP), (cx, cy + 72),
        (SB + w - S - 18, CAP), (SB + w, CAP), (cx + 64, cy),
        (SB + w, 0), (SB + w - S - 18, 0), (cx, cy - 72), (SB + S + 18, 0)
    ], True)])
    # Y
    w = 530 if display else 480
    cx = SB + w // 2
    ym = int(CAP * 0.44)
    add("Y", w + SB * 2, [_poly([
        (cx - S // 2, 0), (cx - S // 2, ym), (SB, CAP), (SB + S + 18, CAP),
        (cx, ym + 95), (SB + w - S - 18, CAP), (SB + w, CAP),
        (cx + S // 2, ym), (cx + S // 2, 0)
    ], True)])
    # Z
    w = 500 if display else 450
    add("Z", w + SB * 2, [_poly([
        (SB, 0), (SB, H + 20), (SB + w - S - 36, CAP - H), (SB, CAP - H), (SB, CAP),
        (SB + w, CAP), (SB + w, CAP - H - 20), (SB + S + 36, H), (SB + w, H), (SB + w, 0)
    ], True)])

    # ---- LOWERCASE a-z ----
    lc_c = int(C * 0.78)
    lc_ic = int(IC * 0.78)
    # a
    w = 450 if display else 435
    bar_y = int(XH * 0.56)
    add("a", w + SB * 2, [
        _poly([(SB + lc_c, 0), (SB, lc_c), (SB, bar_y - lc_c), (SB + lc_c, bar_y),
               (SB + w - S, bar_y), (SB + w - S, XH - H), (SB + 38, XH - H),
               (SB + 38, XH), (SB + w - lc_c, XH), (SB + w, XH - lc_c),
               (SB + w, 0), (SB + w - S, 0)], True),
        _chamfer_rect(SB + S, H, SB + w - S, bar_y - H + 10, lc_ic, lc_ic, 0, 0, False),
    ])
    # b
    w = 460 if display else 425
    add("b", w + SB * 2, [
        _chamfer_rect(SB, 0, SB + w, ASC, 0, 0, 0, lc_c, True) if False else
        _poly([(SB, 0), (SB, ASC), (SB + S, ASC), (SB + S, XH),
               (SB + w - lc_c, XH), (SB + w, XH - lc_c), (SB + w, lc_c), (SB + w - lc_c, 0)], True),
        _chamfer_rect(SB + S, H, SB + w - S, XH - H, 0, 0, lc_ic, lc_ic, False),
    ])
    # c
    w = 430 if display else 390
    gap_lc = 148
    add("c", w + SB * 2, [_poly([
        (SB + lc_c, 0), (SB, lc_c), (SB, XH - lc_c), (SB + lc_c, XH),
        (SB + w - lc_c, XH), (SB + w, XH - lc_c), (SB + w, XH - gap_lc),
        (SB + w - S, XH - gap_lc), (SB + w - S, XH - H - 8), (SB + w - S - lc_ic, XH - H),
        (SB + S + lc_ic, XH - H), (SB + S, XH - H - lc_ic),
        (SB + S, H + lc_ic), (SB + S + lc_ic, H),
        (SB + w - S - lc_ic, H), (SB + w - S, H + 8), (SB + w - S, gap_lc),
        (SB + w, gap_lc), (SB + w, lc_c), (SB + w - lc_c, 0)
    ], True)])
    # d
    w = 460 if display else 425
    add("d", w + SB * 2, [
        _poly([(SB + lc_c, 0), (SB, lc_c), (SB, XH - lc_c), (SB + lc_c, XH),
               (SB + w - S, XH), (SB + w - S, ASC), (SB + w, ASC), (SB + w, 0)], True),
        _chamfer_rect(SB + S, H, SB + w - S, XH - H, lc_ic, lc_ic, 0, 0, False),
    ])
    # e
    w = 450 if display else 415
    eb = int(XH * 0.48)
    add("e", w + SB * 2, [
        _poly([(SB + lc_c, 0), (SB, lc_c), (SB, XH - lc_c), (SB + lc_c, XH),
               (SB + w - lc_c, XH), (SB + w, XH - lc_c), (SB + w, eb - H // 2),
               (SB + S, eb - H // 2), (SB + S, H + lc_ic), (SB + S + lc_ic, H),
               (SB + w - 25, H), (SB + w - 25, 0)], True),
        _chamfer_rect(SB + S, eb + H // 2, SB + w - S, XH - H, 0, lc_ic, lc_ic, 0, False),
    ])
    # f
    w = 340 if display else 295
    add("f", w + SB * 2, [_poly([
        (SB + 65, 0), (SB + 65, XH - H), (SB, XH - H), (SB, XH), (SB + 65, XH),
        (SB + 65, ASC - lc_c), (SB + 65 + lc_c, ASC), (SB + w, ASC), (SB + w, ASC - H),
        (SB + 65 + S, ASC - H), (SB + 65 + S, XH), (SB + w - 15, XH),
        (SB + w - 15, XH - H), (SB + 65 + S, XH - H), (SB + 65 + S, 0)
    ], True)])
    # g
    w = 460 if display else 425
    add("g", w + SB * 2, [
        _poly([(SB + lc_c, DESC), (SB, DESC + lc_c), (SB, DESC + 130), (SB + S, DESC + 130),
               (SB + S, DESC + H + lc_ic), (SB + S + lc_ic, DESC + H), (SB + w - S - lc_ic, DESC + H),
               (SB + w - S, DESC + H + lc_ic), (SB + w - S, 0), (SB + lc_c, 0), (SB, lc_c),
               (SB, XH - lc_c), (SB + lc_c, XH), (SB + w, XH), (SB + w, DESC + lc_c),
               (SB + w - lc_c, DESC)], True),
        _chamfer_rect(SB + S, H, SB + w - S, XH - H, lc_ic, lc_ic, 0, 0, False),
    ])
    # h
    w = 460 if display else 425
    add("h", w + SB * 2, [_poly([
        (SB, 0), (SB, ASC), (SB + S, ASC), (SB + S, XH), (SB + w - lc_c, XH),
        (SB + w, XH - lc_c), (SB + w, 0), (SB + w - S, 0), (SB + w - S, XH - H - lc_ic),
        (SB + w - S - lc_ic, XH - H), (SB + S, XH - H), (SB + S, 0)
    ], True)])
    # i
    iw = S
    add("i", iw + SB * 2, [
        _rect(SB, 0, SB + S, XH),
        _rect(SB, XH + 85, SB + S, XH + 85 + S + 6),
    ])
    # j
    w = 300 if display else 255
    add("j", w + SB * 2, [
        _poly([(SB, DESC), (SB, DESC + H), (SB + w - S, DESC + H), (SB + w - S, XH),
               (SB + w, XH), (SB + w, DESC + lc_c), (SB + w - lc_c, DESC)], True),
        _rect(SB + w - S, XH + 85, SB + w, XH + 85 + S + 6),
    ])
    # k
    w = 450 if display else 425
    km = int(XH * 0.48)
    add("k", w + SB * 2, [_poly([
        (SB, 0), (SB, ASC), (SB + S, ASC), (SB + S, km + 24),
        (SB + w - S - 10, XH), (SB + w, XH), (SB + S + 84, km + 6),
        (SB + w, 0), (SB + w - S - 14, 0), (SB + S + 28, km - 36),
        (SB + S, km - 56), (SB + S, 0)
    ], True)])
    # l
    add("l", S + SB * 2, [_rect(SB, 0, SB + S, ASC)])
    # m
    w = 650 if display else 610
    ms = int(S * 0.90)
    mx = SB + (w - ms) // 2
    add("m", w + SB * 2, [_poly([
        (SB, 0), (SB, XH), (SB + w - lc_c, XH), (SB + w, XH - lc_c), (SB + w, 0),
        (SB + w - ms, 0), (SB + w - ms, XH - H - 18), (SB + w - ms - 18, XH - H),
        (mx + ms, XH - H), (mx + ms, 0), (mx, 0), (mx, XH - H),
        (SB + ms, XH - H), (SB + ms, 0)
    ], True)])
    # n
    w = 460 if display else 425
    add("n", w + SB * 2, [_poly([
        (SB, 0), (SB, XH), (SB + w - lc_c, XH), (SB + w, XH - lc_c), (SB + w, 0),
        (SB + w - S, 0), (SB + w - S, XH - H - lc_ic), (SB + w - S - lc_ic, XH - H),
        (SB + S, XH - H), (SB + S, 0)
    ], True)])
    # o
    w = 460 if display else 425
    add("o", w + SB * 2, box_o(w, top=XH, bot=0, c=lc_c, ic=lc_ic))
    # p
    w = 460 if display else 425
    add("p", w + SB * 2, [
        _poly([(SB, DESC), (SB, XH), (SB + w - lc_c, XH), (SB + w, XH - lc_c),
               (SB + w, lc_c), (SB + w - lc_c, 0), (SB + S, 0), (SB + S, DESC)], True),
        _chamfer_rect(SB + S, H, SB + w - S, XH - H, 0, 0, lc_ic, lc_ic, False),
    ])
    # q
    w = 460 if display else 425
    add("q", w + SB * 2, [
        _poly([(SB + lc_c, 0), (SB, lc_c), (SB, XH - lc_c), (SB + lc_c, XH),
               (SB + w, XH), (SB + w, DESC), (SB + w - S, DESC), (SB + w - S, 0)], True),
        _chamfer_rect(SB + S, H, SB + w - S, XH - H, lc_ic, lc_ic, 0, 0, False),
    ])
    # r
    w = 340 if display else 305
    add("r", w + SB * 2, [_poly([
        (SB, 0), (SB, XH), (SB + w - lc_c, XH), (SB + w, XH - lc_c),
        (SB + w, XH - 165), (SB + w - S, XH - 165), (SB + w - S, XH - H - 10),
        (SB + w - S - 10, XH - H), (SB + S, XH - H), (SB + S, 0)
    ], True)])
    # s
    w = 420 if display else 385
    sm = int(XH * 0.51)
    add("s", w + SB * 2, [_poly([
        (SB + lc_c, 0), (SB, lc_c), (SB, 145), (SB + S, 145), (SB + S, H + 14),
        (SB + S + 14, H), (SB + w - S - 14, H), (SB + w - S, H + 14),
        (SB + w - S, sm - H // 2 - 12), (SB + w - S - 12, sm - H // 2),
        (SB + lc_c, sm - H // 2), (SB, sm - H // 2 + lc_c),
        (SB, XH - lc_c), (SB + lc_c, XH), (SB + w - lc_c, XH), (SB + w, XH - lc_c),
        (SB + w, XH - 140), (SB + w - S, XH - 140), (SB + w - S, XH - H - 14),
        (SB + w - S - 14, XH - H), (SB + S + 14, XH - H), (SB + S, XH - H - 14),
        (SB + S, sm + H // 2 + 12), (SB + S + 12, sm + H // 2),
        (SB + w - lc_c, sm + H // 2), (SB + w, sm + H // 2 - lc_c),
        (SB + w, lc_c), (SB + w - lc_c, 0)
    ], True)])
    # t
    w = 340 if display else 305
    add("t", w + SB * 2, [_poly([
        (SB + 65 + lc_c, 0), (SB + 65, lc_c), (SB + 65, XH - H), (SB, XH - H),
        (SB, XH), (SB + 65, XH), (SB + 65, ASC - 35), (SB + 65 + S, ASC - 35),
        (SB + 65 + S, XH), (SB + w - 20, XH), (SB + w - 20, XH - H),
        (SB + 65 + S, XH - H), (SB + 65 + S, H), (SB + w, H), (SB + w, 0)
    ], True)])
    # u
    w = 460 if display else 425
    add("u", w + SB * 2, [_poly([
        (SB + lc_c, 0), (SB, lc_c), (SB, XH), (SB + S, XH), (SB + S, H + lc_ic),
        (SB + S + lc_ic, H), (SB + w - S - lc_ic, H), (SB + w - S, H + lc_ic),
        (SB + w - S, XH), (SB + w, XH), (SB + w, 0)
    ], True)])
    # v
    w = 450 if display else 415
    cx = SB + w // 2
    add("v", w + SB * 2, [_poly([
        (cx - 48, 0), (SB, XH), (SB + S + 8, XH), (cx, 130),
        (SB + w - S - 8, XH), (SB + w, XH), (cx + 48, 0)
    ], True)])
    # w
    w = 620 if display else 575
    q1 = SB + int(w * 0.27)
    cx = SB + w // 2
    q3 = SB + int(w * 0.73)
    add("w", w + SB * 2, [_poly([
        (q1 - 40, 0), (SB, XH), (SB + S, XH), (q1, 145),
        (cx - 38, XH), (cx + 38, XH), (q3, 145),
        (SB + w - S, XH), (SB + w, XH), (q3 + 40, 0), (q3 - 40, 0),
        (cx, XH - 140), (q1 + 40, 0)
    ], True)])
    # x
    w = 440 if display else 400
    cx = SB + w // 2
    cy = XH // 2
    add("x", w + SB * 2, [_poly([
        (SB, 0), (cx - 54, cy), (SB, XH), (SB + S + 14, XH), (cx, cy + 56),
        (SB + w - S - 14, XH), (SB + w, XH), (cx + 54, cy),
        (SB + w, 0), (SB + w - S - 14, 0), (cx, cy - 56), (SB + S + 14, 0)
    ], True)])
    # y
    w = 460 if display else 420
    add("y", w + SB * 2, [_poly([
        (SB + 35, DESC), (SB + 35, DESC + H), (SB + w - S - 18, DESC + H),
        (SB + w - S, 0), (SB + lc_c, 0), (SB, lc_c), (SB, XH), (SB + S, XH),
        (SB + S, H + lc_ic), (SB + S + lc_ic, H), (SB + w - S, H), (SB + w - S, XH),
        (SB + w, XH), (SB + w, DESC + lc_c), (SB + w - lc_c, DESC)
    ], True)])
    # z
    w = 420 if display else 385
    add("z", w + SB * 2, [_poly([
        (SB, 0), (SB, H + 15), (SB + w - S - 30, XH - H), (SB, XH - H), (SB, XH),
        (SB + w, XH), (SB + w, XH - H - 15), (SB + S + 30, H), (SB + w, H), (SB + w, 0)
    ], True)])

    # ---- DIGITS 0-9 (tabular width for crisp HUD counters/timers) ----
    dw = 500 if display else 460
    dadv = dw + SB * 2
    # 0 (with architectural slash dot or crisp octagonal counter)
    add("0", dadv, box_o(dw, top=CAP, bot=0) + [_rect(SB + dw // 2 - 36, CAP // 2 - 36, SB + dw // 2 + 36, CAP // 2 + 36)])
    # 1
    cx = SB + dw // 2
    add("1", dadv, [_poly([
        (cx - 115, 0), (cx - 115, H), (cx - S // 2, H), (cx - S // 2, CAP - H - 55),
        (cx - 125, CAP - H - 55), (cx - 125, CAP - H), (cx - S // 2, CAP),
        (cx + S // 2, CAP), (cx + S // 2, H), (cx + 125, H), (cx + 125, 0)
    ], True)])
    # 2
    add("2", dadv, [_poly([
        (SB, 0), (SB, H + 55), (SB + dw - S, int(CAP * 0.50)), (SB + dw - S, CAP - H - IC),
        (SB + dw - S - IC, CAP - H), (SB + S + IC, CAP - H), (SB + S, CAP - H - IC),
        (SB + S, CAP - 190), (SB, CAP - 190), (SB, CAP - C), (SB + C, CAP),
        (SB + dw - C, CAP), (SB + dw, CAP - C), (SB + dw, int(CAP * 0.45)),
        (SB + S + 28, H), (SB + dw, H), (SB + dw, 0)
    ], True)])
    # 3
    mid = int(CAP * 0.51)
    add("3", dadv, [_poly([
        (SB + C, 0), (SB, C), (SB, 180), (SB + S, 180), (SB + S, H + IC),
        (SB + S + IC, H), (SB + dw - S - IC, H), (SB + dw - S, H + IC),
        (SB + dw - S, mid - H // 2 - IC), (SB + dw - S - IC, mid - H // 2),
        (SB + 150, mid - H // 2), (SB + 150, mid + H // 2),
        (SB + dw - S - IC, mid + H // 2), (SB + dw - S, mid + H // 2 + IC),
        (SB + dw - S, CAP - H - IC), (SB + dw - S - IC, CAP - H),
        (SB + S + IC, CAP - H), (SB + S, CAP - H - IC), (SB + S, CAP - 175),
        (SB, CAP - 175), (SB, CAP - C), (SB + C, CAP), (SB + dw - C, CAP),
        (SB + dw, CAP - C), (SB + dw, mid + 32), (SB + dw - 42, mid),
        (SB + dw, mid - 32), (SB + dw, C), (SB + dw - C, 0)
    ], True)])
    # 4
    add("4", dadv, [
        _poly([(SB + dw - S - 40, 0), (SB + dw - S - 40, 190), (SB, 190), (SB, 200 + H),
               (SB + dw - S - 75, CAP), (SB + dw - 40, CAP), (SB + dw - 40, 200 + H),
               (SB + dw, 200 + H), (SB + dw, 190), (SB + dw - 40, 190), (SB + dw - 40, 0)], True),
        _poly([(SB + 98, 190 + H), (SB + dw - S - 40, 190 + H), (SB + dw - S - 40, CAP - 115)], False),
    ])
    # 5
    mid = int(CAP * 0.54)
    add("5", dadv, [_poly([
        (SB + C, 0), (SB, C), (SB, 175), (SB + S, 175), (SB + S, H + IC),
        (SB + S + IC, H), (SB + dw - S - IC, H), (SB + dw - S, H + IC),
        (SB + dw - S, mid - H - IC), (SB + dw - S - IC, mid - H),
        (SB, mid - H), (SB, CAP), (SB + dw - 18, CAP), (SB + dw - 18, CAP - H),
        (SB + S, CAP - H), (SB + S, mid), (SB + dw - C, mid), (SB + dw, mid - C),
        (SB + dw, C), (SB + dw - C, 0)
    ], True)])
    # 6
    mid = int(CAP * 0.52)
    add("6", dadv, [
        _poly([(SB + C, 0), (SB, C), (SB, CAP - C), (SB + C, CAP), (SB + dw - C, CAP),
               (SB + dw, CAP - C), (SB + dw, CAP - 175), (SB + dw - S, CAP - 175),
               (SB + dw - S, CAP - H - IC), (SB + dw - S - IC, CAP - H),
               (SB + S + IC, CAP - H), (SB + S, CAP - H - IC),
               (SB + S, mid), (SB + dw - C, mid), (SB + dw, mid - C),
               (SB + dw, C), (SB + dw - C, 0)], True),
        _chamfer_rect(SB + S, H, SB + dw - S, mid - H, IC, 0, IC, IC, False),
    ])
    # 7
    add("7", dadv, [_poly([
        (SB + 130, 0), (SB + dw - S - 15, CAP - H), (SB, CAP - H), (SB, CAP),
        (SB + dw, CAP), (SB + dw, CAP - H - 20), (SB + 130 + S + 15, 0)
    ], True)])
    # 8
    mid = int(CAP * 0.51)
    add("8", dadv, [
        _poly([(SB + C, 0), (SB, C), (SB, mid - 34), (SB + 40, mid),
               (SB, mid + 34), (SB, CAP - C), (SB + C, CAP), (SB + dw - C, CAP),
               (SB + dw, CAP - C), (SB + dw, mid + 34), (SB + dw - 40, mid),
               (SB + dw, mid - 34), (SB + dw, C), (SB + dw - C, 0)], True),
        _chamfer_rect(SB + S, mid + H // 2, SB + dw - S, CAP - H, IC, IC, IC, IC, False),
        _chamfer_rect(SB + S, H, SB + dw - S, mid - H // 2, IC, IC, IC, IC, False),
    ])
    # 9
    mid = int(CAP * 0.48)
    add("9", dadv, [
        _poly([(SB + C, 0), (SB, C), (SB, 175), (SB + S, 175), (SB + S, H + IC),
               (SB + S + IC, H), (SB + dw - S - IC, H), (SB + dw - S, H + IC),
               (SB + dw - S, mid), (SB + C, mid), (SB, mid + C),
               (SB, CAP - C), (SB + C, CAP), (SB + dw - C, CAP), (SB + dw, CAP - C),
               (SB + dw, C), (SB + dw - C, 0)], True),
        _chamfer_rect(SB + S, mid + H, SB + dw - S, CAP - H, IC, IC, IC, 0, False),
    ])

    # ---- PUNCTUATION & SYMBOLS ----
    # .
    dot = S + 10
    add(".", dot + SB * 2, [_rect(SB, 0, SB + dot, dot)])
    # ,
    add(",", dot + SB * 2, [_poly([(SB, -120), (SB + 45, 0), (SB, 0), (SB, dot), (SB + dot, dot), (SB + dot, 0), (SB + 55, -120)], True)])
    # :
    add(":", dot + SB * 2, [_rect(SB, 0, SB + dot, dot), _rect(SB, XH - dot, SB + dot, XH)])
    # ;
    add(";", dot + SB * 2, [
        _poly([(SB, -120), (SB + 45, 0), (SB, 0), (SB, dot), (SB + dot, dot), (SB + dot, 0), (SB + 55, -120)], True),
        _rect(SB, XH - dot, SB + dot, XH),
    ])
    # !
    add("!", S + SB * 2, [_rect(SB, 0, SB + S, S + 10), _rect(SB, S + 80, SB + S, CAP)])
    # ?
    add("?", 430 + SB * 2, [
        _rect(SB + 165, 0, SB + 165 + S, S + 10),
        _poly([(SB + 165, S + 80), (SB + 165, 290), (SB + 430 - S, 360), (SB + 430 - S, CAP - H - IC),
               (SB + 430 - S - IC, CAP - H), (SB + S + IC, CAP - H), (SB + S, CAP - H - IC),
               (SB + S, CAP - 190), (SB, CAP - 190), (SB, CAP - C), (SB + C, CAP),
               (SB + 430 - C, CAP), (SB + 430, CAP - C), (SB + 430, 320), (SB + 165 + S, 240),
               (SB + 165 + S, S + 80)], True),
    ])
    # -
    add("-", 300 + SB * 2, [_rect(SB, XH // 2 - H // 2, SB + 300, XH // 2 + H // 2)])
    # – en dash & — em dash
    add("\u2013", 420 + SB * 2, [_rect(SB, XH // 2 - H // 2, SB + 420, XH // 2 + H // 2)])
    add("\u2014", 620 + SB * 2, [_rect(SB, XH // 2 - H // 2, SB + 620, XH // 2 + H // 2)])
    # _
    add("_", 460 + SB * 2, [_rect(SB, -110, SB + 460, -110 + H)])
    # +
    add("+", 440 + SB * 2, [
        _rect(SB, 350 - H // 2, SB + 440, 350 + H // 2),
        _rect(SB + 220 - S // 2, 130, SB + 220 + S // 2, 570),
    ])
    # =
    add("=", 440 + SB * 2, [_rect(SB, 230, SB + 440, 230 + H), _rect(SB, 410, SB + 440, 410 + H)])
    # /
    add("/", 380 + SB * 2, [_poly([(SB, -70), (SB + 290, CAP + 30), (SB + 380, CAP + 30), (SB + 90, -70)], True)])
    # \
    add("\\", 380 + SB * 2, [_poly([(SB + 290, -70), (SB, CAP + 30), (SB + 90, CAP + 30), (SB + 380, -70)], True)])
    # |
    add("|", S + SB * 2, [_rect(SB, -100, SB + S, CAP + 40)])
    # ( and )
    add("(", 290 + SB * 2, [_poly([
        (SB + 220, -120), (SB + 85, 80), (SB + 85, CAP - 80), (SB + 220, CAP + 40),
        (SB + 290, CAP + 40), (SB + 170, CAP - 75), (SB + 170, 75), (SB + 290, -120)
    ], True)])
    add(")", 290 + SB * 2, [_poly([
        (SB + 70, -120), (SB + 205, 80), (SB + 205, CAP - 80), (SB + 70, CAP + 40),
        (SB, CAP + 40), (SB + 120, CAP - 75), (SB + 120, 75), (SB, -120)
    ], True)])
    # [ and ]
    add("[", 280 + SB * 2, [_poly([
        (SB, -110), (SB, CAP + 30), (SB + 240, CAP + 30), (SB + 240, CAP + 30 - H),
        (SB + S, CAP + 30 - H), (SB + S, -110 + H), (SB + 240, -110 + H), (SB + 240, -110)
    ], True)])
    add("]", 280 + SB * 2, [_poly([
        (SB, -110), (SB, -110 + H), (SB + 240 - S, -110 + H), (SB + 240 - S, CAP + 30 - H),
        (SB, CAP + 30 - H), (SB, CAP + 30), (SB + 240, CAP + 30), (SB + 240, -110)
    ], True)])
    # < and >
    add("<", 430 + SB * 2, [_poly([
        (SB + 380, 120), (SB, 350), (SB + 380, 580), (SB + 430, 510),
        (SB + 130, 350), (SB + 430, 190)
    ], True)])
    add(">", 430 + SB * 2, [_poly([
        (SB + 50, 120), (SB + 430, 350), (SB + 50, 580), (SB, 510),
        (SB + 300, 350), (SB, 190)
    ], True)])
    # ' and " and ’ and ‘ and “ and ”
    add("'", S + SB * 2, [_rect(SB, CAP - 210, SB + S, CAP)])
    add("\u2019", S + SB * 2, [_poly([(SB, CAP - 220), (SB + 42, CAP - 110), (SB, CAP - 110), (SB, CAP), (SB + S, CAP), (SB + S, CAP - 110), (SB + 42, CAP - 220)], True)])
    add("\u2018", S + SB * 2, [_rect(SB, CAP - 210, SB + S, CAP)])
    add('"', S * 2 + 70 + SB * 2, [_rect(SB, CAP - 210, SB + S, CAP), _rect(SB + S + 70, CAP - 210, SB + S * 2 + 70, CAP)])
    add("\u201c", S * 2 + 70 + SB * 2, [_rect(SB, CAP - 210, SB + S, CAP), _rect(SB + S + 70, CAP - 210, SB + S * 2 + 70, CAP)])
    add("\u201d", S * 2 + 70 + SB * 2, [_rect(SB, CAP - 210, SB + S, CAP), _rect(SB + S + 70, CAP - 210, SB + S * 2 + 70, CAP)])
    # %
    add("%", 640 + SB * 2, [
        _poly([(SB + 110, 0), (SB + 450, CAP), (SB + 530, CAP), (SB + 190, 0)], True),
        _chamfer_rect(SB, CAP - 250, SB + 220, CAP, 38, 38, 38, 38, True),
        _chamfer_rect(SB + 80, CAP - 175, SB + 140, CAP - 115, 0, 0, 0, 0, False),
        _chamfer_rect(SB + 420, 0, SB + 640, 250, 38, 38, 38, 38, True),
        _chamfer_rect(SB + 500, 75, SB + 560, 135, 0, 0, 0, 0, False),
    ])
    # &
    add("&", 540 + SB * 2, [
        _poly([(SB + C, 0), (SB, C), (SB, 270), (SB + 95, 345), (SB, 430), (SB, CAP - C),
               (SB + C, CAP), (SB + 380 - C, CAP), (SB + 380, CAP - C), (SB + 380, 415),
               (SB + 190, 315), (SB + 380, 130), (SB + 460, 260), (SB + 540, 260),
               (SB + 440, 80), (SB + 540, 0), (SB + 440, 0), (SB + 385, 50),
               (SB + 315, 0)], True),
        _chamfer_rect(SB + S, H, SB + 300, 265, IC, IC, IC, IC, False),
        _chamfer_rect(SB + S, 415, SB + 295, CAP - H, IC, IC, IC, IC, False),
    ])
    # *
    add("*", 400 + SB * 2, [
        _rect(SB + 165, 360, SB + 235, CAP),
        _rect(SB + 40, 495, SB + 360, 565),
    ])
    # · middle dot & • bullet
    add("\u00b7", 240, [_chamfer_rect(70, 240, 170, 340, 25, 25, 25, 25, True)])
    add("\u2022", 300, [_chamfer_rect(80, 220, 220, 360, 35, 35, 35, 35, True)])
    # × multiply
    add("\u00d7", 460, [_poly([
        (SB + 20, 140), (190, 310), (SB + 20, 480), (SB + 85, 540), (230, 370),
        (375, 540), (440, 480), (270, 310), (440, 140), (375, 80), (230, 250), (85, 80)
    ], True)])
    # Arrows & UI symbols: ← ↑ → ↓ ◀ ▶ ▸ ◆ ◇ Ⅱ ▪ ✓
    add("\u2190", 620, [_poly([
        (60, 340), (280, 560), (345, 495), (210, 380), (560, 380), (560, 300),
        (210, 300), (345, 185), (280, 120)
    ], True)])
    add("\u2192", 620, [_poly([
        (560, 340), (340, 560), (275, 495), (410, 380), (60, 380), (60, 300),
        (410, 300), (275, 185), (340, 120)
    ], True)])
    add("\u2191", 520, [_poly([
        (260, 620), (470, 400), (405, 335), (300, 455), (300, 80), (220, 80),
        (220, 455), (115, 335), (50, 400)
    ], True)])
    add("\u2193", 520, [_poly([
        (260, 80), (470, 300), (405, 365), (300, 245), (300, 620), (220, 620),
        (220, 245), (115, 365), (50, 300)
    ], True)])
    add("\u25c0", 560, [_poly([(80, 340), (470, 575), (470, 105)], True)])
    add("\u25b6", 560, [_poly([(480, 340), (90, 575), (90, 105)], True)])
    add("\u25b8", 420, [_poly([(340, 310), (90, 480), (90, 140)], True)])
    add("\u25c6", 540, [_poly([(270, 600), (490, 340), (270, 80), (50, 340)], True)])
    add("\u25c7", 540, [
        _poly([(270, 600), (490, 340), (270, 80), (50, 340)], True),
        _poly([(270, 490), (395, 340), (270, 190), (145, 340)], False),
    ])
    add("\u2161", 460, [_rect(105, 80, 195, 620), _rect(265, 80, 355, 620)])
    add("\u25aa", 320, [_rect(90, 220, 230, 360)])
    add("\u2713", 580, [_poly([(60, 270), (210, 110), (520, 540), (455, 605), (210, 245), (125, 335)], True)])
    add("@", 680, box_o(560, top=CAP, bot=0) + [_rect(240, 210, 440, 470)])
    add("#", 540, [
        _rect(155, 40, 225, 640), _rect(315, 40, 385, 640),
        _rect(65, 220, 475, 290), _rect(65, 400, 475, 470)
    ])
    add("~", 480, [_rect(SB, 320, SB + 380, 390)])
    add("^", 420, [_poly([(210, CAP), (380, 470), (310, 470), (210, CAP - 110), (110, 470), (40, 470)], True)])
    add("{", 320, [_rect(130, -80, 210, CAP + 20)])
    add("}", 320, [_rect(110, -80, 190, CAP + 20)])
    add("`", 260, [_poly([(80, CAP), (160, CAP), (200, CAP - 130), (120, CAP - 130)], True)])

    return glyphs, ASC, DESC


def write_ttf(path: Path, family_name: str, style_name: str, display: bool):
    glyphs_map, asc, desc = _build_glyphs(display)
    glyph_order = [".notdef"] + [f"g{ord(ch):04X}" for ch in glyphs_map]
    cmap = {ord(ch): f"g{ord(ch):04X}" for ch in glyphs_map}

    fb = FontBuilder(1000, isTTF=True)
    fb.setupGlyphOrder(glyph_order)
    fb.setupCharacterMap(cmap)

    glyf = {}
    metrics = {}
    pen = TTGlyphPen(None)
    for contour in [_chamfer_rect(60, 0, 460, 680, 30, 30, 30, 30, True), _rect(140, 80, 380, 600, False)]:
        pen.moveTo(contour[0])
        for pt in contour[1:]:
            pen.lineTo(pt)
        pen.closePath()
    glyf[".notdef"] = pen.glyph()
    metrics[".notdef"] = (520, 60)

    for ch, (adv, contours) in glyphs_map.items():
        gname = f"g{ord(ch):04X}"
        pen = TTGlyphPen(None)
        if contours:
            min_x = min(pt[0] for c in contours for pt in c)
            for contour in contours:
                pen.moveTo(contour[0])
                for pt in contour[1:]:
                    pen.lineTo(pt)
                pen.closePath()
            glyf[gname] = pen.glyph()
            metrics[gname] = (adv, int(min_x))
        else:
            glyf[gname] = pen.glyph()
            metrics[gname] = (adv, 0)

    fb.setupGlyf(glyf)
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=asc, descent=desc, lineGap=120)
    fb.setupNameTable({
        "familyName": family_name,
        "styleName": style_name,
        "uniqueFontIdentifier": f"Fallprint-{family_name}-{style_name}",
        "fullName": f"{family_name} {style_name}",
        "version": "Version 1.0",
        "psName": f"{family_name}-{style_name}".replace(" ", ""),
    })
    fb.setupOS2(
        sTypoAscender=asc,
        sTypoDescender=desc,
        sTypoLineGap=120,
        usWinAscent=asc + 60,
        usWinDescent=abs(desc) + 40,
        sxHeight=530 if display else 510,
        sCapHeight=720 if display else 700,
    )
    fb.setupPost()

    # Kerning pairs
    kern_pairs = {}
    pairs = {
        ("A", "V"): -38, ("A", "W"): -34, ("A", "Y"): -42, ("A", "T"): -40,
        ("F", "A"): -36, ("L", "T"): -42, ("L", "V"): -44, ("L", "W"): -36, ("L", "Y"): -44,
        ("P", "A"): -36, ("T", "A"): -40, ("T", "O"): -24, ("T", "a"): -34, ("T", "e"): -34, ("T", "o"): -34, ("T", "r"): -28,
        ("V", "A"): -38, ("V", "a"): -28, ("V", "e"): -28, ("V", "o"): -28,
        ("W", "A"): -34, ("W", "a"): -24, ("W", "e"): -24, ("W", "o"): -24,
        ("Y", "A"): -42, ("Y", "a"): -32, ("Y", "e"): -32, ("Y", "o"): -32,
        ("1", "1"): -28, ("7", "4"): -32, ("f", "f"): -16, ("r", "t"): -14,
    }
    for (a, b), val in pairs.items():
        if a in glyphs_map and b in glyphs_map:
            kern_pairs[(f"g{ord(a):04X}", f"g{ord(b):04X}")] = val
    if kern_pairs:
        kern = newTable("kern")
        kern.version = 0
        subtable = KernTable_format_0()
        subtable.version = 0
        subtable.coverage = 1
        subtable.kernTable = kern_pairs
        kern.kernTables = [subtable]
        fb.font["kern"] = kern
    fb.save(str(path))


# ---- Crisp 5x7 Pixel Bitmap Font (for 640x360 world labels) ----
PIXEL_5X7 = {
    " ": [".....", ".....", ".....", ".....", ".....", ".....", "....."],
    "A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
    "C": [".####", "#....", "#....", "#....", "#....", "#....", ".####"],
    "D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
    "E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
    "F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
    "G": [".####", "#....", "#....", "#..##", "#...#", "#...#", ".####"],
    "H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
    "I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "J": ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
    "K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
    "L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
    "M": ["#...#", "##.##", "#.#.#", "#...#", "#...#", "#...#", "#...#"],
    "N": ["#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#", "#...#"],
    "O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
    "Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
    "R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
    "S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
    "T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
    "U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
    "V": ["#...#", "#...#", "#...#", "#...#", ".#.#.", ".#.#.", "..#.."],
    "W": ["#...#", "#...#", "#...#", "#...#", "#.#.#", "##.##", "#...#"],
    "X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
    "Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
    "Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
    "0": [".###.", "#..##", "#.#.#", "#.#.#", "##..#", "#...#", ".###."],
    "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
    "2": [".###.", "#...#", "....#", "..##.", ".#...", "#....", "#####"],
    "3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
    "4": ["#...#", "#...#", "#...#", "#####", "....#", "....#", "....#"],
    "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
    "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
    "7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
    "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
    "9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
    "/": ["....#", "...#.", "...#.", "..#..", ".#...", ".#...", "#...."],
    "-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."],
    ":": [".....", "..#..", "..#..", ".....", "..#..", "..#..", "....."],
    ".": [".....", ".....", ".....", ".....", ".....", "..#..", "..#.."],
    "·": [".....", ".....", ".....", "..#..", ".....", ".....", "....."],
    "!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
    "+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
}


def write_bitmap_fnt():
    cols = 16
    cell_w, cell_h = 7, 9
    chars = list(PIXEL_5X7.keys())
    rows = (len(chars) + cols - 1) // cols
    atlas = Image.new("RGBA", (cols * cell_w, rows * cell_h), (0, 0, 0, 0))
    fnt_lines = [
        'info face="FallprintPixel" size=7 bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f"common lineHeight=9 base=7 scaleW={cols * cell_w} scaleH={rows * cell_h} pages=1 packed=0 alphaChnl=0 redChnl=4 greenChnl=4 blueChnl=4",
        'page id=0 file="pixel_font.png"',
        f"chars count={len(chars)}",
    ]
    for idx, ch in enumerate(chars):
        gx = (idx % cols) * cell_w + 1
        gy = (idx // cols) * cell_h + 1
        pattern = PIXEL_5X7[ch]
        for r, row in enumerate(pattern):
            for c, px in enumerate(row):
                if px == "#":
                    atlas.putpixel((gx + c, gy + r), (255, 255, 255, 255))
        adv = 3 if ch == " " else 4 if ch in ".:·!" else 6
        fnt_lines.append(
            f"char id={ord(ch)} x={gx} y={gy} width=5 height=7 xoffset=0 yoffset=0 xadvance={adv} page=0 chnl=15"
        )
    atlas.save(ROOT / "art" / "pixel_font.png")
    (ROOT / "art" / "pixel_font.fnt").write_text("\n".join(fnt_lines) + "\n", encoding="utf-8")


def render_specimen(display_ttf: Path, ui_ttf: Path, out_png: Path):
    img = Image.new("RGB", (1100, 520), (10, 18, 32))
    draw = ImageDraw.Draw(img)
    fd_big = ImageFont.truetype(str(display_ttf), 56)
    fd_med = ImageFont.truetype(str(display_ttf), 28)
    fu_med = ImageFont.truetype(str(ui_ttf), 22)
    fu_sm = ImageFont.truetype(str(ui_ttf), 16)
    draw.text((32, 24), "FALLPRINT  /  SALTWORKS", font=fd_big, fill=(238, 243, 248))
    draw.text((32, 100), "01  THE DAYBREAK FERRY  ·  LOCATIONS 1-8", font=fd_med, fill=(242, 184, 102))
    draw.text((32, 150), "ABCDEFGHIJKLMNOPQRSTUVWXYZ  0123456789", font=fu_med, fill=(142, 230, 208))
    draw.text((32, 190), "abcdefghijklmnopqrstuvwxyz  ·  ◀ ▶ ↑ ↓ ← →  Ⅱ  ◆  ×  %  —  ’", font=fu_med, fill=(238, 243, 248))
    draw.text((32, 235), "Wooden doors save checkpoints. Blue doors complete the crossing.", font=fu_sm, fill=(170, 190, 215))
    draw.text((32, 265), "Feather on glass · Slam the violet plate · Echo-Dash mid-air", font=fu_sm, fill=(197, 144, 255))
    # Render pixel font preview zoomed 4x
    px_atlas = Image.open(ROOT / "art" / "pixel_font.png")
    px_zoom = px_atlas.resize((px_atlas.width * 4, px_atlas.height * 4), Image.Resampling.NEAREST)
    img.paste(px_zoom, (32, 315), px_zoom)
    img.save(out_png)


if __name__ == "__main__":
    disp = FONTS_DIR / "FallprintDisplay.ttf"
    ui = FONTS_DIR / "FallprintUI.ttf"
    write_ttf(disp, "Fallprint Display", "Bold", display=True)
    write_ttf(ui, "Fallprint UI", "Regular", display=False)
    write_bitmap_fnt()
    specimen = ROOT.parent / "specimen_preview.png"
    # Save specimen inside temp or brain scratch instead of repo root
    out = Path(r"C:\Users\nagam\.gemini\antigravity\brain\a1d610de-e5b0-4401-a4a3-d614430e5e49\scratch\font_specimen.png")
    out.parent.mkdir(parents=True, exist_ok=True)
    render_specimen(disp, ui, out)
    print("Generated:", disp, ui, out)
