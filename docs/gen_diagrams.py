#!/usr/bin/env python3
"""Emit docs/diagrams.html (2 landscape pages) -> print to PDF with Chrome."""
import pathlib
from html import escape

W, H = 1056, 730
F = "Helvetica, Arial, sans-serif"

def box(x, y, w, h, title, lines, dashed=False):
    dash = ' stroke-dasharray="5 3"' if dashed else ''
    o = [f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="3" fill="#fff" '
         f'stroke="#000" stroke-width="1.6"{dash}/>',
         f'<line x1="{x}" y1="{y+26}" x2="{x+w}" y2="{y+26}" stroke="#000" stroke-width="1"/>',
         f'<text x="{x+w/2}" y="{y+18}" font-family="{F}" font-size="13" font-weight="700" '
         f'text-anchor="middle">{escape(title)}</text>']
    for i, (t, bold) in enumerate(lines):
        fw = ' font-weight="700"' if bold else ''
        o.append(f'<text x="{x+9}" y="{y+43+i*15}" font-family="{F}" font-size="10.5"'
                 f'{fw}>{escape(t)}</text>')
    return "".join(o)

def line(pts, label=None, lx=0, ly=0):
    d = " ".join(f"{x},{y}" for x, y in pts)
    o = [f'<polyline points="{d}" fill="none" stroke="#000" stroke-width="1.3"/>']
    if label:
        o.append(f'<text x="{lx}" y="{ly}" font-family="{F}" font-size="10.5" '
                 f'font-style="italic" text-anchor="middle">{escape(label)}</text>')
    return "".join(o)

def card(x, y, t):
    return (f'<text x="{x}" y="{y}" font-family="{F}" font-size="11" font-weight="700" '
            f'text-anchor="middle">{escape(t)}</text>')

def title(t, sub=""):
    o = f'<text x="28" y="28" font-family="{F}" font-size="16" font-weight="700">{escape(t)}</text>'
    if sub:
        o += (f'<text x="28" y="45" font-family="{F}" font-size="10.5" '
              f'fill="#444">{escape(sub)}</text>')
    return o

# ---------------------------------------------------------------- page 1: ER
er = [title("OEP+ Entity Relationship Diagram", "")]

er.append(box(25, 70, 180, 100, "MEMBER", [
    ("PK  id", True), ("U   email", False),
    ("membership_type", False), ("membership_status", False)]))
er.append(box(265, 70, 195, 160, "REGISTRATION", [
    ("PK  id", True), ("FK  trip_id, member_id", True), ("U   (trip_id, member_id)", False),
    ("status", False), ("payment_status", False), ("attended_pre_trip_meeting", False),
    ("registered_at, confirmed_at", False)]))
er.append(box(520, 70, 195, 175, "TRIP", [
    ("PK  id", True), ("FK  required_certification_id", True), ("      (nullable)", False),
    ("capacity, fee_cents", False), ("start_date, end_date", False),
    ("pre_trip_meeting_at", False), ("difficulty, status", False)]))
er.append(box(775, 70, 195, 160, "TRIP_EQUIPMENT", [
    ("PK  id", True), ("FK  trip_id, equipment_id", True), ("U   (trip_id, equipment_id)", False),
    ("quantity  CHECK > 0", False), ("checked_out_at", False), ("checked_in_at", False),
    ("return_condition", False)]))
er.append(box(775, 285, 195, 95, "EQUIPMENT", [
    ("PK  id", True), ("U   (name, category)", False),
    ("total_quantity", False), ("condition", False)]))
er.append(box(25, 330, 180, 95, "GUIDE", [
    ("PK  id", True), ("U   email", False), ("active", False)]))
er.append(box(265, 330, 195, 95, "TRIP_GUIDE", [
    ("PK  (trip_id, guide_id)", True), ("FK  trip_id, guide_id", True),
    ("role: lead / assistant / trainee", False), ("U (trip_id) WHERE role='lead'", False)]))
er.append(box(265, 580, 195, 95, "GUIDE_CERTIFICATION", [
    ("PK  (guide_id,", True), ("      certification_id,", True), ("      issued_on)", True),
    ("expires_on  CHECK >", False)]))
er.append(box(520, 580, 195, 95, "CERTIFICATION", [
    ("PK  id", True), ("U   code", False),
    ("name, issuing_body", False), ("validity_months", False)]))

er.append(line([(205, 120), (265, 120)], "places", 235, 108))
er.append(card(214, 134, "1")); er.append(card(256, 134, "N"))
er.append(line([(460, 120), (520, 120)], "for", 490, 108))
er.append(card(469, 134, "N")); er.append(card(511, 134, "1"))
er.append(line([(715, 120), (775, 120)], "uses", 745, 108))
er.append(card(724, 134, "1")); er.append(card(766, 134, "N"))
er.append(line([(872, 230), (872, 285)], "of", 897, 262))
er.append(card(862, 246, "N")); er.append(card(862, 279, "1"))
er.append(line([(205, 377), (265, 377)], "leads on", 235, 365))
er.append(card(214, 391, "1")); er.append(card(256, 391, "N"))
er.append(line([(362, 330), (362, 280), (580, 280), (580, 245)], "assigned to", 460, 272))
er.append(card(375, 318, "N")); er.append(card(568, 262, "1"))
er.append(line([(115, 425), (115, 627), (265, 627)], "holds", 150, 617))
er.append(card(128, 440, "1")); er.append(card(256, 641, "N"))
er.append(line([(460, 627), (520, 627)], "of type", 490, 615))
er.append(card(469, 641, "N")); er.append(card(511, 641, "1"))
er.append(line([(690, 245), (690, 580)], "requires", 728, 415))
er.append(card(702, 262, "N")); er.append(card(707, 570, "0..1"))


