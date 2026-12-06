"""Python baseline for the exp.pdf benchmark: writes the same deterministic 200-page report as bench/pdf/pdf_report.aln
with fpdf2 (heading with bookmark, two wrapped paragraphs, a bordered zebra-striped four-column table and a bar or
line chart per page, FlateDecode content) and extracts the text of any PDF with pypdf.

Usage: python3 pdf_report.py write OUT.pdf [PAGES]  |  python3 pdf_report.py read IN.pdf
"""
import sys

WORDS = ('data system report quarter revenue growth market region product service customer value network process '
         'analysis result metric forecast budget capacity latency storage compute pipeline release quality signal model '
         'index summary target trend volume margin channel segment platform partner strategy outcome review update '
         'feature stable rapid global local annual monthly weekly steady strong modest careful clear early final major '
         'minor new core key broad deep').split()


def lcg(x):
    return (x * 1103515245 + 12345) & 0x7FFFFFFF


def word(x):
    return WORDS[(x >> 7) % 64]


def cap(s):
    return s[:1].upper() + s[1:]


def words_n(x, n):
    out = []
    for _ in range(n):
        x = lcg(x)
        out.append(word(x))
    return out, x


def sentence(x):
    x1 = lcg(x)
    n = 8 + ((x1 >> 7) % 7)
    ws, x2 = words_n(x1, n)
    return cap(' '.join(ws)) + '.', x2


def paragraph(x):
    out = []
    for _ in range(6):
        s, x = sentence(x)
        out.append(s)
    return ' '.join(out), x


def table_rows(x):
    rows = []
    for _ in range(8):
        x1 = lcg(x)
        x2 = lcg(x1)
        x3 = lcg(x2)
        x4 = lcg(x3)
        rows.append((cap(word(x1)) + ' ' + word(x2), str((x2 >> 4) % 1000), str((x3 >> 4) % 100000) + '.00',
                     word(x4) + ' ' + word(x3) + ' ' + word(x1)))
        x = x4
    return rows, x


def values_n(x, n):
    out = []
    for _ in range(n):
        x = lcg(x)
        out.append(float((x >> 5) % 100))
    return out, x


def nice_max(v):
    if v <= 0:
        return 1.0
    p = 1.0
    while p > v:
        p *= 0.1
    while p * 10 <= v:
        p *= 10
    for m in (1, 2, 5, 10):
        if v <= m * p:
            return m * p
    return 10 * p


def frame(pdf, x, y, w, h, top, title):
    """Axes, four grid lines with labels and a title (y grows downward in fpdf2; x, y is the top-left corner)."""
    pdf.set_line_width(0.5)
    pdf.set_draw_color(204)
    pdf.set_font('Helvetica', size=7)
    pdf.set_text_color(77)
    for k in range(1, 5):
        gy = y + h - h * k / 4
        pdf.line(x, gy, x + w, gy)
        pdf.text(x - 28, gy + 2.5, ('%g' % (top * k / 4)))
    pdf.set_line_width(1.0)
    pdf.set_draw_color(0)
    pdf.line(x, y + h, x + w, y + h)
    pdf.line(x, y, x, y + h)
    pdf.set_text_color(0)
    pdf.set_font('Helvetica', 'B', 9)
    pdf.text(x, y - 8, title)


def bar_chart(pdf, x, y, w, h, vals, labels):
    top = nice_max(max(vals))
    frame(pdf, x, y, w, h, top, 'Units by month')
    gap = 6.0
    bw = (w - gap * (len(vals) + 1)) / len(vals)
    colors = [(51, 102, 179), (230, 128, 77), (77, 102, 77)]
    pdf.set_font('Helvetica', size=7)
    for i, v in enumerate(vals):
        bh = h * v / top
        bx = x + gap + i * (bw + gap)
        pdf.set_fill_color(*colors[i % 3])
        pdf.rect(bx, y + h - bh, bw, bh, style='F')
        pdf.text(bx, y + h - bh - 3, '%g' % v)
        pdf.text(bx, y + h + 10, labels[i])


def line_chart(pdf, x, y, w, h, series):
    top = nice_max(max(max(s) for s in series))
    frame(pdf, x, y, w, h, top, 'Latency trend')
    colors = [(217, 64, 51), (38, 153, 51)]
    for k, s in enumerate(series):
        dx = w / (len(s) - 1)
        pts = [(x + dx * i, y + h - h * v / top) for i, v in enumerate(s)]
        pdf.set_draw_color(*colors[k % 2])
        pdf.set_line_width(1.5)
        pdf.polyline(pts)
        pdf.set_fill_color(*colors[k % 2])
        for (px, py) in pts:
            pdf.circle(px, py, 1.8, style='F')


def write(path, pages):
    from fpdf import FPDF
    from fpdf.enums import TableCellFillMode
    pdf = FPDF(unit='pt', format='letter')
    pdf.set_margins(72, 72, 72)
    pdf.set_auto_page_break(True, margin=72)
    pdf.set_title('Benchmark report')
    pdf.set_author('exp.pdf bench')
    x = 12345
    for i in range(pages):
        title, x = words_n(x, 3)
        p1, x = paragraph(x)
        p2, x = paragraph(x)
        rows, x = table_rows(x)
        v1, x = values_n(x, 8)
        v2, x = values_n(x, 8)
        pdf.add_page()
        heading = 'Section %d: %s' % (i + 1, ' '.join(cap(t) for t in title))
        pdf.start_section(heading)
        pdf.set_font('Helvetica', 'B', 18)
        pdf.multi_cell(0, 22.5, heading)
        pdf.ln(6)
        pdf.set_font('Helvetica', size=11)
        pdf.multi_cell(0, 14.3, p1)
        pdf.ln(6)
        pdf.multi_cell(0, 14.3, p2)
        pdf.ln(6)
        pdf.set_font('Helvetica', size=9)
        with pdf.table(col_widths=(120, 60, 80, 208), width=468, line_height=11.25, cell_fill_color=242,
                       cell_fill_mode=TableCellFillMode.ROWS, text_align=('LEFT', 'RIGHT', 'RIGHT', 'LEFT')) as table:
            for r in [('Region', 'Units', 'Revenue', 'Notes')] + rows:
                row = table.row()
                for c in r:
                    row.cell(c)
        top = pdf.get_y() + 30
        if i % 2 == 0:
            bar_chart(pdf, 100, top, 380, 150, v1, ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug'])
        else:
            line_chart(pdf, 100, top, 380, 150, [v1, v2])
    pdf.output(path)


def read(path):
    from pypdf import PdfReader
    r = PdfReader(path)
    n = sum(len(p.extract_text()) for p in r.pages)
    print('pages %d chars %d' % (len(r.pages), n))


if __name__ == '__main__':
    if len(sys.argv) >= 3 and sys.argv[1] == 'write':
        write(sys.argv[2], int(sys.argv[3]) if len(sys.argv) > 3 else 200)
    elif len(sys.argv) >= 3 and sys.argv[1] == 'read':
        read(sys.argv[2])
    else:
        sys.exit('usage: pdf_report.py write OUT.pdf [PAGES] | read IN.pdf')
