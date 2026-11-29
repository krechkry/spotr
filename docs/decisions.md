# Rozhodnutí

Nejnovější nahoře. Formát: datum, rozhodnutí, proč.

## 2026-11-29
- **Krok 1.2 Detail spotu (rozhodl Claude, Krystof spal, může změnit):**
  - Karta se otevírá na půl obrazovky (vejde se fotka, název, typy a tlačítka), vytažením je přes celou. Mapa jde pod kartou dál posouvat a ťukat na jiné spoty. Karta má plné bílé pozadí, ne průhledné sklo z iOS 26, aby mapa neprosvítala pod textem.
  - "Štítky" na kartě jsou zatím typy spotu (hlavní sytě, další jemněji). Volné vlastní štítky nejsou, viz otázka v roadmap.
  - Víc typů: starý `typeRaw` zůstává hlavním typem (ten je na mapě), další typy jsou v novém seznamu `extraTypesRaw`. Nové vlastnosti (`extraTypesRaw`, `bustRaw`, `bestTime`, `photoIDs`) mají výchozí hodnotu, takže se stará data převedou sama. Ověřeno na datech z kroku 1.1.
  - Vyhazování má 4 stavy: nevím (výchozí), v pohodě, občas, vyhazují hned. Ukládá se jako text.
  - Fotky jsou soubory v `Application Support/SpotPhotos` (ne v databázi): zmenšená kopie 1600 px a náhled 300 px, JPEG. Obě vznikají novým překreslením, takže v nich nejsou metadata ani GPS (ověřeno na testovací fotce s GPS). Ve fázi 2 se fotky přidají k iCloudu jako soubory.
  - Fotky se vybírají přes systémový výběr (PhotosPicker), appka nežádá o přístup ke galerii. Najednou jde vybrat až 10 fotek. První fotka je titulní.
  - Navigovat: Apple Maps přes systém, Google Maps přes veřejný odkaz `google.com/maps/dir` (otevře appku Google Maps, když je v telefonu, jinak web). Bez SDK a bez nastavování.
  - Sdílet: text s názvem, typem a odkazem `maps.apple.com` na polohu spotu. Odkaz otevře každý, i bez Spotr.
  - Smazání spotu je v úpravě dole, s potvrzením. Smaže i fotky spotu z telefonu.
  - Úprava pracuje s kopií, do spotu se zapíše až po Uložit. Zrušit vrátí vše a smaže fotky přidané v té úpravě.
  - Pro testování v simulátoru: argument `-openFirstSpot` (jen Debug) rovnou otevře kartu.
