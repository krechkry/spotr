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
    {"id": "other", "name": "Random jib", "color": "#4ADE80"},
    # Skateparky a pumptracky (2026-12-05): tlumene barvy (beton, hlina), at street spoty zustanou nejvic videt.
    {"id": "skatepark", "name": "Skatepark", "color": "#5E6B7A"},
    {"id": "pumptrack", "name": "Pumptrack", "color": "#A0622D"},
]

DARK_GLYPH = "#2A2100"  # na zlute je bila necitelna
# Random jib (od 2026-12-02 svetla zelena misto sede): bila je na ni slaba, symbol tmave zeleny.
GREEN_GLYPH = "#0F3D1F"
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
<path d="M9 25.4 L39 11.1"/><path d="M13 23.5 V33 M35 13 V22.5" stroke-linecap="butt"/>"""},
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
    {"id": "other", "name": "Random jib", "cat": "other", "color": "#4ADE80", "glyph": f"""
{GROUND}<circle cx="16" cy="27" r="8"/><path d="M27 36 L26 29 L30 20 L35.5 22 L40 30 V36 Z" {SOLID}/>"""},
    # Skatepark (2026-12-05): halfpipe z boku, dve rampy s plochou mezi nimi a coping nahore.
    {"id": "skatepark", "name": "Skatepark", "cat": "skatepark", "color": "#5E6B7A", "glyph": f"""
{GROUND}<path d="M6 36 V13 Q6 31 18 31 H30 Q42 31 42 13 V36 Z" {SOLID}/><path d="M4 12 H9 M39 12 H44"/>"""},
    # Pumptrack asfalt: plne vlny (boule za sebou) na zemi.
    {"id": "pumptrack-asphalt", "name": "Pumptrack asfalt", "cat": "pumptrack", "color": "#8A5226", "glyph": f"""
{GROUND}<path d="M5 36 C9 36 10 22 16 22 C22 22 21 31 24 31 C27 31 26 22 32 22 C38 22 39 36 43 36 Z" {SOLID}/>"""},
    # Pumptrack dirt: stejne plne vlny, v nich hlina (svetle tecky v barve pinu).
    {"id": "pumptrack-dirt", "name": "Pumptrack dirt", "cat": "pumptrack", "color": "#B0703A", "glyph": f"""
{GROUND}<path d="M5 36 C9 36 10 22 16 22 C22 22 21 31 24 31 C27 31 26 22 32 22 C38 22 39 36 43 36 Z" {SOLID}/>
<g fill="{{c}}" stroke="none"><circle cx="12" cy="32.5" r="1.7"/><circle cx="17.5" cy="27" r="1.7"/>
<circle cx="31" cy="28" r="1.7"/><circle cx="36" cy="33" r="1.7"/><circle cx="24" cy="34.5" r="1.4"/></g>"""},
    # Bikepark: dirt jump, odraz a dopad s carkovanym skokem (zatim pod pumptracky).
    {"id": "bikepark", "name": "Bikepark", "cat": "pumptrack", "color": "#7A4A1F", "glyph": f"""
{GROUND}<path d="M5 36 Q13 36 18 24 V36 Z" {SOLID}/><path d="M29 36 L31 27 Q37 29 43 36 Z" {SOLID}/>
<path d="M15 18 Q24 4 34 21" {MOVE}/><path d="M28.4 18.8 L34 21 L34.2 14.9" {HEAD}/>"""},
]


# Sporty (2026-12-01, prekreslene podle Krystofa): vlastni siluety pro vyber "Na cem jezdis?", Ucet,
# street knowledge a profil. Jen jedna barva (v appce jako sablona, barvu dava pouziti), mrizka 48x48:
# - objekt x 4..44, kola stoji kolem y 38, vysoke casti (riditka, bota) nahoru do y 7
# - trubky cara 3,2 az 3,8 px s kulatymi konci, gripy o kus silnejsi, plne plochy (deska, kolecka) s 2 px obrysem
# - zadna zem ani kontext, at jsou citelne i ve 14 bodech vedle textu
# Tvary: BMX jen riditka zepredu (rovne gripy, strme vzpery do U, pricka), skate deska z boku s trucky
# u konci, scoot tvar z prvni verze (Krystofovi se libil vic) s mensimi kolecky, osa kolecka v urovni
# desky jako u stunt scootu, MTB ikonka = les (tri smrky), inline brusle se 4 kolecky.
SPORT_FILL = 'fill="#000" stroke="#000" stroke-width="2"'


def _tree(cx, top, base, half):
    """Smrk ze tri pater s kmenem (MTB = les)."""
    h = base - top
    pts = [(cx, top), (cx + half * .5, top + h * .36), (cx + half * .28, top + h * .36), (cx + half * .78, top + h * .7),
           (cx + half * .5, top + h * .7), (cx + half, base), (cx - half, base), (cx - half * .5, top + h * .7),
           (cx - half * .78, top + h * .7), (cx - half * .28, top + h * .36), (cx - half * .5, top + h * .36)]
    d = "M" + " L".join(f"{round(x, 2):g} {round(y, 2):g}" for x, y in pts) + " Z"
    return f'<path d="{d}" fill="#000" stroke="#000" stroke-width="1.4"/><path d="M{cx} {base} V{base + 4.5}" stroke-width="3"/>'
SPORTS = [
    {"id": "bmx", "name": "BMX", "glyph": f"""
