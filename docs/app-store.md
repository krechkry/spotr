# Build na iPhone, TestFlight a App Store

Stav (2026-11-30): appka jde zbuildit a podepsat pro iPhone. Do TestFlightu zatím nic nahrané, čeká na Krystofovo OK.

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

## TestFlight (připraveno, nenahráno)
Nahrání do TestFlightu jde udělat z Macu (archiv + upload do App Store Connect s automatickým podpisem), postup podle Bombocutu. Před prvním nahráním je potřeba:
- [ ] Krystof: v App Store Connect založit appku Spotr (bundle ID `cz.krechler.spotr`, jméno Spotr, jazyk čeština). Ověřit, že jméno Spotr v App Storu není obsazené.
- [ ] API klíč pro upload je v `~/.appstoreconnect/private_keys/` (stejný jako u Bombocutu), nikdy v gitu.
- [ ] Zvýšit `CURRENT_PROJECT_VERSION` v `Config/Base.xcconfig` při každém nahrání.
- [ ] Interní testování (jen Krystof a jeho tým) jde hned, externí testování odesílá k Apple review Krystof.

Texty pro TestFlight (Co testovat, verze 0.1):

> Spotr 0.1, první testovací verze. Mapa street spotů (rail, bedna, schody, gap, transition) jen v telefonu. Vyzkoušej: import vlastní mapy z Google My Maps (+ > Import mapy), přidání spotu z fotky (+ > Z fotky nebo v Galerii Sdílet > Spotr), kartu spotu s fotkami a navigací, filtr kategorií nahoře. Co nefunguje nebo je divné, pošli screenshot a pár slov.

Popis appky (návrh, do App Storu až ve fázi 3):

> Spotr je mapa street spotů pro BMX, skate, scoot a inline. Spot uložíš z fotky na pár ťuků, appka pozná polohu z fotky a ty jen doladíš pin. Railům, bednám, schodům a transitionům dává barvy a ikonky, takže na mapě hned vidíš, co kde je. Import map z Google My Maps i souborů. Zdarma, bez reklam, bez předplatného.

Export compliance: appka nepoužívá vlastní šifrování (`ITSAppUsesNonExemptEncryption = NO` v `project.yml`).
