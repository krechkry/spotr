# Roadmap a aktuální stav

Poslední aktualizace: 2026-11-30 (krok 1.5 hotový kromě nahrání do TestFlightu). Tady je vždy aktuální stav a otevřené úkoly. Hotové věci jdou do [changelog.md](changelog.md).

## Stav
- [x] Workspace založený: repo, `CLAUDE.md`, `docs/`, složky `assets/`, `backups/`, `inbox/` (2026-11-29)
- [x] Zadání od Krystofa a research, návrh postupu v [navrh.md](navrh.md) (2026-11-29)
- [x] Ikonky verze 1 od Clauda: 10 typů ve 4 barvách + náhled mapy podle přiblížení v `design/` (2026-11-29)
- [x] Ikonky verze 3: siluety podle Krystofovy skici na jedné mřížce, se zemí a čárkovanou dráhou skoku u gapu, skica v `SPOTR/assets/skici/` (2026-11-29)
- [x] Směr schválen: Apple Maps + CloudKit, napřed iPhone (2026-11-29)
- [ ] **Fáze 1 "Moje mapa" běží** (od 2026-11-29), hotové kroky 1.1 až 1.5. Zbývá první TestFlight (čeká na Krystofa) a jeho test na telefonu.
- [x] Testovací data (2026-11-29): Krystofova Google My Maps mapa, odkaz je v soukromém `SPOTR/inbox/inbox.md` (mimo git). Nic dalšího nepřijde, BCN mapa nebude.

## Fáze 1 "Moje mapa" po krocích
Každý krok zhruba na jednu session. Data jsou zatím jen v telefonu (SwiftData).

- [x] **1.1 Základ appky a mapa** (2026-11-29): Xcode projekt (SwiftUI, iOS 17+, iPhone), model spotu ve SwiftData, ukázkové spoty v Praze a Brně, ztlumená Apple mapa bez obchodů a restaurací, zobrazení podle přiblížení (shluky s barevným koláčem a počtem, tečky, ikonky), ťuk na pin otevře kartu s typem a popisem, CI build pro simulátor.
- [x] **1.2 Detail spotu** (2026-11-29): karta zespodu s fotkou nahoře (posouvání mezi fotkami), název, typy, popis, vyhazování, nejlepší doba, tlačítka Navigovat (Apple/Google Maps), Sdílet a Upravit, úprava a smazání spotu, víc typů u jednoho spotu. Fotky v telefonu jako soubory (1600 px + náhled 300 px, bez GPS), přidání přes systémový výběr fotek.
- [x] **1.3 Spot z fotky** (2026-11-29): tlačítko + vpravo dole (Z fotky / Pin na mapě), výběr fotky bez přístupu ke galerii, GPS z fotky, satelitní mapa s pinem uprostřed (posouvá se mapa), výběr typu, nepovinný název (návrh: typ + ulice) a popis, uložení. Bez GPS nebo bez fotky: mapa začne tam, kde byla hlavní mapa, hledání adresy, tlačítko Moje poloha. Share Extension "Sdílet > Spotr" z Galerie předá fotku appce a ta otevře stejné doladění pinu. Po uložení se mapa posune na nový spot a otevře se jeho karta.
- [x] **1.4 Import** (2026-11-29): + > Import mapy. Odkaz na Google My Maps (appka stáhne KMZ export i s fotkami), soubory KML, KMZ, GPX, GeoJSON, CSV, "Otevřít ve Spotr" ze Souborů. Kontrola před uložením: vrstvy a barvy na typy (nebo neimportovat), typ z názvu, duplicity do 25 m (sloučit / přeskočit), smazání ukázkových spotů. Fotky se stahují na pozadí. Zdroj importu u spotu. Seznam uložených míst z Google Map experimentálně. Unit testy a testy v CI.
- [x] **1.5 Filtry a příprava buildu** (2026-11-30): lišta filtru nahoře (kategorie na ťuk, "Jen moje"), celý filtr s typy, počty a zdroji, "Zobrazeno X z Y" se zrušením, pracovní ikona appky, ověřený build pro iPhone (s podpisem, bez registrace u Applu), postup a texty pro TestFlight v `docs/app-store.md`.
- [ ] **1.5b První TestFlight:** Krystof založí appku v App Store Connect a řekne OK, pak archiv a nahrání podle `docs/app-store.md`.