# ------------------------------------------------------- page 2: use case UML
uc = [title("OEP+ Use Case Diagram")]

def actor(x, y, name):
    return (f'<circle cx="{x}" cy="{y}" r="11" fill="#fff" stroke="#000" stroke-width="1.6"/>'
            f'<line x1="{x}" y1="{y+11}" x2="{x}" y2="{y+40}" stroke="#000" stroke-width="1.6"/>'
            f'<line x1="{x-17}" y1="{y+22}" x2="{x+17}" y2="{y+22}" stroke="#000" stroke-width="1.6"/>'
            f'<line x1="{x}" y1="{y+40}" x2="{x-15}" y2="{y+62}" stroke="#000" stroke-width="1.6"/>'
            f'<line x1="{x}" y1="{y+40}" x2="{x+15}" y2="{y+62}" stroke="#000" stroke-width="1.6"/>'
            f'<text x="{x}" y="{y+80}" font-family="{F}" font-size="12" font-weight="700" '
            f'text-anchor="middle">{escape(name)}</text>')

def uccase(cx, cy, label):
    o = [f'<ellipse cx="{cx}" cy="{cy}" rx="118" ry="27" fill="#fff" stroke="#000" stroke-width="1.5"/>']
    o.append(f'<text x="{cx}" y="{cy+4}" font-family="{F}" font-size="11.5" '
             f'text-anchor="middle">{escape(label)}</text>')
    return "".join(o)

def assoc(x1, y1, x2, y2):
    return f'<line x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}" stroke="#000" stroke-width="1.1"/>'

def generalize(x1, y1, x2, y2):
    import math
    a = math.atan2(y2 - y1, x2 - x1)
    tx, ty = x2 - 11 * math.cos(a), y2 - 11 * math.sin(a)
    p1 = (tx - 7 * math.cos(a - 1.57), ty - 7 * math.sin(a - 1.57))
    p2 = (tx - 7 * math.cos(a + 1.57), ty - 7 * math.sin(a + 1.57))
    return (f'<line x1="{x1}" y1="{y1}" x2="{tx:.0f}" y2="{ty:.0f}" stroke="#000" stroke-width="1.1"/>'
            f'<polygon points="{x2},{y2} {p1[0]:.0f},{p1[1]:.0f} {p2[0]:.0f},{p2[1]:.0f}" '
            f'fill="#fff" stroke="#000" stroke-width="1.1"/>')

uc.append('<rect x="330" y="62" width="690" height="628" rx="4" fill="none" stroke="#000" stroke-width="1.4"/>')
uc.append(f'<text x="675" y="84" font-family="{F}" font-size="13" font-weight="700" '
          f'text-anchor="middle">OEP+</text>')

ACT = {"Guest": (120, 80), "Member": (120, 235), "Guide": (120, 390), "Staff": (120, 545)}
for n, (x, y) in ACT.items():
    uc.append(actor(x, y, n))

CASES = [("Browse open trips", 130), ("Register for a trip", 208), ("Cancel registration", 286),
         ("View own registrations", 364), ("View trip roster", 442),
         ("Assign guides / reserve gear", 520), ("Run pre-trip meeting sweep", 590),
         ("View reports", 655)]
CX = 700
for label, cy in CASES:
    uc.append(uccase(CX, cy, label))

# actor anchor = right shoulder of the stick figure
A = {n: (x + 20, y + 25) for n, (x, y) in ACT.items()}
EDGE = CX - 118

uc.append(generalize(118, 215, 120, 172))
uc.append(generalize(118, 370, 120, 327))
uc.append(generalize(118, 525, 120, 482))

for actor_name, ys in [("Guest", [130]),
                       ("Member", [208, 286, 364]),
                       ("Guide", [442]),
                       ("Staff", [208, 286, 442, 520, 590, 655])]:
    ax, ay = A[actor_name]
    for cy in ys:
        uc.append(assoc(ax, ay, EDGE, cy))

uc.append(f'<text x="{CX}" y="480" font-family="{F}" font-size="9.5" font-style="italic" '
          f'text-anchor="middle">{{Guide: only trips they are assigned to}}</text>')


# ------------------------------------------------------------------ assemble
page = ('<div class="page"><svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" '
        'width="100%%" height="100%%">%s</svg></div>')
html = f"""<!doctype html><html><head><meta charset="utf-8"><title>OEP+ Diagrams</title>
<style>
  @page {{ size: 11in 7.6in; margin: 0; }}
  html, body {{ margin: 0; padding: 0; background: #fff; }}
  .page {{ width: {W}px; height: {H}px; page-break-after: always; overflow: hidden; }}
  .page:last-child {{ page-break-after: auto; }}
</style></head><body>
{page % (W, H, "".join(er))}
{page % (W, H, "".join(uc))}
</body></html>"""
out = pathlib.Path(__file__).with_name("diagrams.html")
out.write_text(html)
print(f"{out.name}  {len(html)//1024} KB")
