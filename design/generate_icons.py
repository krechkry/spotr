"""Generuje ikonky spotu (SVG) a nahledovou stranku.

Spusteni: python3 design/generate_icons.py
Vystup: design/icons/*.svg, design/preview.html (z design/preview_template.html)
a ikonky v asset katalogu appky Spotr/Assets.xcassets/Pins/pin-*.imageset (vektorove SVG).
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
    {"id": "other", "name": "Random jib", "color": "#7D8794"},
]

DARK_GLYPH = "#2A2100"  # na zlute je bila necitelna
# Pravidla kresby (verze 3, 2026-11-29). Ram 48x48, vse lezi na stejne mrizce:
# - sirka objektu x 8..40, zakladna y 36, nizke objekty nahoru do y 22, vysoke do y 12
# - hlavni objekt: cara 4 px nebo plna plocha, kulate konce a rohy
# - kontext (zem, schody pod railem): cara 3 px, 50 % pruhlednost, zem vzdy y 38 od x 4 do 44
# - pohyb (skok): carkovana cara 3 px + mala sipka, jen u gapu
GROUND = '<path d="M4 38 H44" stroke-width="3" stroke-opacity=".5"/>'
CTX = 'stroke-width="3" stroke-opacity=".5"'
SOLID = 'fill="{g}" stroke="{g}" stroke-width="2"'
MOVE = 'stroke-width="3" stroke-dasharray="4 4"'
HEAD = 'stroke-width="3"'

TYPES = [
    {"id": "rail-flat", "name": "Rail", "cat": "rail", "color": "#E8413A", "glyph": f"""
{GROUND}<path d="M9 22 H39"/><path d="M14 22 V36 M34 22 V36"/>"""},
    {"id": "rail-down", "name": "Uprail / downrail", "cat": "rail", "color": "#B3261E", "glyph": f"""
<path d="M4 38 H9 V34.5 H16.5 V31 H24 V27.5 H31.5 V24 H44" {CTX}/>
<path d="M9 25.4 L39 11.1"/><path d="M13 23.5 V34.5 M35 13 V24"/>"""},
    {"id": "box-flat", "name": "Bedna", "cat": "box", "color": "#2F7DE1", "glyph": f"""
{GROUND}<rect x="8" y="22" width="32" height="14" rx="1" {SOLID}/>"""},
    {"id": "box-down", "name": "Upledge / downledge", "cat": "box", "color": "#1A4FA8", "glyph": f"""
{GROUND}<path d="M8 36 V31 L40 20 V36 Z" {SOLID}/>"""},
    {"id": "manual-pad", "name": "Manual pad", "cat": "box", "color": "#5B9DF0", "glyph": f"""
{GROUND}<path d="M12 36 V29 H25 V22 H40 V36 Z" {SOLID}/>"""},
    {"id": "stairs", "name": "Schody", "cat": "drop", "color": "#F5C518", "glyph": f"""
{GROUND}<path d="M8 36 V30 H16 V24 H24 V18 H32 V12 H40"/>"""},
    {"id": "gap", "name": "Gap", "cat": "drop", "color": "#E0A100", "glyph": f"""
<path d="M4 38 H18 M30 38 H44" {CTX}/>
<rect x="7" y="22" width="11" height="14" rx="1" {SOLID}/><rect x="30" y="28" width="11" height="8" rx="1" {SOLID}/>
<path d="M12 17 Q24 3 36 22" {MOVE}/><path d="M30.4 19.8 L36 22 L36.2 15.9" {HEAD}/>"""},
    # Drop (2026-11-30): vysoka hrana, ze ktere se seskakuje dolu (sipka dolu, na rozdil od gapu jen jedna plocha).
    {"id": "drop", "name": "Drop", "cat": "drop", "color": "#FFD84A", "glyph": f"""
