#!/usr/bin/env python3
"""Build Checkpoint3-slides.pptx (16:9)."""
from pptx import Presentation
from pptx.util import Inches, Pt
from pptx.dml.color import RGBColor

NAVY = RGBColor(0x00, 0x28, 0x56)
GREY = RGBColor(0x44, 0x44, 0x44)
W, H = Inches(13.333), Inches(7.5)

prs = Presentation()
prs.slide_width, prs.slide_height = W, H
BLANK = prs.slide_layouts[6]


def slide(title):
    s = prs.slides.add_slide(BLANK)
    tb = s.shapes.add_textbox(Inches(0.6), Inches(0.35), W - Inches(1.2), Inches(0.8))
    p = tb.text_frame.paragraphs[0]
    p.text = title
    p.font.size, p.font.bold, p.font.color.rgb = Pt(30), True, NAVY
    return s


def bullets(s, items, top=1.3, size=17, left=0.7, width=12.0):
    tb = s.shapes.add_textbox(Inches(left), Inches(top), Inches(width), H - Inches(top + 0.5))
    tf = tb.text_frame
    tf.word_wrap = True
    for i, (text, lvl) in enumerate(items):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.text = text
        p.level = lvl
        p.font.size = Pt(size if lvl == 0 else size - 3)
        p.font.color.rgb = NAVY if lvl == 0 else GREY
        p.space_after = Pt(8)
    return s


def table(s, rows, top=1.3, left=0.7, width=12.0, size=12):
    nr, nc = len(rows), len(rows[0])
    shp = s.shapes.add_table(nr, nc, Inches(left), Inches(top),
                             Inches(width), Inches(0.32 * nr)).table
    for c in range(nc):
        shp.columns[c].width = Inches(width / nc)
    for r, row in enumerate(rows):
        for c, val in enumerate(row):
            cell = shp.cell(r, c)
            cell.text = str(val)
            para = cell.text_frame.paragraphs[0]
            para.font.size = Pt(size)
            para.font.bold = (r == 0)
            if r == 0:
                para.font.color.rgb = RGBColor(0xFF, 0xFF, 0xFF)
    return s


def picture(s, path, top=1.15, ratio=2200 / 1520):
    # fit by height so the image never runs off the slide
    avail_h = H.inches - top - 0.3
    w = avail_h * ratio
    s.shapes.add_picture(path, Inches((W.inches - w) / 2), Inches(top),
                         height=Inches(avail_h))
    return s


def code(s, text, top, left=0.7, width=12.0, height=1.2, size=15):
    from pptx.dml.color import RGBColor as C
    tb = s.shapes.add_textbox(Inches(left), Inches(top), Inches(width), Inches(height))
    tb.fill.solid()
    tb.fill.fore_color.rgb = C(0xF0, 0xF0, 0xF0)
    tf = tb.text_frame
    tf.word_wrap = True
    for i, line in enumerate(text.split("\n")):
        p = tf.paragraphs[0] if i == 0 else tf.add_paragraph()
        p.text = line
        p.font.name, p.font.size, p.font.color.rgb = "Courier New", Pt(size), NAVY
    return s


# 1 title
s = prs.slides.add_slide(BLANK)
tb = s.shapes.add_textbox(Inches(1), Inches(2.6), W - Inches(2), Inches(2))
tf = tb.text_frame
p = tf.paragraphs[0]
p.text = "OEP+"
p.font.size, p.font.bold, p.font.color.rgb = Pt(60), True, NAVY
for line, sz in [("Trip and expedition management for the UC Merced", 22),
                 ("Outdoor Experience Program", 22),
                 ("CSE-111 Checkpoint 3: Final Presentation", 16),
                 ("Diego Regalado, Cameron Nguyen", 16)]:
    q = tf.add_paragraph()
    q.text = line
    q.font.size = Pt(sz)
    q.font.color.rgb = GREY if sz == 16 else NAVY

# 2 problem + entities
bullets(slide("The problem and the system"), [
    ("OEP trips are booked on a generic platform. The program's rules are done by hand.", 0),
    ("Waitlists are drawn over email. Guide certifications and gear are not checked.", 1),
    ("OEP+ keeps trips, members, guides and gear in one database that enforces the rules.", 0),
    ("5 entities: member, guide, certification, trip, equipment.", 1),
    ("4 associative tables: registration, trip guide, trip equipment, guide certification.", 1),
    ("Workflows: register and waitlist, assign guides, reserve and return gear, report.", 0),
])

# 3 ER
picture(slide("ER diagram"), "er-cp3.png")

# 4 stack
s = bullets(slide("Implementation and safe inputs"), [
    ("SQLite3 file (oep.sqlite3). Node.js, Express REST API, better-sqlite3 driver.", 0),
    ("Web console in plain HTML and JS, with a role switch: staff, guide, member, guest.", 0),
    ("Every query binds user input with ? placeholders. No SQL is built from strings.", 0),
], size=18)
code(s, "db.prepare(\n"
        "  'INSERT INTO registrations (trip_id, member_id) VALUES (?, ?)'\n"
        ").run(tripId, memberId);", top=3.6, height=1.3)
bullets(s, [("Values travel separately from the SQL text, so input cannot change the query.", 0)],
        top=5.3, size=16)

# 5 rules
table(slide("Five business rules"), [
    ["Rule", "Where it runs"],
    ["Capacity", "Trigger: a full trip turns a new registration into a waitlist entry"],
    ["Waitlist promotion", "Trigger: a cancel or no-show confirms the longest-waiting member"],
    ["Certification", "Trigger: a guide must hold the required cert, valid through the end date"],
    ["Equipment", "Trigger: gear cannot be booked twice across overlapping trips"],
    ["Pre-trip meeting", "App code in one transaction: a missed meeting becomes a no-show and frees the seat"],
], size=16, top=1.5)
bullets(prs.slides[-1], [
    ("16 triggers, 8 reporting views, 7 indexes. The API cannot bypass the four trigger rules.", 0)], top=4.3, size=16)

# 6 demo
bullets(slide("Demo: one day at the OEP office"), [
    ("1. Dashboard: capacity and waitlists (view, JOIN, COUNT)", 0),
    ("2. Member joins the waitlist for the full Badger Pass trip (INSERT)", 0),
    ("3. Member cancels and the waitlist promotes (DELETE request, UPDATE)", 0),
    ("4. Uncertified guide rejected, certified one assigned then removed (INSERT, DELETE)", 0),
    ("5. Too many tents requested for Henry Cowell, refused (SUM over dates)", 0),
    ("6. Run the meeting sweep: no-shows, promotions (UPDATE, transaction)", 0),
    ("7. Revenue and member history (GROUP BY, SUM)", 0),
], size=18)

# 7 thanks
s = prs.slides.add_slide(BLANK)
tb = s.shapes.add_textbox(Inches(1), Inches(2.8), W - Inches(2), Inches(2))
tf = tb.text_frame
p = tf.paragraphs[0]
p.text = "Thank you. Questions?"
p.font.size, p.font.bold, p.font.color.rgb = Pt(44), True, NAVY
q = tf.add_paragraph()
q.text = "Diego Regalado, Cameron Nguyen"
q.font.size, q.font.color.rgb = Pt(18), GREY

cp = prs.core_properties
cp.author = cp.last_modified_by = "Diego Regalado"
cp.title = "OEP+ Checkpoint 3"
cp.comments = ""
prs.save("Checkpoint3-slides.pptx")
print("slides:", len(prs.slides))
