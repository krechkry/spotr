# Spotr

iPhone appka postavená na mapě pro freestyle sporty (BMX, skate, scoot, inline a další). Jezdci si na streetu hledají spoty, ukládají je a sdílí. Spotr má být volná, jednoduchá a funkční komunitní databáze spotů: bez komerčního záměru, přispívají všichni. Autor: Krystof (filmař, ne programátor).

Jméno appky je **Spotr** (od 2026-11-29, dřív pracovně Spoty). Repo je `krechkry/spotr`, složka `CLAUDE AI/SPOTR/spotr`. Staré cesty `SPOTY/spoty` zatím fungují jako odkazy (symlinky) kvůli starším sessions.

Stav: fáze 3 "Komunita" (veřejné spoty, fotky se schválením, stav, Nové a Top, nahlašování a moderace, body) je v kódu a schéma v produkci, čeká na test s kamarády (roadmap 3.8). Fáze 2 "Crew" (seznamy, crew, hodnocení, iCloud) je hotová, test crew běží (roadmap 2.6). Předtím fáze 1 "Moje mapa", hotové kroky 1.1 (mapa se spoty podle přiblížení), 1.2 (detail spotu s fotkami a úpravou), 1.3 (spot z fotky, pin na mapě, Sdílet > Spotr), 1.4 (import map a souborů) a 1.5 (filtry, pracovní ikona, build na iPhone). Začni v `docs/roadmap.md`. Návrh a research je v `docs/navrh.md`, ikonky v `design/`.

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
- `project.yml` popis Xcode projektu pro XcodeGen (samotný `Spotr.xcodeproj` se generuje a není v gitu)
- `Spotr/App` start appky a hlavní obrazovka (`ContentView`), burger menu a O appce (`AppMenu`), profilovka (`RiderAvatar`: jezdec na hlavním sportu nebo vlastní fotka `ProfilePhoto`, ořez v Účtu `AvatarCropper`), `Spotr/Model` spot ve SwiftData, typy a barvy, ukázkové spoty
- `Spotr/Map` mapa (`MKMapView`): shluky, tečky a ikonky podle přiblížení (`MapZoomLevel`)
- `Spotr/Filter` filtr: logika (`SpotFilter`, zdroje `SpotSource`), tlačítko nahoře (`FilterBar.swift`: trychtýř `FilterButton`, souhrn `FilterSummary`) a celý filtr (`FilterSheet`). Kategorie (`SpotCategory`) jsou jen barvy na mapě, v UI se o nich nemluví.
- `Spotr/Spot` karta spotu (`SpotCard`), ukazatel vyplnění (`SpotCompleteness`), úprava (`SpotEditor`), ukládání fotek do souborů (`PhotoStore`), pohled z ulice: Look Around a odkaz na Street View (`StreetLook`)
- `Spotr/Add` přidání spotu: doladění pinu na satelitu s celým formulářem (`PinPlacer`), společná pole podrobností a ukazatel vyplnění (`SpotDetailsFields`), víc fotek najednou (`BatchAdd`, `PhotoGrouper`), fotka s polohou (`NewSpotPhoto`), hledání místa s návrhy a "Moje poloha" (`PlacerHelpers`)
- `Spotr/Sync` iCloud (faze 2): `CloudSync` (dva `CKSyncEngine`, soukroma a sdilena databaze, sdileni crew seznamu, prijeti pozvanky), `SyncRecords` (zony, jmena zaznamu, spot na zaznam a zpet), `SyncLedger` (denicek otisku: co se zmenilo proti iCloudu). Zapina se `SpotrCloudSync` v `Spotr/Info.plist` spolu s iCloud entitlements v `project.yml`. Schema zaznamu pro CloudKit je v `Config/CloudKitSchema.ckdb` (nahrava se `xcrun cktool import-schema`, pri novem poli ho doplnit).
- `Spotr/Community` komunita (fáze 3): veřejná databáze CloudKitu (`Community`: dlaždice mapy, zveřejnění, fotky ke schválení, stav, hodnocení, nahlášení, moderace, body), čisté výpočty a testovatelné věci (`CommunityModel`: geohash, `SpotStatus`, `PublicSpotFields`, Nové a Top, pravidlo skrytí, body a odznaky), karta a sheety (`CommunityViews`), stránky v menu (`CommunityMenu`, i žebříček), ukázková data (`DemoCommunity`). Barvy z mapy (`LevelViews`: `SpotrColors`), level, body a Úspěchy (`Badges`: body `RiderPoints`, level `RiderLevel`, kategorie `SkillBranch`, odznaky s úrovněmi `Badge`, výpočet `BadgeStats` a `TravelStats`, zápis událostí `AchievementLog`, `BadgeTracker` hlídá nové úrovně a level), město a země spotu pro Cestovatele (`Places`: `PlaceResolver`, `Continent`) a vzhled (`BadgeViews`: pin `GlyphPin`, `LevelProgress`, stránka Úspěchy, proužek nového odznaku a levelu, úvod po onboardingu). Legenda barev na mapě `Spotr/Map/MapLegend.swift`. Cizí veřejné spoty jsou `Spot.isCommunity` (mezipaměť, nesynchronizuje se do mého iCloudu).
- Filtr fotek pro komunitu (od buildu 14): čistá rozhodovací logika se štítky a prahy na jednom místě `Spotr/Community/PhotoCheckModel.swift` (`PhotoCheckRules`, screenshot z metadat `ScreenshotHint`, Ověřeno na místě a fotka odjinud `OnSiteCheck`, tip na polohu `LocationTipRule`), Apple Vision a zapamatované výsledky v telefonu `PhotoGate.swift` (`PhotoGate`, `PhotoFacts`). Platí jen pro zveřejnění a fotky k cizím spotům. Návod Zapni polohu u fotek `Spotr/App/PhotoLocationGuide.swift` (onboarding, menu, tip v `PinPlacer`). Vision v simulátoru nefunguje (stejné nesmysly u každé fotky), rozpoznání ověřovat na Macu nebo telefonu.
- `Spotr/Alerts` centrum upozornění (zvonek na mapě vedle přepínače mapy): čistá logika (`AlertModel`: `SpotrAlert`, druhy `AlertKind`, nastavení `AlertSettings`, uložený seznam `AlertFeed`, noví členové crew `CrewMembership`), stav a push (`AlertCenter`: načtení z veřejné databáze, červená tečka, odběry `PushTopic` v `Community`, lokální upozornění pro crew), vzhled (`AlertViews`: `BellButton`, `AlertsView`, nastavení `AlertSettingsView` v menu > Upozornění). Hodnocení nese `spotOwnerID` (komu přijde upozornění).
- `Spotr/Lists` seznamy a crew: akce (`ListActions`, i hodnoceni a prevod starych crew seznamu), menu Seznamy a detail seznamu s presunem do crew (`ListsView`), menu Crew a detail crew s pozvankou a jejimi seznamy (`CrewsView`), obrazek crew (`CrewImage`, v iCloudu asset `image` u zaznamu Crew), Ucet s prezdivkou a stavem iCloudu (`AccountView`), ukazkova data pro simulator (`DemoLists`). Model `SpotList`, `SpotCrew` (crew = sdilena zona s vic seznamy), `ListEntry`, `SpotRating` v `Spotr/Model/SpotList.swift`, hodnoceni na karte `Spotr/Spot/RatingSection.swift`.
- Sporty a prvni spusteni: `Spotr/Model/Sport.swift` (`Sport`, vyber `SportPicker`), `Spotr/App/Onboarding.swift` (prezdivka a Na cem jezdis, jednou), sporty v profilu `ProfileFields` v `SyncRecords`. Nejlepsi doba jako bublinky `Spotr/Model/BestTime.swift` (`BestTimeTag`, prevod stareho textu `BestTime.convert`).
- Street knowledge (ABD a video party): model a overeni odkazu YouTube / Vimeo a casu `Spotr/Model/SpotKnowledge.swift` (`SpotKnowledge`, `VideoLink`, `VideoTime`), karta a formular `Spotr/Spot/KnowledgeSection.swift`. V iCloudu zaznam `Knowledge` ve stejne zone jako spot.
- `SpotrShare` Share Extension "Sdílet > Spotr": převezme fotku a předá ji appce přes App Group
- `Spotr/Import` import: `Core` parsery (KML, KMZ přes vlastní čtení ZIPu, GPX, GeoJSON, CSV), duplicity do 25 m (`DuplicateFinder`), odhad typu z názvu (`TypeGuess`) a vyhazování z popisu (`BustGuess`), skateparky (`SkateparkGuess`); `Online` odkaz na My Maps (`LinkImporter`) a experimentální seznam z Google Map (`GoogleSavedList`, schválně oddělený); `UI` okno importu a kontrola (`ImportSheet`, `ImportReview`); ukládání (`ImportCommitter`) a stahování fotek na pozadí (`ImportPhotoDownloader`)
- `SpotrTests` unit testy importu, vymyšlené testovací soubory v `SpotrTests/Fixtures` (žádná skutečná data)
- `Shared` kód pro appku i extension: čtení GPS z fotky (`PhotoLocation`) a předávací složka (`SharedInbox`), jazyky (`Localization.swift`: `CountText` pro tvary 1 / 2 až 4 / 5+, `Loc` pro testy)
- Jazyky: vývojový jazyk je angličtina (texty v kódu anglicky), čeština je překlad v `Shared/Localizable.xcstrings` (appka i extension) a `Spotr/InfoPlist.xcstrings` (poloha, typy souborů). Telefon v češtině = česky, jinak anglicky. Nový text: v kódu anglicky (`Text("...")` se přeloží sám, jinde `String(localized:)`), český překlad do katalogu (v Xcode, nebo ručně v JSONu). Počty jen přes `CountText` nebo plural varianty v katalogu.
- `Spotr/Info.plist` a `SpotrShare/Info.plist` jen doplňky (odkaz `spotr://`, typy souborů pro "Otevřít ve Spotr", nastavení extension), zbytek generuje Xcode z `project.yml`
- `Config/*.entitlements` App Group `group.cz.krechler.spotr` pro appku i extension (generuje XcodeGen z `project.yml`)
- `Spotr/Assets.xcassets/Pins` ikonky typů, `Sports` ikonky sportů (`sport-bmx`...), `Badges` vlastní ikonky odznaků a `Riders` jezdci na sportu pro profilovku (`rider-bmx`...), vše generuje `design/generate_icons.py` (needitovat ručně, sporty, odznaky a jezdci jsou šablony v jedné barvě)
- `design/` ikonky a náhled mapy, `.github/workflows/build.yml` CI
- `docs/decisions.md` rozhodnutí s datem
- `docs/app-store.md` build na vlastní iPhone, TestFlight (checklist na betu a texty), `scripts/testflight.sh` archiv a nahrání, `docs/privacy.md` zásady soukromí
- `docs/changelog.md` co uvidí uživatelé, pro What's New