<path d="M4 15 H11 Q13.6 15 14.4 17.6 L18 29.8 Q19 32.6 21.6 32.6 H26.4 Q29 32.6 30 29.8 L33.6 17.6 Q34.4 15 37 15 H44" stroke-width="4"/>
<path d="M15.1 19.8 H32.9" stroke-width="3.2"/><path d="M4.6 15 H9.6 M38.4 15 H43.4" stroke-width="5.4"/>"""},
    {"id": "skate", "name": "Skate", "glyph": f"""
<path d="M4 21 Q5.5 27.5 10.5 27.5 H37.5 Q42.5 27.5 44 21" stroke-width="4"/>
<path d="M9.5 29.5 L11.2 32.3 H14.8 L16.5 29.5 Z M31.5 29.5 L33.2 32.3 H36.8 L38.5 29.5 Z" {SPORT_FILL}/>
<circle cx="13" cy="35.6" r="3.3" {SPORT_FILL}/><circle cx="35" cy="35.6" r="3.3" {SPORT_FILL}/>"""},
    {"id": "scoot", "name": "Scoot", "glyph": f"""
<rect x="7.5" y="33.5" width="23" height="3.5" rx="1.5" {SPORT_FILL}/>
<path d="M29 35.3 L36.6 30 M38.5 35.3 L34 11.5 M28.5 11.5 H39.5"/>
<circle cx="9.5" cy="35.3" r="3.5" {SPORT_FILL}/><circle cx="38.5" cy="35.3" r="3.5" {SPORT_FILL}/>"""},
    {"id": "inline", "name": "Inline", "glyph": f"""
<path d="M13 7 H25 L26 19 L35 21.5 Q41 23 41 28 V30 H11 L12 19 Z" {SPORT_FILL}/>
<path d="M11.5 33.5 H40.5"/>
<circle cx="14.5" cy="38.5" r="3.4" {SPORT_FILL}/><circle cx="22.5" cy="38.5" r="3.4" {SPORT_FILL}/>
<circle cx="30.5" cy="38.5" r="3.4" {SPORT_FILL}/><circle cx="38.5" cy="38.5" r="3.4" {SPORT_FILL}/>"""},
    # MTB (2026-12-01, Krystof): les se stromecky, ne kolo.
    {"id": "mtb", "name": "MTB", "glyph": _tree(24, 5, 34, 8.5) + _tree(9.5, 15, 34, 5.8) + _tree(38.5, 15, 34, 5.8)},
]


# Odznaky (2026-12-01, skilltree): kazdy odznak ma vlastni siluetu na mrizce 48x48, jako sporty
# sablona v jedne barve (v appce bila, na zlute tmava, na barevnem pinu). Diry (okno dodavky,
# pruhy kuzelu) jsou pres fill-rule evenodd, protoze sablona zna jen jednu barvu.
EO = 'fill-rule="evenodd"'


def _star(cx, cy, r1, r2, n=5):
    import math
    pts = []
    for i in range(2 * n):
        r = r1 if i % 2 == 0 else r2
        a = math.pi / n * i - math.pi / 2
        pts.append(f"{cx + r * math.cos(a):.1f} {cy + r * math.sin(a):.1f}")
    return "M" + " L".join(pts) + " Z"


def _rider(x, head_y, r, top, bottom, half):
    """Postava: hlava a ramena (crew)."""
    return (f'<circle cx="{x}" cy="{head_y}" r="{r}" {SPORT_FILL}/>'
            f'<path d="M{x - half} {bottom} Q{x - half} {top} {x} {top} Q{x + half} {top} {x + half} {bottom} Z" {SPORT_FILL}/>')


def _pin(x, y, r):
    """Maly pin: kolecko se spickou dolu, spicka v (x, y + 2r)."""
    return f'M{x} {y + 2 * r} L{x - r * 0.8:.1f} {y + r * 0.55:.1f} A{r} {r} 0 1 1 {x + r * 0.8:.1f} {y + r * 0.55:.1f} Z'


BADGES = [
    # Start: helma z boku se stitkem.
    {"id": "profile", "glyph": f"""
