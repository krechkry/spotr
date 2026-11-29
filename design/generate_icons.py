"""Generuje ikonky spotu (SVG) a nahledovou stranku.

Spusteni: python3 design/generate_icons.py
Vystup: design/icons/*.svg a design/preview.html (z design/preview_template.html)
"""
import json
from pathlib import Path

HERE = Path(__file__).parent

# Kategorie: zakladni barva (z dalky jen tahle barva)
CATS = [
    {"id": "rail", "name": "Rail", "color": "#E8413A"},
    {"id": "box", "name": "Bedna", "color": "#2F7DE1"},
    {"id": "drop", "name": "Schody a gap", "color": "#F5C518"},
    {"id": "trans", "name": "Transition", "color": "#9B4DDB"},
    {"id": "other", "name": "Ostatní", "color": "#7D8794"},
]

DARK_GLYPH = "#2A2100"  # na zlute je bila necitelna
FAINT = 'stroke-width="3" stroke-opacity=".55"'
FILL = 'fill="{g}" fill-opacity=".24" stroke="none"'
DOTS = 'stroke-dasharray="5 5" stroke-width="3.5"'

# Typy: odstin barvy kategorie + kresba v boxu 48x48
TYPES = [
    {"id": "rail-flat", "name": "Rail rovný", "cat": "rail", "color": "#E8413A", "glyph": f"""
<path d="M4 41 H44" {FAINT}/>
<path d="M6 16 H42"/><path d="M12 16 V41 M36 16 V41"/>"""},
    {"id": "rail-down", "name": "Rail nahoru/dolů", "cat": "rail", "color": "#B3261E", "glyph": f"""
<path d="M4 42 H12 V35 H20 V28 H28 V21 H36 V14 H44" {FAINT}/>
<path d="M5 27 L43 5"/><path d="M15 21.2 V35 M33 10.8 V21"/>"""},
    {"id": "box-flat", "name": "Bedna rovná", "cat": "box", "color": "#2F7DE1", "glyph": f"""
<path d="M4 42 H44" {FAINT}/>
<path d="M6 22 H40 V38 H6 Z" {FILL}/>
<path d="M6 22 H40 V38 H6 Z"/><path d="M6 22 L12 15 H46 L40 22 M40 38 L46 31 V15"/>"""},
    {"id": "box-down", "name": "Bedna nahoru/dolů", "cat": "box", "color": "#1A4FA8", "glyph": f"""
<path d="M2 42 H46" {FAINT}/>
<path d="M4 38 V31 L42 11 V38 Z" {FILL}/>
<path d="M4 38 V31 L42 11 V38 Z"/><path d="M4 31 L9 26 L46 6 L42 11"/>"""},
    {"id": "stairs", "name": "Schody", "cat": "drop", "color": "#F5C518", "glyph": f"""
<path d="M4 42 V34 H14 V26 H24 V18 H34 V10 H44 V42 Z" {FILL}/>
<path d="M4 42 V34 H14 V26 H24 V18 H34 V10 H44"/><path d="M4 42 H44" {FAINT}/>"""},
    {"id": "gap", "name": "Gap", "cat": "drop", "color": "#E0A100", "glyph": f"""
<path d="M2 30 H16 V44 H2 Z M32 30 H46 V44 H32 Z" {FILL}/>
<path d="M2 30 H16 V44 M46 30 H32 V44"/>
<path d="M10 24 Q24 0 38 24" {DOTS}/><path d="M31.6 20.8 L38 24 L38.4 16.8"/>"""},
    {"id": "quarter", "name": "Rádius", "cat": "trans", "color": "#9B4DDB", "glyph": f"""
<path d="M4 42 C26 42 38 32 38 8 H44 V42 Z" {FILL}/>
<path d="M4 42 C26 42 38 32 38 8"/><path d="M35 8 H46"/><path d="M44 8 V42 M4 42 H44" {FAINT}/>"""},
    {"id": "bank", "name": "Bank", "cat": "trans", "color": "#A562E3", "glyph": f"""
<path d="M4 42 L44 16 V42 Z" {FILL}/>
<path d="M4 42 L44 16"/><path d="M44 16 V42 M4 42 H44" {FAINT}/>"""},
    {"id": "wallride", "name": "Wallride", "cat": "trans", "color": "#6E2FB0", "glyph": f"""
<path d="M34 44 L40 4 H46 V44 Z" {FILL}/>
<path d="M34 44 L40 4"/><path d="M2 44 H46" {FAINT}/>
<path d="M4 38 Q24 38 32 18" {DOTS}/><path d="M26.6 20.6 L32.5 16.5 L34 23.6"/>"""},
    {"id": "other", "name": "Ostatní", "cat": "other", "color": "#7D8794", "glyph": """
<path d="M24 5 L28.5 19.5 L43 24 L28.5 28.5 L24 43 L19.5 28.5 L5 24 L19.5 19.5 Z" fill="{g}" stroke="none"/>"""},
]


def glyph_color(t):
    return DARK_GLYPH if t["cat"] == "drop" else "#FFFFFF"


def pin_svg(t):
    c, g = t["color"], glyph_color(t)
    glyph = t["glyph"].replace("{g}", g).strip()
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 72 84">'
        '<ellipse cx="36" cy="79" rx="11" ry="3.2" fill="#000" fill-opacity=".22"/>'
        f'<path d="M26 61 L36 75 L46 61 Z" fill="{c}" stroke="#fff" stroke-width="4" stroke-linejoin="round"/>'
        f'<rect x="6" y="4" width="60" height="60" rx="20" fill="{c}" stroke="#fff" stroke-width="4"/>'
        f'<path d="M28 60 L36 71.5 L44 60 Z" fill="{c}"/>'
        '<path d="M16 20 Q17 11 27 10" fill="none" stroke="#fff" stroke-opacity=".35" stroke-width="3" stroke-linecap="round"/>'
        f'<g transform="translate(12 10)" fill="none" stroke="{g}" stroke-width="4.5" '
        f'stroke-linecap="round" stroke-linejoin="round">{glyph}</g></svg>'
    )


def main():
    out = HERE / "icons"
    out.mkdir(exist_ok=True)
    icons = {}
    for t in TYPES:
        svg = pin_svg(t)
        icons[t["id"]] = svg
        (out / f"{t['id']}.svg").write_text(svg + "\n")
    types = [{k: t[k] for k in ("id", "name", "cat", "color")} for t in TYPES]
    html = (HERE / "preview_template.html").read_text()
    html = html.replace("__ICONS__", json.dumps(icons, ensure_ascii=False))
    html = html.replace("__TYPES__", json.dumps(types, ensure_ascii=False))
    html = html.replace("__CATS__", json.dumps(CATS, ensure_ascii=False))
    (HERE / "preview.html").write_text(html)
    print(f"{len(icons)} ikonek + preview.html")


if __name__ == "__main__":
    main()