Mimo git, vedle repa v `SPOTR/`: `assets/` (ikony, art, store obrázky), `backups/` (buildy, zálohy), `inbox/` (nápady, bugy, screenshoty, `inbox.md`).

## Jak buildit
Swift + SwiftUI, iOS 17+, jen iPhone. Bez externích knihoven. Xcode projekt se generuje z `project.yml` přes XcodeGen.

- Vygenerovat projekt (po každé změně `project.yml` nebo přidání souboru): `xcodegen generate`, pak otevřít `Spotr.xcodeproj`.
- Lokální build pro simulátor:
  `xcodebuild -project Spotr.xcodeproj -scheme Spotr -sdk iphonesimulator -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath build/dd build`
- Spuštění v simulátoru: `xcrun simctl install booted build/dd/Build/Products/Debug-iphonesimulator/Spotr.app && xcrun simctl launch booted cz.krechler.spotr`
- Přehled všech ikonek (jen Debug): spustit s argumentem `-iconSheet`.
- Rovnou otevřená karta spotu (jen Debug): `xcrun simctl launch booted cz.krechler.spotr -openFirstSpot`.
- Ukázkové spoty: od buildu 4 je appka nemá a při spuštění je maže (jen ukázkové, `isSample`). Pro simulátor je jde vrátit do prázdné databáze argumentem `-sampleSpots` (jen Debug), třeba `-sampleSpots -openFirstSpot`.
- Jazyk v simulátoru: `xcrun simctl launch booted cz.krechler.spotr -AppleLanguages "(en)"` (nebo `"(cs)"`), jde kombinovat s ostatními argumenty.
- Rovnou otevřený filtr (jen Debug): `xcrun simctl launch booted cz.krechler.spotr -openFilter`. Burger menu: `-openMenu` (karta profilu se skilltree, s `-demoCommunity -demoKnowledge` něco získaného).
- Komunita bez iCloudu (jen Debug): `-demoCommunity` založí ukázkové veřejné spoty od ostatních (stav, hodnocení, Nové, Top), zveřejní jeden můj spot a přidá fotku ke schválení (veřejná databáze se při tom nestahuje). `-openSpotNamed <text> [-cardLarge]` otevře kartu spotu podle jména, `-focusSpotNamed <text> [metry]` mapu zblízka. Menu: `-menuPage pending|leaderboard|rules|blocked|moderation`.
- Seznamy a crew bez iCloudu (jen Debug): `-demoLists` zalozi ukazkovy seznam a crew seznam s cizim spotem a hodnocenim (s `-sampleSpots`), `-menuPage account|lists|list` otevre menu na strance, `-showList 0` seznam na mape, `-showCrew 0` crew na mape, `-menuPage crews|crew|mycrew` prehled a detail crew (mycrew = moje uz sdilena "Test crew", na zkouseni Pozvat do crew), `-crewPhotoFile <cesta>` fotka z Macu jako obrazek moji prvni crew, `-openSpot <cislo> -cardLarge` kartu n-teho spotu podle jmena. `-noSync` vypne iCloud. `-selectSpots` Pridat do seznamu (napred seznam, pak spoty), `-onboarding` prvni spusteni (v Debug s jinymi argumenty jinak neni), `-demoKnowledge` ukazkove ABD a videa u prvniho spotu, `-oldBestTime <text>` (s `-openSpot`) stara nejlepsi doba textem, `-editSpot` rovnou uprava otevrene karty. Uspechy: `-badgeIntro` uvod jako po onboardingu, `-celebrate <id> [uroven]` oznameni odznaku (napr. `dialed 2`, id v `Badge`), `-celebrate level <n>` oznameni levelu, `-menuPage badges` stranka Uspechy, `-demoTravel` moje spoty s fotkou v Praze, Brne, Barcelone a New Yorku (Cestovatel). Profilovka: `-avatarFile <cesta>` fotka z Macu, `-noAvatar` zpet na jezdce.
- Upozornění bez iCloudu (jen Debug): `-demoNotifications` ukázková upozornění (hodnocení, fotka ke schválení, nový člen crew, schválená fotka; nejlíp s `-sampleSpots -demoCommunity -demoLists`), `-openNotifications` rovnou otevřený seznam, `-menuPage notifications` nastavení. Na Macu často běží víc simulátorů najednou (jiné sessions): instaluj a spouštěj s UDID svého simulátoru, ne `booted`.
- Filtr fotek a poloha u fotek (jen Debug): `-photoFilterTest <složka na Macu>` projede všechny fotky ve složce filtrem a ukáže OK / blok se štítky (v simulátoru jen screenshoty, Vision tam nefunguje), `-onboardingLocationTip` rovnou obrazovka Zapni polohu u fotek, `-menuPage photolocation` stejná stránka v menu, `-addPhotos <složka> -autoSave` přidání spotu z fotek a samo Uložit, `-movePinKm 3` pin o 3 km od místa fotky (otázka Fotka je odjinud), `-openPublish` rovnou okno Zveřejnit u otevřené karty (třeba s `-addPhotos <složka se screenshotem> -autoSave -openPublish`).
- Rovnou otevřené přidání spotu bez fotky (jen Debug): `xcrun simctl launch booted cz.krechler.spotr -addSpot`.
- Import (jen Debug): `-importSpots` otevře import, `-importURL <odkaz>` rovnou načte odkaz, `-importFile <cesta>` soubor (cesta uvnitř kontejneru appky, třeba `$(xcrun simctl get_app_container booted cz.krechler.spotr data)/tmp/...`).
- Testy: `xcodebuild -project Spotr.xcodeproj -scheme Spotr -destination 'platform=iOS Simulator,name=iPhone 17' -derivedDataPath build/dd test` (nebo Cmd+U v Xcode). Target `SpotrTests` běží s appkou, testovací soubory jsou v `SpotrTests/Fixtures` (v `project.yml` jako resources, jinak by Xcode bral .gpx jako simulovanou polohu).
- Skutečná testovací data (Krystofova My Maps mapa) jen přes odkaz v soukromém `SPOTR/inbox/inbox.md`, staženo v `SPOTR/inbox/kml-test/`. Do repa ani docs nikdy.
- Víc fotek najednou (jen Debug): `xcrun simctl launch booted cz.krechler.spotr -addPhotos /cesta/ke/slozce` vezme všechny fotky ze složky na Macu, jako by se vybraly najednou.
- Testovací fotka s GPS do simulátoru: `xcrun simctl addmedia booted fotka.jpg` (JPEG s GPS v EXIF). "Sdílet > Spotr" jde vyzkoušet i v simulátoru přes appku Fotky.
- Tři targety: appka `Spotr`, Share Extension `SpotrShare` (`cz.krechler.spotr.share`, vkládá se do appky sama) a testy `SpotrTests`. Verze appky a extension je v `Config/Base.xcconfig`.
- Ikonky: po změně v `design/generate_icons.py` spustit `python3 design/generate_icons.py`, přepíše `design/icons`, `design/preview.html` i asset katalog appky. Apple kreslení SVG ignoruje `stroke-opacity`, export do appky proto poloprůhledné čáry předmíchá do plné barvy.
- Podpis: osobní tým patří do `Config/Local.xcconfig` (není v gitu), řádek `DEVELOPMENT_TEAM = ...`. Pro simulátor ani CI není potřeba. Na telefonu automatické podepisování samo zaregistruje App Group `group.cz.krechler.spotr` a ID extension `cz.krechler.spotr.share` k osobnímu týmu (v Xcode Signing & Capabilities, případně `-allowProvisioningUpdates`).
- Databáze spotů má pevnou cestu ve vlastní složce appky (`SpotrApp`). Bez ní by ji SwiftData kvůli App Group přesunula do sdílené složky a staré spoty by zmizely.
- CI: GitHub Actions `Build iPhone app` (`.github/workflows/build.yml`) při každém pushi zbuildí appku pro simulátor bez podpisu a pustí unit testy na prvním dostupném iPhone simulátoru. Stav: `gh run list --limit 3`.
- Ikona appky (pracovní): `swift design/generate_app_icon.swift` přepíše `Spotr/Assets.xcassets/AppIcon.appiconset/AppIcon.png` a náhled `design/app-icon.png`.
- Build na iPhone, TestFlight a texty: `docs/app-store.md`. Ověření buildu pro telefon bez podpisu: `xcodebuild -project Spotr.xcodeproj -scheme Spotr -configuration Release -sdk iphoneos -destination 'generic/platform=iOS' -derivedDataPath build/dd-device CODE_SIGNING_ALLOWED=NO build`.
- Bundle ID `cz.krechler.spotr`.
