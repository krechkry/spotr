# SPOTY

iPhone appka postavená na mapě pro freestyle sporty (BMX, skate, scoot, inline a další). Jezdci si na streetu hledají spoty, ukládají je a sdílí. Spoty má být volná, jednoduchá a funkční komunitní databáze spotů: bez komerčního záměru, přispívají všichni. Autor: Krystof (filmař, ne programátor).

Stav: fáze 1 "Moje mapa" běží, hotový krok 1.1 (mapa se spoty podle přiblížení). Začni v `docs/roadmap.md`. Návrh a research je v `docs/navrh.md`, ikonky v `design/`.

## Pravidla
- Krystof neprogramuje: vysvětluj jednoduše, česky. Nikdy nepoužívej em dash (dlouhou pomlčku), ani v kódu, commitech a textech.
- Nekomerční a komunitní: žádné reklamy, žádné předplatné, žádné zamčené funkce. Data o spotech patří komunitě.
- Repo je veřejné: žádná hesla, klíče, ceníky, kontakty ani osobní údaje.
- Soukromí jezdců: přesná poloha uživatele se nikdy neukládá ani nesdílí bez jeho výslovné akce.
- Kód je GPLv3. Jméno, ikona a art jsou vyhrazené (`TRADEMARK.md`).
- Po každé práci jasně řekni, jestli je build připravený (CI zelené), nebo ne.
- Nápady jdou do `docs/roadmap.md`, stavět až na požádání.

## Na konci každého úkolu
1. Commit a push.
2. Počkej na CI a řekni výsledek (až CI bude existovat).
3. Zápis do `docs/changelog.md` (co uvidí uživatel) a `docs/decisions.md` (co se rozhodlo, s datem), aktualizuj `docs/roadmap.md`.

## Kde co je
- `docs/roadmap.md` aktuální stav a otevřené úkoly (začni tady)
- `docs/navrh.md` zadání, research a plán po fázích
- `project.yml` popis Xcode projektu pro XcodeGen (samotný `Spoty.xcodeproj` se generuje a není v gitu)
- `Spoty/App` start appky a hlavní obrazovka, `Spoty/Model` spot ve SwiftData, typy a barvy, ukázkové spoty
- `Spoty/Map` mapa (`MKMapView`): shluky, tečky a ikonky podle přiblížení (`MapZoomLevel`)
- `Spoty/Spot` karta spotu
- `Spoty/Assets.xcassets/Pins` ikonky typů, generuje je `design/generate_icons.py` (needitovat ručně)
- `design/` ikonky a náhled mapy, `.github/workflows/build.yml` CI
- `docs/decisions.md` rozhodnutí s datem
- `docs/changelog.md` co uvidí uživatelé, pro What's New

Mimo git, vedle repa v `SPOTY/`: `assets/` (ikony, art, store obrázky), `backups/` (buildy, zálohy), `inbox/` (nápady, bugy, screenshoty, `inbox.md`).

## Jak buildit
Swift + SwiftUI, iOS 17+, jen iPhone. Bez externích knihoven. Xcode projekt se generuje z `project.yml` přes XcodeGen.

- Vygenerovat projekt (po každé změně `project.yml` nebo přidání souboru): `xcodegen generate`, pak otevřít `Spoty.xcodeproj`.
- Lokální build pro simulátor:
  `xcodebuild -project Spoty.xcodeproj -scheme Spoty -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath build/dd build`
- Spuštění v simulátoru: `xcrun simctl install booted build/dd/Build/Products/Debug-iphonesimulator/Spoty.app && xcrun simctl launch booted cz.krechler.spoty`
- Přehled všech ikonek (jen Debug): spustit s argumentem `-iconSheet`.
- Ikonky: po změně v `design/generate_icons.py` spustit `python3 design/generate_icons.py`, přepíše `design/icons`, `design/preview.html` i asset katalog appky. Apple kreslení SVG ignoruje `stroke-opacity`, export do appky proto poloprůhledné čáry předmíchá do plné barvy.
- Podpis: osobní tým patří do `Config/Local.xcconfig` (není v gitu), řádek `DEVELOPMENT_TEAM = ...`. Pro simulátor ani CI není potřeba.
- CI: GitHub Actions `Build iPhone app` (`.github/workflows/build.yml`) při každém pushi zbuildí appku pro simulátor bez podpisu. Stav: `gh run list --limit 3`.
- Bundle ID `cz.krechler.spoty`. TestFlight přijde v kroku 1.5, postup bude v `docs/app-store.md`.
