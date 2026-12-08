#!/usr/bin/env python3
"""Build Checkpoint1-slides.pptx (16:9)."""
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


def picture(s, path, top=1.15):
    # fit by height: the diagrams are 1.294:1, so width-fitting runs off the slide
    avail_h = H.inches - top - 0.3
    w = avail_h * 1.294
    s.shapes.add_picture(path, Inches((W.inches - w) / 2), Inches(top),
                         height=Inches(avail_h))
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
                 ("CSE-111 Checkpoint 1: Design and Specifications", 16),
                 ("Diego Regalado, Cameron Nguyen", 16)]:
    q = tf.add_paragraph()
    q.text = line
    q.font.size = Pt(sz)
    q.font.color.rgb = GREY if sz == 16 else NAVY

# 2 problem
bullets(slide("The problem"), [
    ("Booking runs on a generic recreation platform. The program's rules are handled by hand.", 0),
    ("Waitlists are drawn manually and announced over email.", 1),
    ("Nothing checks that an assigned guide holds a current safety certification.", 1),
    ("Nothing stops the same gear being promised to two trips on overlapping dates.", 1),
    ("Members who skip the mandatory pre-trip meeting keep their spot.", 1),
    ("The current listing shows a title and a price. It does not show dates, capacity or waitlist.", 0),
])

# 3 approach
bullets(slide("Approach"), [
    ("Enforce the rules in the database, not in application code.", 0),
    ("The same rules apply to the API, a frontend and a psql prompt.", 1),
    ("9 relations: 5 entities, 4 associative entities.", 0),
    ("4 many-to-many relationships, 9 foreign keys, 17 CHECK constraints.", 0),
    ("8 views, 5 indexes, 11 triggers.", 0),
])

# 4 ER
picture(slide("ER diagram"), "er-1.png")

# 5 relations
table(slide("Relations"), [
    ["Relation", "Type", "Key points"],
    ["MEMBER", "entity", "PK id; U email; membership type and status"],
    ["GUIDE", "entity", "PK id; U email"],
    ["CERTIFICATION", "entity", "PK id; U code; catalog, reusable"],
    ["TRIP", "entity", "PK id; capacity > 0; end_date >= start_date; FK required cert (nullable)"],
    ["EQUIPMENT", "entity", "PK id; U (name, category); total_quantity"],
    ["REGISTRATION", "M:N", "MEMBER-TRIP; U (trip_id, member_id); status, payment, attendance"],
    ["TRIP_GUIDE", "M:N", "PK (trip_id, guide_id); role; one lead per trip"],
    ["TRIP_EQUIPMENT", "M:N", "TRIP-EQUIPMENT; U (trip_id, equipment_id); quantity > 0"],
    ["GUIDE_CERTIFICATION", "M:N", "PK (guide_id, certification_id, issued_on); expires_on"],
], size=11)

# 6 constraints
table(slide("Constraints and referential integrity"), [
    ["Constraint", "Count", "Example"],
    ["PRIMARY KEY", "9", "GUIDE_CERTIFICATION (guide_id, certification_id, issued_on)"],
    ["FOREIGN KEY", "9", "REGISTRATION.trip_id to TRIP, ON DELETE CASCADE"],
    ["UNIQUE", "6", "REGISTRATION (trip_id, member_id)"],
    ["CHECK", "17", "TRIP end_date >= start_date; capacity > 0"],
    ["NOT NULL", "52 columns", ""],
    ["DEFAULT", "23 columns", "REGISTRATION.payment_status DEFAULT 'paid'"],
], size=12, top=1.4)
bullets(prs.slides[-1], [
    ("Cascade from a trip or a guide's own record. Restrict on people, inventory and catalog rows.", 0),
], top=4.3, size=15)

# 7 rules
table(slide("Rules enforced by the database"), [
    ["Rule", "Mechanism"],
    ["Capacity", "BEFORE INSERT locks the trip row and waitlists overflow; a constraint trigger re-asserts confirmed <= capacity"],
    ["Waitlist promotion", "AFTER UPDATE OR DELETE promotes the longest-waiting member when a confirmed seat is released"],
    ["Certification compliance", "A guide cannot be assigned to a trip whose required certification they do not hold through the end date"],
    ["Equipment availability", "Committed quantity is summed over overlapping date ranges before a checkout is allowed"],
    ["Pre-trip meeting", "Confirmed non-attendees become no_show once the meeting passes, which feeds the promotion rule"],
], size=12)

# 8 objects
table(slide("Views, indexes, triggers"), [
    ["Object", "Example", "Purpose"],
    ["Views (8)", "v_trip_capacity", "capacity, confirmed, spots open, waitlisted per trip"],
    ["", "v_certification_expiry", "days until expiry and urgency per guide"],
    ["", "v_equipment_health", "damage and loss rate per item"],
    ["", "v_revenue_by_month", "seats sold, collected, refunded"],
    ["Indexes (5)", "reg_queue", "waitlist order lookup"],
    ["", "trips_dates", "date range overlap search"],
    ["", "trip_one_lead", "partial unique, one lead guide per trip"],
    ["Triggers (11)", "on 5 tables", "the five rules above"],
], size=12)

# 9 use case
picture(slide("Use case diagram"), "uc-2.png")

# 10 next
bullets(slide("Checkpoint 2"), [
    ("Seed data covering every rule, including a rejected case for each.", 0),
    ("At least 30 SQL statements across the workload categories.", 0),
    ("Still to add: UNION / INTERSECT / EXCEPT, HAVING, AVG, NOT EXISTS, ALL / ANY.", 1),
    ("Already in place: joins, DISTINCT, GROUP BY, COUNT, SUM, subqueries, EXISTS, IN.", 1),
])

prs.save("Checkpoint1-slides.pptx")
print("slides:", len(prs.slides.__iter__.__self__._sldIdLst))
