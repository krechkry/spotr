# Build na iPhone, TestFlight a App Store

Stav (2026-11-30): appka v App Store Connect založená ("Spotr: Street Spots"), Spotr 0.1 (build 4) nahraný do TestFlightu a zpracovaný (VALID). Build 4 má úpravy z testu buildu 3 (bez řádku ikonek, bez ukázkových spotů, menu zleva přes celou obrazovku, ikona mapy, Jazyk v menu). Dál interní testování (checklist níž, bod 6).

## Build na vlastní iPhone (z Xcode)
Jednou na začátku:
1. iPhone připoj kabelem k Macu a odemkni ho. Když se zeptá "Důvěřovat tomuto počítači?", dej Důvěřovat.
2. Na iPhonu zapni Režim pro vývojáře: Nastavení > Soukromí a zabezpečení > Režim pro vývojáře (úplně dole) > zapnout, telefon se restartuje. (Nabídka se objeví až po prvním pokusu o Run z Xcode, pokud ji tam nevidíš.)

Pokaždé:
1. V Terminálu ve složce repa: `xcodegen generate` (vytvoří `Spotr.xcodeproj` podle aktuálního kódu).
2. Otevři `Spotr.xcodeproj` v Xcode.
3. Nahoře uprostřed vyber jako cíl svůj iPhone (ne simulátor).
4. Cmd+R (Run). Appka se nainstaluje a spustí.

Podpisový tým je v `Config/Local.xcconfig` (mimo git), Xcode ho bere sám. Profily pro appku `cz.krechler.spotr` i pro "Sdílet > Spotr" `cz.krechler.spotr.share` s App Group `group.cz.krechler.spotr` už existují (ověřeno 2026-11-30 buildem pro iPhone s podpisem). Kdyby Xcode hlásil chybu podpisu: u targetů Spotr a SpotrShare v "Signing & Capabilities" zaškrtnout "Automatically manage signing" a vybrat svůj tým.

Appka z Xcode na osobním účtu vývojáře běží rok (placený účet), pak stačí znovu Run.

## Co vyzkoušet na telefonu (verze 0.1)
- Ikona appky na ploše a v nabídce Sdílet.
- Filtr nahoře: ťuk na kategorii (Rail, Bedna...), víc kategorií najednou, "Jen moje", tlačítko filtru vlevo (jednotlivé typy, odkud spoty jsou), "Zrušit filtr".
- Import tvé My Maps mapy: + > Import mapy > vložit odkaz.
- Spot z fotky: + > Z fotky, a z Galerie Sdílet > Spotr (dostane appka GPS z fotky?).
- Karta spotu, úprava, fotky, Navigovat, Sdílet.
- Seznam z kroku 1.3 v `docs/roadmap.md` (Share Extension a GPS).

## Checklist: Beta (první TestFlight)
Stav 2026-11-30. Beta = Spotr 0.1 v TestFlightu: nejdřív interně (jen Krystof, bez kontroly Applu), pak externě pro jezdce (první build projde Beta App Review, obvykle 1 až 2 dny).

### Hotovo (Claude)
- [x] Appka v simulátoru funguje (kroky 1.1 až 1.5, víc fotek, letecká mapa, pohled z ulice), 36 unit testů, CI zelené.
- [x] Build pro iPhone s podpisem tvého týmu: archiv Spotr 0.1 (build 1) prošel, leží v `SPOTR/backups/` (mimo git).
- [x] Privacy manifest (`Spotr/PrivacyInfo.xcprivacy`): nic nesledujeme, nic nesbíráme, nastavení v telefonu (důvod CA92.1). Bez něj by App Store Connect build vrátil.
- [x] Export compliance (`ITSAppUsesNonExemptEncryption = NO`) a vysvětlení k poloze (zobrazí se při ťuknutí na tlačítko polohy).
- [x] Skript `scripts/testflight.sh`: zvýší číslo buildu, udělá archiv a nahraje ho (podpis automaticky, klíče mimo git). `--jen-archiv` jen ověří archiv.
- [x] Zásady ochrany soukromí česky a anglicky: [`docs/privacy.md`](privacy.md), adresa pro App Store Connect `https://github.com/krechkry/spotr/blob/main/docs/privacy.md`.
- [x] Texty pro TestFlight níž (popis bety, Co testovat).
- [x] Pracovní ikona (na betu stačí).
- [x] Screenshoty aktuální verze v `SPOTR/assets/screens/2026-11-30/` (mimo git).