<path d="M4 38 H44" {CTX}/>
<rect x="5" y="14" width="15" height="22" rx="1" {SOLID}/>
<path d="M23 11 Q36 10 38 27" {MOVE}/><path d="M33.6 23.6 L38 28.5 L41.6 22.9" {HEAD}/>"""},
    {"id": "quarter", "name": "Transition", "cat": "trans", "color": "#9B4DDB", "glyph": f"""
{GROUND}<path d="M8 36 Q34 36 34 12 H40 V36 Z" {SOLID}/>"""},
    {"id": "bank", "name": "Bank", "cat": "trans", "color": "#A562E3", "glyph": f"""
{GROUND}<path d="M8 36 L40 12 V36 Z" {SOLID}/>"""},
    {"id": "wallride", "name": "Wallride", "cat": "trans", "color": "#6E2FB0", "glyph": f"""
{GROUND}<path d="M20 36 L34 12 H40 V36 Z" {SOLID}/>"""},
    # Curved wallride (2026-11-30): zakrivena zed, kus valce videny zevnitr (horni i dolni hrana se prohybaji),
    # carkovana jizda po zdi v barve pinu.
    {"id": "curved-wallride", "name": "Curved wallride", "cat": "trans", "color": "#C45BD9", "glyph": f"""
{GROUND}<path d="M8 31 Q24 41 40 31 V11 Q24 21 8 11 Z" {SOLID}/>
<path d="M12.5 21.5 Q24 31 35.5 21.5" stroke="{{c}}" {MOVE}/>"""},
    # Random jib: cokoli divneho na jizdu (socha, kameny, pneumatiky). Id zustava "other" kvuli ulozenym spotum.
    {"id": "other", "name": "Random jib", "cat": "other", "color": "#7D8794", "glyph": f"""
{GROUND}<circle cx="16" cy="27" r="8"/><path d="M27 36 L26 29 L30 20 L35.5 22 L40 30 V36 Z" {SOLID}/>"""},
]


def glyph_color(t):
    return DARK_GLYPH if t["cat"] == "drop" else "#FFFFFF"


def pin_svg(t):
    c, g = t["color"], glyph_color(t)
    glyph = t["glyph"].replace("{g}", g).replace("{c}", c).strip()
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 72 84">'
        '<ellipse cx="36" cy="79" rx="11" ry="3.2" fill="#000" fill-opacity=".22"/>'
        f'<path d="M26 61 L36 75 L46 61 Z" fill="{c}" stroke="#fff" stroke-width="4" stroke-linejoin="round"/>'
        f'<rect x="6" y="4" width="60" height="60" rx="20" fill="{c}" stroke="#fff" stroke-width="4"/>'
        f'<path d="M28 60 L36 71.5 L44 60 Z" fill="{c}"/>'
        f'<g transform="translate(12 8)" fill="none" stroke="{g}" stroke-width="4.5" '
        f'stroke-linecap="round" stroke-linejoin="round">{glyph}</g></svg>'
    )


def blend(fg, bg, alpha):
    """Barva fg s pruhlednosti alpha polozena na bg, jako jedna plna barva."""
    f = [int(fg[i:i + 2], 16) for i in (1, 3, 5)]
    b = [int(bg[i:i + 2], 16) for i in (1, 3, 5)]
    return "#" + "".join(f"{round(x * alpha + y * (1 - alpha)):02X}" for x, y in zip(f, b))


def asset_svg(t):
    """SVG pro appku. Apple kresleni SVG (CoreSVG) ignoruje stroke-opacity, proto se kontext
    (zem, schody pod railem) predmicha do plne barvy. Na pinu je pod nim vzdy plna barva typu."""
    ctx = blend(glyph_color(t), t["color"], 0.5)
    return pin_svg(t).replace('stroke-opacity=".5"', f'stroke="{ctx}"')


def export_assets():
    """Zkopiruje ikonky do asset katalogu appky jako vektorove SVG."""
    pins = HERE.parent / "Spotr" / "Assets.xcassets" / "Pins"
    if not pins.parent.exists():
        return
    pins.mkdir(exist_ok=True)
    (pins / "Contents.json").write_text(json.dumps(
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}, indent=2) + "\n")
    for t in TYPES:
        tid, svg = t["id"], asset_svg(t)
        d = pins / f"pin-{tid}.imageset"
        d.mkdir(exist_ok=True)
        (d / f"pin-{tid}.svg").write_text(svg + "\n")
        (d / "Contents.json").write_text(json.dumps({
            "images": [{"filename": f"pin-{tid}.svg", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"preserves-vector-representation": True},
        }, indent=2) + "\n")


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
    export_assets()
    print(f"{len(icons)} ikonek + preview.html")


if __name__ == "__main__":
    main()