<path d="M7 33 Q7 12 26 11 Q41 11 42 29 V33 Z" {SPORT_FILL}/><path d="M32 13 L45 16.5" stroke-width="4"/>
<path d="M14 33 Q16 41 25 39" stroke-width="3"/>"""},
    # Crew: tri postavy, dve s plusem, pet ve dvou radach, rail se tremi jezdci.
    {"id": "crewUp", "glyph": _rider(10, 17, 4, 25, 38, 6) + _rider(24, 13, 4.6, 22, 38, 6.5) + _rider(38, 17, 4, 25, 38, 6)},
    {"id": "plusOne", "glyph": _rider(12, 18, 4.4, 27, 40, 7) + _rider(27, 18, 4.4, 27, 40, 7)
        + '<path d="M40 7 V19 M34 13 H46" stroke-width="3.6"/>'},
    {"id": "fullCrew", "glyph": _rider(17, 9, 3.2, 15.5, 24, 5) + _rider(31, 9, 3.2, 15.5, 24, 5)
        + _rider(10, 25, 3.6, 32, 42, 5.5) + _rider(24, 25, 3.6, 32, 42, 5.5) + _rider(38, 25, 3.6, 32, 42, 5.5)},
    {"id": "session", "glyph": f"""
<path d="M7 29 H41 M13 29 V40 M35 29 V40" stroke-width="4"/>
<circle cx="13" cy="18" r="4" {SPORT_FILL}/><circle cx="24" cy="12" r="4" {SPORT_FILL}/><circle cx="35" cy="18" r="4" {SPORT_FILL}/>"""},
    # Komunita navic (2026-12-01, build 11): jezdec s vlajkou (Zakladatel), tri prekryte kruhy crew
    # (Oblibenec: ve trech crew najednou).
    {"id": "founder", "glyph": _rider(14, 19, 4.4, 28, 41, 7.5) + f"""
<path d="M31 41 V7" stroke-width="3.4"/><path d="M32 8 H44 L40.5 13.5 L44 19 H32 Z" {SPORT_FILL}/>"""},
    {"id": "favorite", "glyph": f"""
<circle cx="24" cy="15.5" r="9.5" stroke-width="3.2"/><circle cx="14.5" cy="31.5" r="9.5" stroke-width="3.2"/><circle cx="33.5" cy="31.5" r="9.5" stroke-width="3.2"/>"""},
    # Cestovatel: fotka s pinem (prvni spot z galerie), tri piny na trase (mesta), pin daleko od
    # tecky (jina zeme), zemekoule (svetadily), dodavka (ikonka kategorie).
    {"id": "firstShot", "glyph": f"""
<path d="M28 33 H8 Q5 33 5 30 V11 Q5 8 8 8 H32 Q35 8 35 11 V14" stroke-width="3.2"/>
<path d="M9 28 L16 20 L21 25 L24 22" stroke-width="3"/>
<path d="{_pin(36, 21, 8)} M36 18.5 A3 3 0 1 0 36.01 18.5 Z" {SPORT_FILL} {EO}/>"""},
    {"id": "abroad", "glyph": f"""
<circle cx="9" cy="38" r="3.5" {SPORT_FILL}/><path d="M12 35 Q16 20 27 22" stroke-width="3" stroke-dasharray="3.5 3.5"/>
<path d="{_pin(35, 10, 8)}" {SPORT_FILL}/>"""},
    {"id": "continents", "glyph": f"""