### Krystof (jde z prohlížeče, i z telefonu, Xcode není potřeba)
- [x] **1. Jméno do App Storu: "Spotr: Street Spots"** (2026-11-30). Přesně "Spotr" už v App Storu je (jiná appka), na ploše telefonu zůstává "Spotr".
- [x] **2. Appka založená** (2026-11-30) na [appstoreconnect.apple.com](https://appstoreconnect.apple.com): platforma iOS, jméno "Spotr: Street Spots", hlavní jazyk English (UK), Bundle ID `cz.krechler.spotr` (v nabídce už je, Xcode ho zaregistroval), SKU třeba `spotr`, uživatelský přístup plný.
- [x] **3. Napsat Claudovi "appka založená".**

### Claude (po bodu 2, z Mac Studia)
- [x] 4. Spotr 0.1 (build 2) nahraný do App Store Connect (2026-11-30). Nahrává se přes API klíč a ruční podpis: certifikát Apple Distribution z Klíčenky a App Store profily "Spotr App Store" a "Spotr Share App Store" (založené přes API, platí do 2027-10-22, pak je založit znovu). Issuer ID je v `~/.appstoreconnect/spotr.env` (mimo git), další build stačí `scripts/testflight.sh`.
- [x] 5. Build 2 zpracovaný (2026-11-30, stav VALID), v TestFlightu připravený k přidání do skupiny.
- [x] Build 3 nahraný a zpracovaný (2026-11-30, stav VALID): angličtina, lišta bez posouvání, jednodušší filtr, burger menu, Curved wallride a Drop, celý formulář při přidávání spotu. V TestFlightu ho stačí přidat do skupiny místo buildu 2.
- [x] Build 4 nahraný a zpracovaný (2026-11-30, stav VALID): bez řádku ikonek typů, bez ukázkových spotů, menu zleva přes celou obrazovku, ikona mapy bez modré, Jazyk v menu. V TestFlightu ho stačí přidat do skupiny místo buildu 3.

### Krystof v App Store Connect > TestFlight
- [ ] 6. **Interní testování:** + u Interní testování > nová skupina (třeba "Krystof") > přidat sebe > přidat build. Do telefonu appka TestFlight z App Storu, pozvánka přijde mailem. Bez kontroly Applu, jde hned.
- [ ] 7. **Informace o testu:** popis bety (text níž), e-mail pro zpětnou vazbu (tvůj), Privacy Policy URL (adresa nahoře).
- [ ] 8. Vyzkoušet na telefonu (seznam níž). Co nesedí, do inboxu, opravím a nahraju další build.
- [ ] 9. **Externí testování** (kamarádi, jezdci): + u Externí testování > nová skupina > přidat build > Co testovat (text níž) > kontakt pro review (jméno, e-mail, telefon, vyplníš ty, do gitu nepatří) > Odeslat ke kontrole. Po schválení zapnout veřejný odkaz a poslat ho lidem (až 10 000 testerů).

### Na telefonu vyzkoušet před externí betou
- Sdílet > Spotr z Galerie (dostane appka GPS z fotky? přepne se do appky sama?), i víc fotek najednou.
- + > Z fotek, + > Pin na mapě, Moje poloha.
- Import tvé My Maps mapy odkazem a seznamu z Google Map.
- Karta spotu: fotka přes celou obrazovku, Navigovat, Sdílet, Upravit, Přidat víc informací.
- Pohled z ulice: naskočí náhled Look Around hned? Otevře "Otevřít ve Street View" appku Google Maps?
- Letecká mapa: čitelnost ikonek venku na slunci.
- Filtr a jestli si ho appka pamatuje po zavření.

### Rozhodnout před externí betou
- Ukázkové spoty v Praze a Brně: nechat, ať tester hned něco vidí (smaže je import nebo filtr "Jen moje")? Návrh: nechat.
- Spoty jsou jen v telefonu, smazáním appky zmizí. Testerům to napsat (je v textu Co testovat).
- Riziko u kontroly: "Sdílet > Spotr" otevírá appku obejitím přes systém. Kdyby to Apple vrátil, fotka počká a appka si ji vezme při otevření (stačí malá změna).
- Před App Storem (ne pro betu): finální ikona, screenshoty do obchodu, popis, štítky soukromí, věková kategorie.

### Texty pro TestFlight
Popis bety (Informace o testu):

> Spotr je mapa street spotů pro BMX, skate, scoot a inline. Spot uložíš z fotky na pár ťuků, appka dá railům, bednám, schodům a transitionům barvy a ikonky. Zdarma, bez reklam, nekomerčně.

Co testovat (verze 0.1):

> Spotr 0.1, první testovací verze. Spoty jsou zatím jen v tvém telefonu, smazáním appky zmizí. Vyzkoušej: import vlastní mapy z Google My Maps (+ > Import mapy), přidání spotu z fotky (+ > Z fotek nebo v Galerii Sdílet > Spotr, jde i celé album), kartu spotu s fotkami, navigací a pohledem z ulice, leteckou mapu (tlačítko nad +) a filtr kategorií nahoře. Co nefunguje nebo je divné, pošli screenshot a pár slov.

Před každým dalším nahráním: `scripts/testflight.sh` zvýší `CURRENT_PROJECT_VERSION` v `Config/Base.xcconfig` sám. Novou verzi (0.2) mění `MARKETING_VERSION`.

Popis appky (návrh, do App Storu až ve fázi 3):

> Spotr je mapa street spotů pro BMX, skate, scoot a inline. Spot uložíš z fotky na pár ťuků, appka pozná polohu z fotky a ty jen doladíš pin. Railům, bednám, schodům a transitionům dává barvy a ikonky, takže na mapě hned vidíš, co kde je. Import map z Google My Maps i souborů. Zdarma, bez reklam, bez předplatného.

Export compliance: appka nepoužívá vlastní šifrování (`ITSAppUsesNonExemptEncryption = NO` v `project.yml`).

### Texty v angličtině (App Store Connect, hlavní jazyk English UK)
Jméno v obchodě: **Spotr: Street Spots**. Na ploše telefonu zůstává "Spotr". Appka sama je od 2026-11-30 anglicky i česky (podle jazyka telefonu).

Beta App Description (TestFlight > Test Information):

> Spotr is a map of street spots for BMX, skate, scoot and inline. Save a spot from a photo in a few taps, and the app gives rails, ledges, stairs and transitions their own colors and icons. Free, no ads, non-commercial.

What to Test (0.1):

> Spotr 0.1, the first test version. For now your spots live only on your phone and disappear if you delete the app. Try importing your own map from Google My Maps (+ > Import a map), adding a spot from a photo (+ > From photos, or Share > Spotr in Photos, a whole album works too), the spot card with photos, directions and street view, the satellite map (button above +) and the category filter at the top. If something breaks or feels off, send a screenshot and a few words.

Subtitle (návrh, nejvíc 30 znaků):

> Street spots for BMX & skate

Promotional Text (návrh, nejvíc 170 znaků):

> Find, save and share street spots. Rails, ledges, stairs and gaps on one map, free and without ads.

Description (návrh, do App Storu až ve fázi 3):

> Spotr is a map of street spots for BMX, skate, scoot and inline. Save a spot from a photo in a few taps: the app reads the location from the photo and you just fine-tune the pin. Rails, ledges, stairs and transitions get their own colors and icons, so you can see what's where at a glance. Import maps from Google My Maps and files. Free, no ads, no subscription.

Keywords (nejvíc 100 znaků):

> bmx,skate,skateboarding,scooter,scoot,inline,street,spots,map,rail,ledge,stairs,gap,manual pad,diy

Čeština jde v App Store Connect přidat jako další jazyk (vpravo nahoře u verze appky), české texty jsou výš.

## iCloud (fáze 2)
Stav 2026-11-30: kontejner `iCloud.cz.krechler.spotr` a push jsou zaregistrované (přes přihlášený Xcode), iCloud je v appce zapnutý od buildu 5. Schéma je ve vývojovém i produkčním prostředí (kroky 2 a 3 hotové). Build 5 je připravený na test crew.

TestFlight export podepisuje automaticky přes účet v Xcode (`Config/ExportOptions.plist`), App Store profily s iCloudem si Xcode vyrobí sám. API klíč v `~/.appstoreconnect` na to nemá práva (není Admin).

### Krystof (jednou)
1. ~~**Přihlásit Xcode**~~ (hotovo 2026-11-30): otevři Xcode > Settings (Cmd+,) > Accounts > + > Apple ID a přihlas se účtem, pod kterým je Spotr. Pak napiš Claudovi.
   Claude pak sám: přihlášený Xcode zaregistruje kontejner `iCloud.cz.krechler.spotr` a push k appce, Claude zapne iCloud v projektu (`project.yml` + `SpotrCloudSync` v `Spotr/Info.plist`) a založí nové App Store profily s iCloudem.
2. ~~**Klíč pro schéma**~~ (hotovo 2026-11-30, schéma nahrané do Development) (aby Claude mohl nahrát popis záznamů do iCloudu): otevři [CloudKit Console](https://icloud.developer.apple.com) > vpravo nahoře tvůj účet > **Manage Tokens** (nebo Settings > Tokens) > + > Management Token, pojmenuj "Spotr Mac" a zkopíruj ho. V Terminálu na Macu spusť `xcrun cktool save-token --type management` a vlož token (uloží se do Klíčenky, ne do gitu). Napiš Claudovi.
   Claude pak nahraje schéma z `Config/CloudKitSchema.ckdb` do vývojového prostředí (`xcrun cktool import-schema`).
3. ~~**Schéma do produkce**~~ (hotovo 2026-11-30, ověřeno `xcrun cktool export-schema --environment production`; 2026-12-01 znovu kvůli typu `cloudkit.share`, bez něj nejde Sdílet s crew) (bez toho TestFlight build iCloud neuvidí: build z Xcode používá vývojové prostředí, TestFlight produkční): v [CloudKit Console](https://icloud.developer.apple.com) dlaždice **CloudKit Database** > nahoře vyber kontejner `iCloud.cz.krechler.spotr` > vlevo dole **Deploy Schema Changes...** > v okně zkontroluj, že tam jsou typy Spot, Photo, List, ListEntry, Rating, Profile a cloudkit.share (sdílení crew) > **Deploy**. Kontrola: nahoře přepni prostředí na Production > Record Types, mají tam být stejné typy.
4. ~~Claude nahraje nový build do TestFlightu.~~ (build 5, 2026-11-30)

Nové pole v záznamu později: doplnit do `Config/CloudKitSchema.ckdb`, nahrát do Development (`xcrun cktool import-schema --team-id <tým> --container-id iCloud.cz.krechler.spotr --environment development --file Config/CloudKitSchema.ckdb`) a před TestFlightem znovu Deploy Schema Changes. Pole v produkci jde jen přidávat, ne mazat ani měnit.

Proč ne schéma samo z appky: vývojové prostředí si typy záznamů vytvoří samo jen z polí, která appka opravdu pošle. Pole, které zrovna bylo prázdné (třeba datum importu), by v produkci chybělo a ukládání by tam selhalo. Soubor `Config/CloudKitSchema.ckdb` má všechna pole.

### Co testovat (crew)
Dva telefony se dvěma různými iCloud účty (ty a kamarád), oba se Spotrem z TestFlightu.

Česky (pro testery):

> Spotr umí crew. Spoty, fotky a seznamy se zálohují do tvého iCloudu, smazáním appky už o ně nepřijdeš. Vyzkoušej: 1) Menu > Účet: nastav si přezdívku a koukni, jestli je "Zálohováno v iCloudu". 2) Menu > Seznamy a crew > Nový seznam, pak na kartě spotu Seznamy a přidej do něj pár spotů. 3) V seznamu Sdílet s crew a pošli odkaz kámošovi. 4) Kámoš odkaz otevře, Spotr se zeptá a seznam se mu objeví na mapě. 5) Kámoš přidá do seznamu spot s fotkou (seznam musí mít vybraný na mapě, nebo přes Seznamy na kartě spotu). Objeví se ti do minuty? Je u něj "Přidal" a jeho přezdívka? 6) Oba ohodnoťte stejný spot hvězdami. Sedí průměr a počet? Co nefunguje, pošli screenshot.

