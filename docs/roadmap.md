# Roadmap a aktuální stav

Poslední aktualizace: 2026-11-29 (krok 1.2 hotový). Tady je vždy aktuální stav a otevřené úkoly. Hotové věci jdou do [changelog.md](changelog.md).

## Stav
- [x] Workspace založený: repo, `CLAUDE.md`, `docs/`, složky `assets/`, `backups/`, `inbox/` (2026-11-29)
- [x] Zadání od Krystofa a research, návrh postupu v [navrh.md](navrh.md) (2026-11-29)
- [x] Ikonky verze 1 od Clauda: 10 typů ve 4 barvách + náhled mapy podle přiblížení v `design/` (2026-11-29)
- [x] Ikonky verze 3: siluety podle Krystofovy skici na jedné mřížce, se zemí a čárkovanou dráhou skoku u gapu, skica v `SPOTR/assets/skici/` (2026-11-29)
- [x] Směr schválen: Apple Maps + CloudKit, napřed iPhone (2026-11-29)
- [ ] **Fáze 1 "Moje mapa" běží** (od 2026-11-29), hotové kroky 1.1 a 1.2, další je 1.3 Spot z fotky
- [x] Testovací data (2026-11-29): Krystofova Google My Maps mapa, odkaz je v soukromém `SPOTR/inbox/inbox.md` (mimo git). Nic dalšího nepřijde, BCN mapa nebude.

## Fáze 1 "Moje mapa" po krocích
Každý krok zhruba na jednu session. Data jsou zatím jen v telefonu (SwiftData).

- [x] **1.1 Základ appky a mapa** (2026-11-29): Xcode projekt (SwiftUI, iOS 17+, iPhone), model spotu ve SwiftData, ukázkové spoty v Praze a Brně, ztlumená Apple mapa bez obchodů a restaurací, zobrazení podle přiblížení (shluky s barevným koláčem a počtem, tečky, ikonky), ťuk na pin otevře kartu s typem a popisem, CI build pro simulátor.
- [x] **1.2 Detail spotu** (2026-11-29): karta zespodu s fotkou nahoře (posouvání mezi fotkami), název, typy, popis, vyhazování, nejlepší doba, tlačítka Navigovat (Apple/Google Maps), Sdílet a Upravit, úprava a smazání spotu, víc typů u jednoho spotu. Fotky v telefonu jako soubory (1600 px + náhled 300 px, bez GPS), přidání přes systémový výběr fotek.
- [ ] **1.3 Spot z fotky:** výběr fotky v appce (PhotosPicker), GPS z fotky, satelitní mapa na dolaďování pinu, výběr typu, uložení do 10 vteřin. Share Extension "Sdílet > Spotr" z Galerie (na zařízení ověřit, jestli dostane GPS). Bez GPS ruční pin nebo hledání adresy.
- [ ] **1.4 Import:** Google My Maps (KML/KMZ, i s fotkami a barvami vrstev, převod barev na typy), seznam uložených míst z Google Maps přes sdílecí odkaz (experimentální, izolovaný modul), GPX, GeoJSON, CSV. Sloučení duplicit do 25 m. Zdroj importu se ukládá. Testovat na Krystofově My Maps mapě (odkaz v `SPOTR/inbox/inbox.md`, do repa ho nedávat), import přes export KML/KMZ.
- [ ] **1.5 Filtry a první TestFlight:** filtr kategorií a typů nahoře, "jen moje", ikona appky (zatím pracovní), texty pro TestFlight, build a nahrání do TestFlightu podle `docs/app-store.md` (vznikne v tomhle kroku).

Poznámky z kroku 1.1:
- Hranice přiblížení (shluky / tečky / ikonky) jsou odhad, doladit na Krystofových 800 pinech.
- Popisky mapy jsou v jazyce telefonu (v simulátoru anglicky "Prague"), na českém telefonu česky.
- Ikonka appky zatím chybí.

Poznámky z kroku 1.2:
- Ověřeno v simulátoru: karta, úprava a uložení, přidání a odebrání fotky, posouvání fotek, smazání, nabídky Navigovat a Sdílet, převod starých dat.
- Fotka na kartě se zatím nedá otevřít přes celou obrazovku a fotky nejde přeřadit (titulní je první přidaná). Kandidáti do dalších kroků.
- Spoty se zatím nedají přidávat (to je krok 1.3), takže úprava jde vyzkoušet na ukázkových spotech.

Drobnosti, které se vejdou do kroků podle místa: animace "doskočení" pinu, haptika, poloha uživatele na mapě (jen po povolení, nikam se neukládá), navigace.

## Vize
Mapa spotů pro BMX, skate, scoot a další street sporty. Spot vznikne z fotky na pár ťuků, má barvu podle typu, po ťuknutí ukáže fotku a popis, jde sdílet jako seznam a appka umí importovat Google mapy. Zdarma, jednoduše, komunitně, bez komerčního záměru. Podrobně v [navrh.md](navrh.md).

## Plán
- **Fáze 0, příprava:** schválení směru, testovací data (Krystofova My Maps mapa, hotovo), ověření limitů CloudKitu.
- **Fáze 1, "Moje mapa":** mapa s barevnými kategoriemi a ikonkami podle přiblížení, vzhled směr Waze (ztlumené Apple Maps + vlastní ikonky a animace), detail s fotkou, spot z fotky (v appce i Sdílet z Galerie), dolaďování pinu na satelitu, import (My Maps KML/KMZ, Google seznam, GPX/GeoJSON/CSV), filtry, navigace. Data jen v telefonu. První TestFlight.
- **Fáze 2, "Crew":** iCloud synchronizace, seznamy, sdílení seznamu odkazem, "Doplň fotky" z galerie k pinům.
- **Fáze 3, "Komunita":** veřejná databáze, hodnocení, zvýraznění Nové a Top, přezdívky, anonymní přidání, body, žebříčky přispěvatelů a odznaky, updaty stavu (stojí / zmetalovaný / zbouraný), nahlašování a moderace, App Store.
- **Fáze 4, "Otevřená data":** export GeoJSON (ODbL), web pro sdílené seznamy, případně Android.

## Otevřené otázky
- Krok 1.2: stačí jako "štítky" typy spotu, nebo chceš i vlastní štítky (třeba "krytý", "osvětlený", "hladký povrch")? Zatím jsou jen typy, povrch, krytý a osvětlený jsou v backlogu.
- Krok 1.2: líbí se ti karta na půl obrazovky s fotkou nahoře, nebo radši menší kartu, která ukáže jen název a typ a fotku až po vytažení?
- Licence dat o spotech: návrh ODbL (jako OpenStreetMap)
- Ikona appky (jméno je rozhodnuté: Spotr)
- Před vydáním ověřit, že jméno Spotr není v App Storu obsazené.

## Backlog nápadů
- Úplně vlastní vzhled mapy (MapLibre + OpenFreeMap, zdarma), pokud ztlumené Apple Maps nebudou stačit
- "Hot" spoty (hodně aktivity za týden)
- Hromadné vytvoření spotů z výběru více fotek (spojení fotek do 30 m)
- Import cizí mapy s fotkami (BCN apod.), u cizích fotek upozornit na autorská práva
- Detail spotu: povrch, krytý, osvětlený (vyhazování a nejlepší doba jsou hotové v 1.2)
- Fotka spotu přes celou obrazovku, přeřazení fotek
- Inspirace: CityLegends (pěkně udělané, ale paywall), Vienna Spotmap (My Maps s legendou barev)
