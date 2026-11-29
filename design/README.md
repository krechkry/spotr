# Design

- `icons/*.svg` ikonky typů spotů (pin s kresbou překážky). Art je vyhrazený, viz `TRADEMARK.md`.
- `generate_icons.py` generuje ikonky a `preview.html`. Barvy, kategorie a kresby jsou na začátku souboru.
- `preview_template.html` šablona náhledové stránky (ukázková mapa se 4 stupni přiblížení).

Spuštění: `python3 design/generate_icons.py` (zároveň zkopíruje ikonky do asset katalogu appky `Spoty/Assets.xcassets/Pins/`)

Verze 3 (2026-11-29): siluety podle Krystofovy skici na jedné mřížce, pravidla kresby jsou v hlavičce `generate_icons.py`. Originál skici je v `SPOTY/assets/skici/` (mimo git). Písmo musí umět češtinu.