<circle cx="24" cy="24" r="17" stroke-width="3.5"/><ellipse cx="24" cy="24" rx="7.5" ry="17" stroke-width="3"/>
<path d="M7 24 H41 M10 15 H38 M10 33 H38" stroke-width="2.6"/>"""},
    {"id": "tour", "glyph": f"""
<path d="M4 33 Q24 46 44 33" stroke-width="3" stroke-dasharray="3.5 3.5"/>
<path d="{_pin(9, 17, 5)}" {SPORT_FILL}/><path d="{_pin(24, 8, 5.5)}" {SPORT_FILL}/><path d="{_pin(39, 17, 5)}" {SPORT_FILL}/>"""},
    {"id": "longHaul", "glyph": f"""
<path d="M4 33 V17 Q4 12 9 12 H30 L39 21 Q44 22 44 27 V33 Z M30.5 15.5 H33 L37.5 21 H30.5 Z M9 16 H15 V22 H9 Z M18 16 H25 V22 H18 Z" {SPORT_FILL} {EO}/>
<circle cx="13" cy="36" r="5" {SPORT_FILL}/><circle cx="35" cy="36" r="5" {SPORT_FILL}/>"""},
    # Udrzbar: ukazatel vyplneni 6 z 6, tuzka, kuzel, fotak.
    {"id": "dialed", "glyph": f"""
<circle cx="24" cy="24" r="16" stroke-width="4.5" stroke-dasharray="14.8 2" stroke-linecap="butt"/>
<path d="M16 24.5 L22 30.5 L33 18" stroke-width="4.5"/>"""},
    {"id": "filledIn", "glyph": f"""
<path d="M9 39 L11 30 L31 10 Q33 8 35 10 L38 13 Q40 15 38 17 L18 37 Z" {SPORT_FILL}/>
<path d="M26 41 H42" stroke-width="3.5"/>"""},
    {"id": "statusCheck", "glyph": f"""
<path d="M19 7 H29 L36 36 H12 Z M16.4 17 H31.6 L32.8 22 H15.2 Z M14.2 26 H33.8 L35 31 H13 Z" {SPORT_FILL} {EO}/>
<path d="M6 39.5 H42" stroke-width="4.5"/>"""},
    {"id": "freshShot", "glyph": f"""
<path d="M5 16 Q5 13 8 13 H14 L17 8 H31 L34 13 H40 Q43 13 43 16 V37 Q43 40 40 40 H8 Q5 40 5 37 Z M24 18.5 A8 8 0 1 0 24.01 18.5 Z" {SPORT_FILL} {EO}/>
<circle cx="24" cy="26.5" r="3.6" {SPORT_FILL}/>"""},
    # Street knowledge: bedna se skokem, kamera VX, bedna s latkami, dve kola (dva sporty).
    {"id": "abd", "glyph": f"""
<path d="M4 39 H44" stroke-width="3"/><rect x="11" y="27" width="26" height="10" rx="1" {SPORT_FILL}/>
<path d="M9 21 Q24 4 39 21" stroke-width="3" stroke-dasharray="4 4"/>"""},
    {"id": "videoPart", "glyph": f"""
<path d="M5 19 Q5 16 8 16 H31 Q34 16 34 19 V36 Q34 39 31 39 H8 Q5 39 5 36 Z" {SPORT_FILL}/>
<path d="M34 22 H40 Q43 22 43 25 V30 Q43 33 40 33 H34 Z" {SPORT_FILL}/>
<path d="M10 16 V10 H28 V16 M14 10 L10 5" stroke-width="3.2"/>"""},
    {"id": "bedna", "glyph": f"""
<path d="M7 12 H41 V41 H7 Z M11.5 18 H36.5 V23.5 H11.5 Z M11.5 29.5 H36.5 V35 H11.5 Z" {SPORT_FILL} {EO}/>"""},
    {"id": "noLabels", "glyph": f"""
