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
GROUND = 'stroke-width="3"'
SOLID = 'fill="{g}" stroke="{g}" stroke-width="2"'

# Typy: odstin barvy kategorie + kresba v boxu 48x48.
# Verze 2 (2026-11-29): podle Krystofovy skici, jednoduche siluety z boku.
TYPES = [
    {"id": "rail-flat", "name": "Rail rovný", "cat": "rail", "color": "#E8413A", "glyph": """
<path d="M4 17 H44"/><path d="M11 17 V32 M37 17 L38 32"/>"""},
    {"id": "rail-down", "name": "Rail nahoru/dolů", "cat": "rail", "color": "#B3261E", "glyph": """
<path d="M5 31 L43 11"/><path d="M13 27 V39 M30 18 V30"/>"""},
    {"id": "box-flat", "name": "Bedna", "cat": "box", "color": "#2F7DE1", "glyph": f"""
<rect x="9" y="23" width="30" height="12" rx="2" {SOLID}/><path d="M3 36 H45" stroke-width="2.5"/>"""},
    {"id": "box-down", "name": "Upledge / downledge", "cat": "box", "color": "#1A4FA8", "glyph": f"""
<path d="M8 35 L37 24 H40 V35 Z" {SOLID}/><path d="M3 36 H45" {GROUND}/>"""},
    {"id": "stairs", "name": "Schody", "cat": "drop", "color": "#F5C518", "glyph": """
<path d="M8 38 V33 H15 V27 H22 V21 H29 V15 H36 V10 H42"/>"""},
    {"id": "gap", "name": "Gap", "cat": "drop", "color": "#E0A100", "glyph": f"""
<path d="M2 26 H16 V38 H2 Z" {SOLID}/><path d="M32 20 H46 V38 H32 Z" {SOLID}/><path d="M2 39 H16 M32 39 H46" stroke-width="2.5"/>"""},
    {"id": "quarter", "name": "Transition", "cat": "trans", "color": "#9B4DDB", "glyph": f"""
<path d="M7 38 C22 38 28 30 28 10 H36 V38 Z" {SOLID}/><path d="M3 39 H45" {GROUND}/>"""},
    {"id": "bank", "name": "Bank", "cat": "trans", "color": "#A562E3", "glyph": f"""
<path d="M9 40 L36 9 V40" stroke-width="3.5"/><path d="M20 40 V28 M25 40 V22 M30 40 V16" stroke-width="2.5"/><path d="M2 40 H46" {GROUND}/>"""},
    {"id": "wallride", "name": "Wallride", "cat": "trans", "color": "#6E2FB0", "glyph": f"""
<path d="M5 39 Q19 38 27 27 V8 H37 V39 Z" {SOLID}/>"""},
    {"id": "other", "name": "Ostatní", "cat": "other", "color": "#7D8794", "glyph": """
<circle cx="12" cy="26" r="3.5" fill="{g}" stroke="none"/><circle cx="24" cy="26" r="3.5" fill="{g}" stroke="none"/><circle cx="36" cy="26" r="3.5" fill="{g}" stroke="none"/>"""},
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
