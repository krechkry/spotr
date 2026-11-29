# Roadmap a aktuální stav

Poslední aktualizace: 2026-11-29. Tady je vždy aktuální stav a otevřené úkoly. Hotové věci jdou do [changelog.md](changelog.md).

## Stav
- [x] Workspace založený: repo, `CLAUDE.md`, `docs/`, složky `assets/`, `backups/`, `inbox/` (2026-11-29)
- [x] Zadání od Krystofa a research, návrh postupu v [navrh.md](navrh.md) (2026-11-29)
- [x] Ikonky verze 1 od Clauda: 10 typů ve 4 barvách + náhled mapy podle přiblížení v `design/` (2026-11-29)
- [x] Ikonky verze 3: siluety podle Krystofovy skici na jedné mřížce, se zemí a čárkovaným pohybem u gapu a wallridu, skica v `SPOTY/assets/skici/` (2026-11-29)
- [ ] **Čeká na Krystofa:** schválení směru a testovací data (viz "Co potřebuju od Krystofa" v [navrh.md](navrh.md))

## Vize
Mapa spotů pro BMX, skate, scoot a další street sporty. Spot vznikne z fotky na pár ťuků, má barvu podle typu, po ťuknutí ukáže fotku a popis, jde sdílet jako seznam a appka umí importovat Google mapy. Zdarma, jednoduše, komunitně, bez komerčního záměru. Podrobně v [navrh.md](navrh.md).

## Plán (návrh, čeká na schválení)
- **Fáze 0, příprava:** schválení směru, testovací data (mapa s 800 piny, BCN mapa), ověření limitů CloudKitu.
- **Fáze 1, "Moje mapa":** mapa s barevnými kategoriemi a ikonkami podle přiblížení, vzhled směr Waze (ztlumené Apple Maps + vlastní ikonky a animace), detail s fotkou, spot z fotky (v appce i Sdílet z Galerie), dolaďování pinu na satelitu, import (My Maps KML/KMZ, Google seznam, GPX/GeoJSON/CSV), filtry, navigace. Data jen v telefonu. První TestFlight.
- **Fáze 2, "Crew":** iCloud synchronizace, seznamy, sdílení seznamu odkazem, "Doplň fotky" z galerie k pinům.
- **Fáze 3, "Komunita":** veřejná databáze, hodnocení, zvýraznění Nové a Top, přezdívky, anonymní přidání, body, žebříčky přispěvatelů a odznaky, updaty stavu (stojí / zmetalovaný / zbouraný), nahlašování a moderace, App Store.
- **Fáze 4, "Otevřená data":** export GeoJSON (ODbL), web pro sdílené seznamy, případně Android.

## Otevřené otázky
- Navržené (čeká na souhlas): Apple Maps + CloudKit, iPhone napřed, iOS 17+, přihlášení přes iCloud bez registrace, výchozí soukromí spotů.
- Licence dat o spotech: návrh ODbL (jako OpenStreetMap)
- Jméno a ikona

## Backlog nápadů
- Úplně vlastní vzhled mapy (MapLibre + OpenFreeMap, zdarma), pokud ztlumené Apple Maps nebudou stačit
- "Hot" spoty (hodně aktivity za týden)
- Hromadné vytvoření spotů z výběru více fotek (spojení fotek do 30 m)
- Import cizí mapy s fotkami (BCN apod.), u cizích fotek upozornit na autorská práva
- Detail spotu: vyhazování (bust), nejlepší doba, povrch, krytý, osvětlený
- Inspirace: CityLegends (pěkně udělané, ale paywall), Vienna Spotmap (My Maps s legendou barev)