<circle cx="16" cy="24" r="11" stroke-width="3.5"/><circle cx="16" cy="24" r="2.6" {SPORT_FILL}/>
<path d="M16 13 V21.5 M16 26.5 V35 M5 24 H13.5 M18.5 24 H27" stroke-width="2"/>
<circle cx="37" cy="32" r="7.5" {SPORT_FILL}/>"""},
    # Sdileni: papirova vlastovka, mapa s pinem, pin s hvezdou, fotka s fajfkou.
    {"id": "passItOn", "glyph": f"""
<path d="M5 22 L43 7 L34 40 L23 30 L36 14 L19 27 Z" {SPORT_FILL}/>
<path d="M5 41 Q10 35 16 37" stroke-width="3" stroke-dasharray="3 3"/>"""},
    {"id": "onTheMap", "glyph": f"""
<path d="M5 13 L17 8 L31 13 L43 8 V36 L31 41 L17 36 L5 41 Z M17 8 V36 M31 13 V41" stroke-width="3"/>
<path d="{_pin(24, 11, 6.5)}" {SPORT_FILL}/>"""},
    {"id": "topSpot", "glyph": f"""
<path d="{_pin(24, 17, 13)} {_star(24, 17, 8, 3.4)}" {SPORT_FILL} {EO}/>"""},
    {"id": "guestShot", "glyph": f"""
<path d="M5 13 Q5 10 8 10 H35 Q38 10 38 13 V26 M28 37 H8 Q5 37 5 34 V13" stroke-width="3.2"/>
<path d="M9 33 L17 23 L23 29 L27 25 L31 30" stroke-width="3"/>
<path d="M37 25 A9 9 0 1 1 36.99 25 Z M31 34.5 L34.5 38 L41.5 31 L43.5 33 L34.5 42 L29 36.5 Z" {SPORT_FILL} {EO}/>"""},
]


# Jezdci (2026-12-01, build 11, pozy ve vzduchu od buildu 12): vychozi profilovka = postava na hlavnim
# sportu. Piktogram jako u crew odznaku (plna hlava, trup a koncetiny silnou carou s kulatymi konci),
# vozitko tenci carou ve stejnem tvaru jako ikonka sportu. Pozy podle obrysu z Krystofovych fotek (jen
# tvar, fotky nikdy do repa): BMX tabletop, scoot grind, skate ollie, inline grind na zabradli, MTB whip.
# Mrizka 48 x 48, vozitka natocena pres transform (Apple SVG ho umi).
LIMB = 'stroke-width="4.4"'
TORSO = 'stroke-width="5.6"'


def _head(x, y, r=3.9):
    return f'<circle cx="{x}" cy="{y}" r="{r}" {SPORT_FILL}/>'


_RIDER_BMX = """<circle cx="10" cy="36" r="6.5"/><circle cx="37" cy="36" r="6.5"/>
<path d="M10 36 L21 37 L32 26 M14 28 L21 37 M10 36 L14 28 H31 M37 36 L32 22 L31.5 17.5 M28.5 17.5 H34.5" stroke-width="2.8"/>"""
# MTB pri whipu: zadni kolo vytocene na bok (elipsa), predni natocene k divakovi, siroka riditka.
_RIDER_MTB = """<ellipse cx="10.5" cy="35" rx="4.2" ry="7" stroke-width="3.2"/><circle cx="37.5" cy="35" r="7" stroke-width="3.4"/>
<path d="M10.5 35 L23 35 L33 22 L18 23 L23 35 M10.5 35 L18 23 M37.5 35 L33.5 19 L35 16.5 M31 15.5 L39.5 17.5" stroke-width="2.8"/>"""

RIDERS = [
    # BMX tabletop: kolo ve vzduchu predkem trochu dolu, jezdec skrceny vodorovne nad nim.
    {"id": "bmx", "glyph": f"""
<g transform="translate(0 -5) rotate(8 24 36)">{_RIDER_BMX}</g>
{_head(34, 6.5)}<path d="M29 11.5 L18 14.5" {TORSO}/>
<path d="M29 12 L34 14.5" {LIMB}/><path d="M18 14.5 L26 21 L21 30.5" {LIMB}/>"""},
    # Skate ollie: deska nakloplna ve vzduchu, pokrcena kolena, ruce od tela.
    {"id": "skate", "glyph": f"""