Poznámky z kroku 1.1:
- Hranice přiblížení (shluky / tečky / ikonky) jsou odhad, doladit na Krystofových 800 pinech.
- Popisky mapy jsou v jazyce telefonu (v simulátoru anglicky "Prague"), na českém telefonu česky.
- Ikonka appky: pracovní od kroku 1.5.

Poznámky z kroku 1.2:
- Ověřeno v simulátoru: karta, úprava a uložení, přidání a odebrání fotky, posouvání fotek, smazání, nabídky Navigovat a Sdílet, převod starých dat.
- Fotka na kartě se zatím nedá otevřít přes celou obrazovku a fotky nejde přeřadit (titulní je první přidaná). Kandidáti do dalších kroků.
- Spoty se zatím nedají přidávat (to je krok 1.3), takže úprava jde vyzkoušet na ukázkových spotech.

Poznámky z kroku 1.3:
- Ověřeno v simulátoru (iPhone 17, iOS 27.2): fotka s GPS (spot uložený přesně na poloze z fotky, uložená kopie fotky bez GPS, dočasný originál smazaný), fotka bez GPS, pin bez fotky, hledání adresy, Moje poloha (simulovaná), z výšky města jde jen přiblížit, ne uložit. "Sdílet > Spotr" z appky Fotky v simulátoru prošel celý: extension dostala GPS, předala fotku přes App Group, otevřela Spotr a ten ukázal pin na místě z fotky.
- **Na telefonu ověřit (Krystof):**
  1. V Xcode u targetů Spotr i SpotrShare v "Signing & Capabilities" je vybraný tvůj tým a App Group `group.cz.krechler.spotr` je zaškrtnutá (Xcode ji při prvním buildu sám zaregistruje, nic se neplatí).
  2. Galerie > fotka ze spotu > Sdílet > Spotr: otevře se Spotr s pinem na místě fotky? (Hlavní otázka: dostane extension na telefonu GPS. V sdílení je nahoře "Location Included" / "Poloha zahrnuta", v Možnostech jde vypnout.)
  3. Přepne se to do appky samo? Kdyby ne, extension ukáže "Otevři appku Spotr" a fotka počká, appka si ji vezme při otevření.
  4. Tlačítko + > Z fotky: pin sedí na místě fotky (u fotek z iCloudu to může chvilku trvat, než se stáhnou).
- Share Extension otevírá appku obejitím přes systém (oficiálně to Apple u sdílení nepodporuje, používá to ale hodně appek). Kdyby to App Review vadilo, zůstane záloha: fotka počká a appka si ji vezme při otevření.
- Ikona v nabídce Sdílet: od kroku 1.5 má Spotr pracovní ikonu.

Poznámky z kroku 1.4:
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) na Krystofově testovací mapě: krátký odkaz i odkaz na viewer, 430 spotů, typ poznaný z názvu u 400, převod žluté vrstvy na typ, smazání ukázkových spotů, všech 450 fotek staženo (i po zavření appky uprostřed stahování pokračuje), druhý import stejné mapy = 430 sloučených, žádný nový spot ani fotka navíc. Soubory KMZ s fotkou uvnitř a CSV z českého Excelu přes `-importFile`, výběr souboru se otevírá. Testy: 17 unit testů zeleně lokálně i v CI.
- Krystofova mapa má 430 spotů, ne 800. Shluky, tečky a ikonky na nich dávají smysl, hranice přiblížení zůstaly. Přibylo slučování překrývajících se ikonek zblízka a výběr ze spotů na jednom místě.
- **Seznam uložených míst z Google Map není ověřený na skutečném seznamu** (neměl jsem žádný veřejný odkaz). Kód je hotový a izolovaný, otestovaný na vymyšlené odpovědi. Když to s tvým odkazem nepůjde, appka ukáže hlášku a doporučí My Maps. **Krystofe, pošli do inboxu odkaz na nějaký svůj sdílený seznam z Google Map (Uložené > seznam > Sdílet), ověřím to.**
- "Otevřít ve Spotr" ze Souborů a z jiných appek je nastavené (typy souborů v `Spotr/Info.plist`), v simulátoru ověřené jen přes testovací argument. Na telefonu vyzkoušet: v Souborech podržet KMZ / KML > Sdílet > Spotr.
- Na telefonu vyzkoušet (Krystof): + > Import mapy > vložit odkaz na tvou mapu > Importovat. Sedí typy? Co je špatně, napiš do inboxu (typ se dá opravit u spotu).
- Typ z názvu je odhad podle slov (anglicky i česky). Kdo pojmenuje spot jinak, dostane Ostatní, jde to změnit u spotu.
- Nápad do budoucna: "Sdílet > Spotr" i pro odkaz z Google Map (teď Sdílet bere jen fotky), hromadná změna typu po importu.