Anglicky (What to Test):

> Spotr now has crews. Your spots, photos and lists are backed up to your iCloud, so deleting the app no longer loses them. Try this: 1) Menu > Account: set a nickname and check it says "Backed up in iCloud". 2) Menu > Lists and crew > New list, then add a few spots to it from a spot card (Lists). 3) In the list, tap Share with your crew and send the link to a friend. 4) Your friend opens the link, Spotr asks, and the list shows up on their map. 5) Your friend adds a spot with a photo to the list (pick the list on the map first, or use Lists on the spot card). Does it show up for you within a minute? Does it say "Added by" with their nickname? 6) Both rate the same spot. Are the average and count right? If something breaks, send a screenshot.

Testovací scénář navíc (Krystof sám, dvě zařízení se stejným iCloudem, třeba iPhone a iPad, nebo smazání a nová instalace appky):
- Po zapnutí iCloudu se tvoje stávající spoty nahrají (menu > Účet ukazuje, kolik zbývá). U stovek fotek to chvíli trvá, appka může být zavřená, pokračuje při dalším otevření.
- Smaž appku, nainstaluj znovu z TestFlightu: spoty a fotky se vrátí.
- Úprava spotu na jednom zařízení se objeví na druhém.
- Odhlášení z iCloudu: spoty v telefonu zůstanou, zmizí jen cizí crew seznamy.