- **Repo a složky přejmenované na spotr:** GitHub `krechkry/spotr` (staré adresy `krechkry/spoty` GitHub přesměruje), na disku `CLAUDE AI/SPOTR/spotr` a vedle něj `assets/`, `backups/`, `inbox/`. Staré cesty `SPOTY` a `SPOTR/spoty` zůstávají jako symlinky, aby nespadly rozběhnuté sessions. Až nebudou potřeba, přesunou se do `_to_delete/`.
- **Appka se jmenuje Spotr** (místo pracovního Spoty). Změněné je jméno na telefonu, bundle ID `cz.krechler.spotr` (zatím nikde neregistrované, takže změna nic nestojí), Xcode projekt a složka kódu `Spotr/`, README a `TRADEMARK.md`. GitHub repo a složky na disku přejmenované hned potom (viz výš).
- **Fáze 1 rozdělená na 5 kroků** (mapa, detail, spot z fotky, import, filtry a TestFlight), každý zhruba na jednu session. Viz roadmap.
- **Mapa přes `MKMapView`, ne SwiftUI `Map`.** SwiftUI mapa v iOS 17 neumí shlukování, `MKMapView` ho umí nativně a zvládne tisíce spotů.
- **Hranice přiblížení:** výřez vyšší než asi 5,5 km = shluky, 1,5 až 5,5 km = tečky, nižší než 1,5 km = ikonky. Doladí se podle skutečných dat. Tečky a shluky mají barvu kategorie, ikonky odstín typu.
- **Ikonky v appce jako vektorové SVG v asset katalogu**, generované stejným skriptem jako náhled (`design/generate_icons.py`), aby byl jeden zdroj pravdy. Apple kreslení SVG neumí poloprůhledné čáry, proto se pro appku předmíchají do plné barvy (vzhled stejný jako v náhledu).
- **Xcode projekt přes XcodeGen** (`project.yml`), `.xcodeproj` není v gitu. Stejně jako Bombocut. Bundle ID `cz.krechler.spoty`.
- **Ukázkové spoty** (asi 60 v Praze a Brně, náhodně rozházené, ne skutečné spoty) se vloží při prvním spuštění a mají značku `isSample`, aby šly později hromadně smazat.
- **Typ spotu se ukládá jako text** (`rail-down` apod., stejné id jako ikonka), aby přidání nového typu nerozbilo uložená data.
- **Směr schválen:** Apple Maps (MapKit) + iCloud (CloudKit), napřed iPhone, iOS 17+, přihlášení přes iCloud bez registrace. Nový i importovaný spot je výchozí soukromý, zveřejňuje se ručně. Začíná fáze 1 "Moje mapa".
- **Ikonky verze 3:** jednotná mřížka a pravidla (stejná šířka objektů, stejná základna, čára 4 px, kontext 3 px poloprůhledně, dráha skoku u gapu čárkovaně). Hravost z verze 1 (zem, schody pod railem, dráha skoku) zůstává, lesk a 3D pryč. Wallride je hodně nahnutá plocha bez šipky, aby se nepletl s transition ani bankem. Pravidla jsou v `design/generate_icons.py`.
- **Ikonky verze 2 podle Krystofovy skici:** jednoduché siluety překážek z boku, bez efektů. Verze 1 byla "moc crazy".
- **Písmo musí umět češtinu.** Fredoka nemá ů, ř, ž, proto pryč. V náhledu Nunito, v appce systémové SF Pro Rounded.
- **Ikonky:** první verzi dělá Claude (`design/`), Krystof pošle skici a podle nich se překreslí.
- **Jen street spoty.** Skateparky a DIY v appce nebudou.
- **Typy spotů:** 4 barevné kategorie (rail červená, bedna modrá, schody a gap žlutá, transition fialová) + šedá ostatní. Uvnitř konkrétní typy s vlastní ikonkou v odstínech barvy kategorie: rail rovný, rail nahoru/dolů, bedna rovná, bedna nahoru/dolů, schody, gap, rádius, bank, wallride.
- **Mapa podle přiblížení:** z dálky barevné shluky, středně barevné tečky, zblízka konkrétní ikonky.
- **Komunita:** moderace ano, žebříčky přispěvatelů pod přezdívkou, možnost přidat anonymně, lehká gamifikace. Nové a nejlépe hodnocené spoty mají na mapě vynikat.
- **Vzhled:** směr Waze, hravý. Začínáme ztlumenými Apple Maps s vlastními ikonkami, úplně vlastní mapa (MapLibre + OpenFreeMap) je v backlogu.
- **Nulové náklady.** Krystof nechce platit za hosting ani jiné služby. Jediný povolený náklad je Apple Developer účet, který je potřeba pro TestFlight a App Store. Proto návrh staví na Apple Maps (MapKit) a CloudKitu, ne na Google Maps SDK, Firebase nebo vlastním serveru.
- **Projekt Spoty založen.** iPhone appka na bázi map, komunitní databáze spotů pro freestyle sporty. Nekomerční, přispívají všichni.
- **Struktura podle `CLAUDE AI/WORKFLOW.md`:** repo `krechkry/spoty` ve `SPOTY/spoty`, vedle něj `assets/`, `backups/`, `inbox/` mimo git.
- **Licence kódu GPLv3, jméno a art vyhrazené** (stejně jako Bombocut). Zvoleno jako výchozí, Krystof to může změnit. Licence dat o spotech zatím otevřená (viz roadmap).