<g transform="rotate(9 24 33)"><path d="M5.5 31 Q7 34.5 11 34.5 H37 Q41 34.5 42.5 31" stroke-width="3.4"/>
<path d="M9 36.1 L10.4 37.8 H13.6 L15 36.1 Z M33 36.1 L34.4 37.8 H37.6 L39 36.1 Z" {SPORT_FILL}/>
<circle cx="12" cy="39.5" r="2.4" {SPORT_FILL}/><circle cx="36" cy="39.5" r="2.4" {SPORT_FILL}/></g>
{_head(25, 5.5)}<path d="M24.5 11.5 L24 20" {TORSO}/>
<path d="M24.5 13 L15 17.5 L12 22 M24.5 13 L33 18 L37 22" {LIMB}/>
<path d="M24 20 L15.5 24 L16.5 29.5 M24 20 L32.5 26 L31.5 33.5" {LIMB}/>"""},
    # Scoot grind: zepredu stoji obema nohama na desce napric pres sikme zabradli, ruce siroko do stran,
    # riditka svisle vedle nej. Kolecka maji osu v urovni desky jako ikonka.
    {"id": "scoot", "glyph": f"""
<path d="M11 47 L31 36.5" stroke-width="2.6"/>
<rect x="8" y="36" width="31.5" height="3" rx="1.3" {SPORT_FILL}/>
<circle cx="9.5" cy="37.5" r="2.6" {SPORT_FILL}/><circle cx="39" cy="37.5" r="2.6" {SPORT_FILL}/>
<path d="M9.5 37.5 L9.5 20.5" stroke-width="3"/><path d="M4.5 20.5 H14.5" stroke-width="3"/>
{_head(25, 7.5)}<path d="M25 13.5 L25 24" {TORSO}/>
<path d="M25 14.5 L14 13 L5.5 10.5 M25 14.5 L36 13 L44.5 10.5" {LIMB}/>
<path d="M25 24 L19 29.5 L18.5 34 M25 24 L31 29.5 L32 34" {LIMB}/>"""},
    # Inline: grind na zabradli v podrepu, jedna ruka nahoru, druha do strany, pod botami rada 3 kolecek.
    {"id": "inline", "glyph": f"""
<path d="M3 42.5 L45 38.5 M10 41.8 V46.5" stroke-width="2.6"/>
{_head(24, 10)}<path d="M24 16 L25.5 25" {TORSO}/>
<path d="M24 17 L32 12 L33 5 M24 17 L14 20.5 L8 19" {LIMB}/>
<path d="M25.5 25 L17 27 L18.5 33 M25.5 25 L33 28.5 L30.5 32" {LIMB}/>
<path d="M13.5 34.5 H22 M26 33 H34.5" stroke-width="3.4"/>
<circle cx="14.3" cy="37.9" r="1.6" fill="#000" stroke="none"/><circle cx="17.8" cy="37.9" r="1.6" fill="#000" stroke="none"/><circle cx="21.3" cy="37.9" r="1.6" fill="#000" stroke="none"/>
<circle cx="26.8" cy="36.4" r="1.6" fill="#000" stroke="none"/><circle cx="30.3" cy="36.4" r="1.6" fill="#000" stroke="none"/><circle cx="33.8" cy="36.4" r="1.6" fill="#000" stroke="none"/>"""},
    # MTB whip: kolo ve vzduchu vytocene skoro na bok (zadek nahore vlevo, predek niz vpravo),
    # jezdec stoji v pedalech, trup predkloneny nad riditky, loket ven.
    {"id": "mtb", "glyph": f"""
<g transform="translate(0 -2) rotate(22 24 30)">{_RIDER_MTB}</g>
{_head(34.5, 5.5)}<path d="M30 10.5 L20.5 15.5" {TORSO}/>
<path d="M30 11 L36.5 10 L38.5 17.5" {LIMB}/><path d="M20.5 15.5 L27 23 L21.5 31.5" {LIMB}/>"""},
]


# Moderator (2026-12-06): podani rukou na oslavu, kdyz jezdec ziska moderaci. Dve ruce zvlast, v appce
# kazda jinou barvou a kazda vyjede ze sve strany, pak si potrasou. Obe ve stejnem ramu 48x48, at do
# sebe sednou. Prava ruka je vzadu (jeji palec lezi pres hrbet leve, konecky prstu vykukuji zespodu),
# leva vpredu s prsty ohnutymi pres dlan prave. Predlokti mirne do V, manzety oddelene mezerou.
_HS = "translate(24 24) scale(0.94) translate(-24 -27)"
MODERATOR = [
    {"id": "hand-right", "glyph": f"""