Poznámky z kroku 1.5:
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) na naimportované testovací mapě (416 spotů): čip Rail (118 z 416), přidání části kategorie Schody v celém filtru (212 z 416, žlutý okraj na čipu), "Zrušit filtr". 23 unit testů (6 nových na filtr) zeleně.
- Build pro iPhone prošel bez podpisu (Release) i s podpisem tvého týmu (Debug). Postup v `docs/app-store.md`.
- Ikona je pracovní (bílý pin s railem na modrém), finální art je otevřená otázka.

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
- Krok 1.5: "Jen moje" teď jen skryje ukázkové spoty (jiné cizí spoty ve fázi 1 nejsou). Stačí, nebo má znamenat "jen spoty, které jsem přidal v appce" (bez importu)? To jde i teď přes celý filtr > Odkud.
- Krok 1.5: má si appka filtr pamatovat i po zavření? Teď se po spuštění ukáže vše.
- Krok 1.5: líbí se ti pracovní ikona (bílý pin s railem na modrém), nebo máš vlastní nápad nebo skicu?
- Krok 1.4: hodí se ti, že appka typ pozná z názvu spotu (rail, ledge, stairs...)? Na tvé mapě to vyšlo u 400 ze 430.
- Krok 1.4: duplicity jsou výchozí "Sloučit". Chceš radši výchozí "Přeskočit"?
- Krok 1.4: žlutá barva ve tvé mapě jsou skateparky a haly (14). Spotr je jen street, proto jde u skupiny zvolit "Neimportovat". Mají se skateparky v appce úplně ignorovat, nebo je chceš mít jako Ostatní?
- Krok 1.3: stačí "Pin na mapě" a "Z fotky" pod jedním tlačítkem +, nebo chceš "Z fotky" na jeden ťuk (a pin bez fotky schovat jinam)?
- Krok 1.3: když nevybereš typ, spot se uloží jako "Ostatní". Chceš radši, aby výběr typu byl povinný?
- Krok 1.3: na mapě dolaďování jsou vidět i ostatní spoty (barevné tečky), ať nevznikají duplicity. Chceš i upozornění "kousek odsud už spot je"?
- Krok 1.2: stačí jako "štítky" typy spotu, nebo chceš i vlastní štítky (třeba "krytý", "osvětlený", "hladký povrch")? Zatím jsou jen typy, povrch, krytý a osvětlený jsou v backlogu.
- Krok 1.2: líbí se ti karta na půl obrazovky s fotkou nahoře, nebo radši menší kartu, která ukáže jen název a typ a fotku až po vytažení?
- Licence dat o spotech: návrh ODbL (jako OpenStreetMap)
- Před vydáním ověřit, že jméno Spotr není v App Storu obsazené.

## Backlog nápadů
- Úplně vlastní vzhled mapy (MapLibre + OpenFreeMap, zdarma), pokud ztlumené Apple Maps nebudou stačit
- "Hot" spoty (hodně aktivity za týden)
- Hromadné vytvoření spotů z výběru více fotek (spojení fotek do 30 m), i přes Sdílet s víc fotkami (teď Sdílet bere jednu fotku)
- "Doplň fotky" k pinům bez fotky (fáze 2)
- Import cizí mapy s fotkami (BCN apod.), u cizích fotek upozornit na autorská práva
- Detail spotu: povrch, krytý, osvětlený (vyhazování a nejlepší doba jsou hotové v 1.2)
- Fotka spotu přes celou obrazovku, přeřazení fotek
- Inspirace: CityLegends (pěkně udělané, ale paywall), Vienna Spotmap (My Maps s legendou barev)