<g transform="{_HS} rotate(14 24 27)">
<path d="M40 18.5 H46.5 V34.5 H40 Z" fill="#000" stroke-width="1.6"/>
<path d="M38.5 18.5 H29 Q24.5 18.5 24.5 23 V30 Q24.5 34.5 29 34.5 H38.5 Z" fill="#000" stroke-width="1.6"/>
<path d="M34.5 19.5 Q28 15.2 18.5 16.8" stroke-width="3.6"/>
<path d="M27 34.6 Q20 36.6 14.5 35.4" stroke-width="3.2"/>
</g>"""},
    {"id": "hand-left", "glyph": f"""
<g transform="{_HS} rotate(-14 24 27)">
<path d="M1.5 19 H8 V35 H1.5 Z" fill="#000" stroke-width="1.6"/>
<path d="M9.6 20.2 H19 Q23 20.2 24 21.5 V33 H9.6 Z" fill="#000" stroke-width="1.6"/>
<path d="M21 22.4 H32.5 Q35.6 22.4 35.6 25.2 M21 26.5 H33.6 Q36.6 26.5 36.6 29.2 M21 30.6 H32 Q34.8 30.6 34.8 33" stroke-width="3"/>
</g>"""},
]


def sport_svg(t, color="#000"):
    glyph = t["glyph"].strip().replace("#000", color)
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 48 48">'
        f'<g fill="none" stroke="{color}" stroke-width="3.2" stroke-linecap="round" stroke-linejoin="round">'
        f'{glyph}</g></svg>'
    )


def export_templates(folder, prefix, items):
    """Sporty a odznaky do asset katalogu jako sablony (barvu jim dava appka)."""
    sports = HERE.parent / "Spotr" / "Assets.xcassets" / folder
    if not sports.parent.exists():
        return
    sports.mkdir(exist_ok=True)
    (sports / "Contents.json").write_text(json.dumps(
        {"info": {"author": "xcode", "version": 1}, "properties": {"provides-namespace": False}}, indent=2) + "\n")
    for t in items:
        sid = f"{prefix}-{t['id']}"
        d = sports / f"{sid}.imageset"
        d.mkdir(exist_ok=True)
        (d / f"{sid}.svg").write_text(sport_svg(t) + "\n")
        (d / "Contents.json").write_text(json.dumps({
            "images": [{"filename": f"{sid}.svg", "idiom": "universal"}],
            "info": {"author": "xcode", "version": 1},
            "properties": {"preserves-vector-representation": True, "template-rendering-intent": "template"},
        }, indent=2) + "\n")


def glyph_color(t):
    return {"drop": DARK_GLYPH, "other": GREEN_GLYPH}.get(t["cat"], "#FFFFFF")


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
    for t in SPORTS:
        (out / f"sport-{t['id']}.svg").write_text(sport_svg(t, "#222") + "\n")
    for t in BADGES:
        (out / f"badge-{t['id']}.svg").write_text(sport_svg(t, "#222") + "\n")
    for t in RIDERS:
        (out / f"rider-{t['id']}.svg").write_text(sport_svg(t, "#222") + "\n")
    for t in MODERATOR:
        (out / f"mod-{t['id']}.svg").write_text(sport_svg(t, "#222") + "\n")
    types = [{k: t[k] for k in ("id", "name", "cat", "color")} for t in TYPES]
    html = (HERE / "preview_template.html").read_text()
    html = html.replace("__ICONS__", json.dumps(icons, ensure_ascii=False))
    html = html.replace("__TYPES__", json.dumps(types, ensure_ascii=False))
    html = html.replace("__CATS__", json.dumps(CATS, ensure_ascii=False))
    (HERE / "preview.html").write_text(html)
    export_assets()
    export_templates("Sports", "sport", SPORTS)
    export_templates("Badges", "badge", BADGES)
    export_templates("Riders", "rider", RIDERS)
    export_templates("Moderator", "mod", MODERATOR)
    print(f"{len(icons)} ikonek + preview.html")


if __name__ == "__main__":
    main()
