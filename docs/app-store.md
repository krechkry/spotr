# Build na iPhone, TestFlight a App Store

Stav (2026-12-20): **Spotr 1.1 je v App Storu od 2026-12-13. Verze 1.2 s buildem 45 je od Applu schválená a čeká, až ji Krystof vydá (Pending Developer Release). Krystof zvolil B: novinky z buildu 46 vyjdou jako verze 1.2.1 s buildem 47. Od 2026-12-22 byl pro 1.2.1 build 48 (navíc spoty komunity i z oddálené mapy a parky v Cestovateli), od 2026-12-23 je build 49 (navíc opravy z auditu), v TestFlightu ve Spotr Beta. Verze 1.2.1 v App Store Connect jde založit až po vydání 1.2, viz [Verze 1.2.1](#verze-121-build-50).** Dřív (2026-11-30): appka v App Store Connect založená ("Spotr: Street Spots"), Spotr 0.1 (build 4) nahraný do TestFlightu a zpracovaný (VALID). Build 4 má úpravy z testu buildu 3 (bez řádku ikonek, bez ukázkových spotů, menu zleva přes celou obrazovku, ikona mapy, Jazyk v menu). Dál interní testování (checklist níž, bod 6).

## Verze 1.1 od buildu 41: co je jinak při buildu
- Nové oprávnění **Associated Domains** (`applinks:krechkry.github.io`). `scripts/testflight.sh` ho u App ID zapne a profil vyrobí sám přes API klíč (ověřeno 2026-12-12: `--jen-archiv` i export pro App Store bez nahrání prošly, v podepsané appce oprávnění je). Ručně v portálu nic.
- Soubor pro Apple v repu `krechkry/krechkry.github.io` je živý (2026-12-12) i na serveru Applu. iPhone si ho stáhne při instalaci appky. Po změně souboru drží server Applu starou verzi asi hodinu.
- Zkouška bez čekání na server Applu: jen pro simulátor zbuildit s kopií `Config/Spotr.entitlements`, kde je `applinks:krechkry.github.io?mode=developer` (`CODE_SIGN_ENTITLEMENTS=<kopie>`), do projektu ji nedávat.
- Schéma CloudKitu beze změny.

## Verze 1.2 (větev `v1.2`, TestFlight od buildu 44, do App Storu build 45)
Build 44 je první build verze 1.2, z větve `v1.2` (35793e4 a číslo verze), nahraný 2026-12-13 kolem 10:07 přes API klíč, VALID, ve skupině Spotr Beta, beta review odeslaná (první build nové verze, čeká na Apple). Interní testeři ho mají hned. Verze 1.2 v App Store Connect (stránka pro vydání) je od 2026-12-17 s buildem 45, viz [Vydání 1.2 v App Storu](#vydání-12-v-app-storu-připraveno-2026-12-17-build-45). Verze 1.1 je v App Storu od 2026-12-13. Schéma CloudKitu beze změny, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-13).

What to Test (build 44, verze 1.2, en-GB):

> Spotr 1.2, new in this build: tap a pin and the map moves the spot to the middle of the free map above the card, without zooming. Check it with the small card and after pulling the card up. Swipe the spot card left to jump to the next spot nearby and right to go back. Try swiping over the name and over the photo: on a spot with one photo, a swipe over the photo switches the spot, on a spot with more photos it flips through the photos. Pull the card up and scroll it, nothing should jump. The first time you open a spot with others nearby, the card briefly slides aside to show the next one, only once. Everything from 1.1 is in here too. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 44, cs):

> Spotr 1.2, novinky v tomhle buildu: po ťuknutí na pin se mapa posune, aby byl spot uprostřed volné mapy nad kartou, bez přiblížení. Zkus to s malou kartou i po vytažení karty nahoru. Swipe karty spotu doleva přepne na další spot v okolí, doprava zpět. Zkus swipe přes název i přes fotku: u spotu s jednou fotkou swipe po fotce přepne spot, u spotu s víc fotkami listuje fotkami. Vytáhni kartu nahoru a scrolluj, nic nemá skákat. Když poprvé otevřeš spot a v okolí jsou další, karta krátce vyjede do strany a ukáže další, jen jednou. Je tu i všechno z verze 1.1. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

Build 45 je druhý build verze 1.2 a ten jde do App Storu, z větve `v1.2` (5159cc5, jen číslo buildu nad 22dafaa), nahraný 2026-12-17 kolem 15:23 přes API klíč, zpracovaný (VALID) 15:45, ve skupině Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW), připojený k verzi 1.2. Navíc proti 44: přebití filtru fotek (Je to spot, poslat ke schválení) a oprava mazání fotek v Upravit. What to Test anglicky i česky nastavené přes API.

What to Test (build 45, verze 1.2, en-GB):

> Spotr 1.2, the build for the App Store. New in this build: when Spotr says a photo doesn't look like a spot, you can tap "It's a spot, send for review". Try it when adding a spot, in Edit, with Add photos on a spot card and on someone else's spot. The photo stays, but others see it only after a moderator approves it. Also delete a photo in Edit: tap the cross, Save, open Edit again and switch to another app and back. The photo must not come back. From build 44: tap a pin and the map centers the spot above the card, swipe the card left and right to jump between spots nearby. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 45, cs):

> Spotr 1.2, build pro App Store. Novinky v tomhle buildu: když Spotr řekne, že fotka nevypadá jako spot, můžeš ťuknout na Je to spot, poslat ke schválení. Zkus to při přidání spotu, v Upravit, u Přidat fotky na kartě i u cizího spotu. Fotka zůstane, ale ostatní ji uvidí až po schválení moderátorem. Smaž taky fotku v Upravit: křížek, Uložit, znovu Upravit a přepni do jiné appky a zpět. Fotka se nesmí vrátit. Z buildu 44: po ťuknutí na pin mapa posune spot doprostřed nad kartu, swipe karty doleva a doprava přepíná mezi spoty v okolí. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

Build 46 je třetí build verze 1.2, z větve `v1.2` (20dbbf3, jen číslo buildu nad 8093d24), nahraný 2026-12-20 kolem 00:44 přes API klíč (`scripts/testflight.sh`), zpracovaný (VALID) hned, ve skupině Spotr Beta, beta review schválená (APPROVED, 2026-12-20 hned po odeslání), externí testeři ho mají. Navíc proti 45: tlačítko Moje poloha se směrem pohledu, Navrhnout úpravu u cizích spotů (autor přijme, po 7 dnech moderace), oprava sekání s hodně spoty a limit mezipaměti komunity (Menu > Účet > Místo v tomto iPhonu, Vyčistit mezipaměť komunity). Typ `EditSuggestion` je v Production (ověřeno 2026-12-20). What to Test anglicky i česky nastavené přes API. **Do verze 1.2 v App Store Connect připojený není**, verze 1.2 už byla s buildem 45 schválená, viz [Vydání 1.2 s buildem 46](#vydání-12-s-buildem-46-krystof-rozhodne).

What to Test (build 46, verze 1.2, en-GB):

> Spotr 1.2, build 46, the new build for the App Store. New in this build: the My location button bottom right above +. First tap shows the blue dot and the map follows you, second tap adds the way you're facing (the map turns with you), third tap puts north back up. Suggest an edit on someone else's public spot (spot card > Suggest an edit): fix the name, type, description or pin and send it. The author gets a notification and accepts or declines with one tap. If the author doesn't answer in 7 days, moderation decides (role Moderator or LVL 21+ votes). An accepted edit gives you points. Fixed freezes with lots of spots and a smaller community cache: Menu > Account > Storage on this iPhone shows what takes space, with Clear community cache. Still in 1.2: "It's a spot, send for review" when the photo filter gets it wrong (a moderator approves the photo), deleting and adding photos in Edit, tap a pin and the map centers the spot above the card, swipe the card to jump between spots nearby. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 46, cs):

> Spotr 1.2, build 46, nový build pro App Store. Novinky v tomhle buildu: tlačítko Moje poloha vpravo dole nad +. První ťuknutí ukáže modrou tečku a mapa jede za tebou, druhé přidá směr pohledu (mapa se otáčí s tebou), třetí vrátí sever nahoru. Navrhnout úpravu u cizího veřejného spotu (karta spotu > Navrhnout úpravu): oprav název, typ, popis nebo pin a pošli. Autorovi přijde upozornění a jedním ťuknutím návrh přijme nebo odmítne. Když 7 dní nereaguje, rozhodne moderace (role Moderator nebo hlasy LVL 21+). Přijatý návrh ti dá body. Opravené sekání u hodně spotů a menší mezipaměť komunity: Menu > Účet > Místo v tomto iPhonu ukáže, co zabírá místo, s tlačítkem Vyčistit mezipaměť komunity. Dál v 1.2: Je to spot, poslat ke schválení, když se filtr fotek spletne (fotku schválí moderátor), mazání a přidávání fotek v Upravit, po ťuknutí na pin mapa posune spot doprostřed nad kartu, swipe karty přepíná mezi spoty v okolí. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

### Co testovat (build 46, verze 1.2)
1. **Moje poloha:** venku ťukni na tlačítko vpravo dole nad +. Modrá tečka, mapa jede za tebou. Druhé ťuknutí: mapa se otáčí podle toho, kam se díváš, u tečky kužel. Třetí: sever nahoru. Posun mapy prstem sledování vypne. Při prvním ťuknutí otázka na polohu, po odmítnutí přeškrtnuté tlačítko s vysvětlením a Otevřít Nastavení.
2. **Navrhnout úpravu** dvěma iCloud účty, postup v [roadmap](roadmap.md) (Test na telefonu dvěma iCloud účty): návrh, přijetí, odmítnutí, upozornění, body.
3. **Sekání a místo v telefonu:** appka s hodně spoty se po uložení nezasekne. Menu > Účet > Místo v tomto iPhonu ukáže čísla, Vyčistit mezipaměť komunity je zmenší, tvoje spoty a seznamy zůstanou.
4. Dál všechno z buildu 45 a 44 níž.

### Co testovat (build 45, verze 1.2)
1. **Přebití filtru u nového spotu:** přidej spot z fotky, kterou filtr označí (byt nebo kancelář zevnitř, kresba). V otázce ťukni na Je to spot, poslat ke schválení. Spot se uloží a čeká na schválení, z druhého účtu není vidět.
2. **Přebití u schváleného spotu:** v Upravit nebo přes Přidat fotky na kartě přidej takovou fotku. Spot zůstává vidět se starými fotkami, nová fotka se ostatním ukáže až po schválení.
3. **Cizí spot:** přidej přebitou fotku k cizímu veřejnému spotu, zkontroluje ji autor spotu a moderátor.
4. **Moderace (role Moderator):** Menu > Moderace, karta Fotka ke kontrole. Fajfka fotku pustí, křížek zamítne s důvodem, autorovi přijde upozornění a fotka zůstane jen u něj.
5. **Screenshot** přebít nejde.
6. **Mazání fotek v Upravit:** křížek, Uložit, znovu Upravit, přepnout do jiné appky a zpět. Fotka se nesmí vrátit, ani u zveřejněného spotu (zmizí i z komunity). Křížek jde trefit snadno a nepere se s podržením pro pořadí.
7. Dál všechno z buildu 44 níž.

### Co testovat (build 44, verze 1.2)
1. **Vycentrování:** ťukni na pin. Mapa posune spot doprostřed volné mapy mezi lištou nahoře a kartou, přiblížení se nemění. Totéž s vytaženou kartou, s filtrem i bez, ze seznamu spotů na jednom místě a z upozornění.
2. **Swipe přes název:** doleva další nejbližší spot, doprava zpět. Mapa se na každý spot posune sama.
3. **Swipe přes fotku:** spot s jednou fotkou přepne spot, spot s víc fotkami listuje fotkami.
4. **Vytažení a scroll karty:** karta jde vytáhnout nahoru a scrollovat, swipe do strany přitom nepřekáží.
5. **Nápověda:** při prvním otevření spotu, když jsou v okolí další, karta po vteřině krátce vyjede do strany. Podruhé už ne.
6. Dál všechno z 1.1 (build 43): krátký odkaz na spot, moderace po fotkách, videa.

## Verze 1.2.1 (build 50)
**Build 50 (2026-12-24) nahrazuje pro 1.2.1 build 49.** Navíc proti 49: opravy z kontroly auditu (spot kamaráda v crew zveřejní a zruší jen on sám, zveřejněný spot, o kterém telefon neví, že je nový, jde přes moderaci, opakované stažení každé fotky, fotka bez veřejné kopie spot nezdrží navždy, přebitá fotka se po chybě nahraje znovu, vnitřní chyba serveru nepošle spot bez moderace). Krystof build schválil 2026-12-24 ("50 ano"). Z větve `v1.2` (165f5ca, číslo buildu ve fe6b511), nahraný 2026-12-24 kolem 02:29 přes API klíč (`scripts/testflight.sh`), archiv v `SPOTR/backups/Spotr-1.2.1-build50.xcarchive`. Zpracovaný (VALID), What to Test anglicky i česky nastavené přes API (před odesláním k review), ve skupině Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW). Schéma CloudKitu beze změny.

What to Test (build 50, verze 1.2.1, en-GB):

> Spotr 1.2.1, build 50, the next App Store update after 1.2. New since build 49, fixes: only the rider who added a spot can share it with the community or stop sharing it, also in a crew (before, the crew founder could share a crew mate's spot in Edit and everyone in the crew saw Stop). A shared spot that isn't in the community yet goes to the moderators when your phone doesn't know it was checked. Every photo that failed on a weak signal tries again on its own, not only the first one. A new spot with a photo or video that can't be prepared for the community no longer waits forever: after three tries the photo is left out and stays only with you, the spot card says how many. If no photo is left, the spot doesn't go public and the card says why. A photo sent for review ("It's a spot, send for review") that failed to upload tries again on its own. From build 49: photos on someone else's spot load even when you open the card right after starting Spotr, and photos or videos that failed on a weak signal try again on their own. Your public spot and street knowledge upload again on their own after a bad signal, until then the spot card says "Waiting to upload". A new spot goes to the moderators correctly even when a photo upload fails at first. Public spots of your crew mates are uploaded only by their own phones. Importing a map no longer merges your place into someone else's public spot nearby. Saving in Edit no longer deletes photos that arrived while you were editing. Adding several spots at once no longer says that spots without a description stay private. From build 48: community spots load when you zoom out, with a small "Loading community spots…" label under the top bar (tap it to try again if it fails), and skateparks and pumptracks with your own photo count towards the Traveller badges. New in 1.2.1: the My location button bottom right above +. First tap shows the blue dot and the map follows you, second tap adds the way you're facing (the map turns with you), third tap puts north back up. Suggest an edit on someone else's public spot (spot card > Suggest an edit): fix the name, type, description or pin and send it. The author gets a notification and accepts or declines with one tap. If the author doesn't answer in 7 days, moderation decides (role Moderator or LVL 21+ votes). An accepted edit gives you points. Fixed freezes with lots of spots and a smaller community cache: Menu > Account > Storage on this iPhone shows what takes space, with Clear community cache. Already in 1.2: "It's a spot, send for review" when the photo filter gets it wrong (a moderator approves the photo), deleting and adding photos in Edit, tap a pin and the map centers the spot above the card, swipe the card to jump between spots nearby. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 50, cs):

> Spotr 1.2.1, build 50, další aktualizace v App Storu po 1.2. Nové proti buildu 49, opravy: zveřejnit spot a zrušit zveřejnění může jen ten, kdo spot přidal, i v crew (dřív mohl zakladatel crew v Upravit zveřejnit spot kamaráda a Stop u zveřejnění viděl každý člen crew). Zveřejněný spot, který ještě není ve veřejné databázi, jde ke kontrole moderátorovi, když telefon neví, že už ji prošel. Každá fotka, která se kvůli slabému signálu nestáhla, se zkusí znovu sama, ne jen první. Nový spot s fotkou nebo videem, které nejde připravit pro komunitu, už nečeká navždy: po třech pokusech se fotka vynechá a zůstane jen u tebe, karta spotu řekne kolik. Když nezbude žádná fotka, spot nejde ven a karta napíše proč. Fotka poslaná ke schválení (Je to spot, poslat ke schválení), která se nenahrála, se zkusí znovu sama. Z buildu 49: fotky u cizího spotu se načtou, i když kartu otevřeš hned po spuštění Spotru, a fotky nebo videa, které se kvůli slabému signálu nestáhly, se zkusí znovu samy. Zveřejněný spot a street knowledge se po slabém signálu nahrají samy, do té doby karta spotu píše Čeká na nahrání. Nový spot jde ke kontrole moderátorovi správně, i když se nějaká fotka napoprvé nenahraje. Veřejné spoty kamarádů z crew nahrává jen jejich vlastní telefon. Import mapy už nesloučí tvoje místo do cizího veřejného spotu poblíž. Uložení v Upravit už nesmaže fotky, které přibyly během úpravy. Přidání víc spotů najednou už nepíše, že spoty bez popisu zůstanou jen u tebe. Z buildu 48: spoty komunity se načtou i při oddálené mapě, se štítkem Načítám spoty komunity… pod lištou (když se to nepovede, ťuknutím zkusíš znovu), a skateparky a pumptracky s vlastní fotkou se počítají do odznaků Cestovatel. Novinky v 1.2.1: tlačítko Moje poloha vpravo dole nad +. První ťuknutí ukáže modrou tečku a mapa jede za tebou, druhé přidá směr pohledu (mapa se otáčí s tebou), třetí vrátí sever nahoru. Navrhnout úpravu u cizího veřejného spotu (karta spotu > Navrhnout úpravu): oprav název, typ, popis nebo pin a pošli. Autorovi přijde upozornění a jedním ťuknutím návrh přijme nebo odmítne. Když 7 dní nereaguje, rozhodne moderace (role Moderator nebo hlasy LVL 21+). Přijatý návrh ti dá body. Opravené sekání u hodně spotů a menší mezipaměť komunity: Menu > Účet > Místo v tomto iPhonu ukáže, co zabírá místo, s tlačítkem Vyčistit mezipaměť komunity. Už ve verzi 1.2: Je to spot, poslat ke schválení, když se filtr fotek spletne (fotku schválí moderátor), mazání a přidávání fotek v Upravit, po ťuknutí na pin mapa posune spot doprostřed nad kartu, swipe karty přepíná mezi spoty v okolí. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

Build 49 (předchozí):
**Build 49 (2026-12-23) nahrazuje pro 1.2.1 build 48.** Navíc proti 48: opravy z auditu (fotky u cizího spotu hned po startu a po slabém signálu, zveřejněný spot a street knowledge se po chybě nahrají samy s Čeká na nahrání na kartě, crew spoty kamarádů nahrává jen jejich telefon, moderace při neúspěšném nahrání fotky a při výpadku sítě, import nesloučí místo do cizího spotu, Upravit nesmaže fotky, které přibyly během úpravy, víc spotů najednou bez nepravdivé hlášky). Z větve `v1.2` (ff957ca, číslo buildu nad a57d50a), nahraný 2026-12-23 kolem 16:53 přes API klíč (`scripts/testflight.sh`), archiv v `SPOTR/backups/Spotr-1.2.1-build49.xcarchive`. Zpracovaný (VALID), What to Test anglicky i česky nastavené přes API, ve skupině Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW). Schéma CloudKitu beze změny.

What to Test (build 49, verze 1.2.1, en-GB):

> Spotr 1.2.1, build 49, the next App Store update after 1.2. New since build 48, fixes: photos on someone else's spot load even when you open the card right after starting Spotr, and photos or videos that failed on a weak signal try again on their own. Your public spot and street knowledge upload again on their own after a bad signal, until then the spot card says "Waiting to upload". A new spot goes to the moderators correctly even when a photo upload fails at first. Public spots of your crew mates are uploaded only by their own phones. Importing a map no longer merges your place into someone else's public spot nearby. Saving in Edit no longer deletes photos that arrived while you were editing. Adding several spots at once no longer says that spots without a description stay private. From build 48: community spots load when you zoom out, with a small "Loading community spots…" label under the top bar (tap it to try again if it fails), and skateparks and pumptracks with your own photo count towards the Traveller badges. New in 1.2.1: the My location button bottom right above +. First tap shows the blue dot and the map follows you, second tap adds the way you're facing (the map turns with you), third tap puts north back up. Suggest an edit on someone else's public spot (spot card > Suggest an edit): fix the name, type, description or pin and send it. The author gets a notification and accepts or declines with one tap. If the author doesn't answer in 7 days, moderation decides (role Moderator or LVL 21+ votes). An accepted edit gives you points. Fixed freezes with lots of spots and a smaller community cache: Menu > Account > Storage on this iPhone shows what takes space, with Clear community cache. Already in 1.2: "It's a spot, send for review" when the photo filter gets it wrong (a moderator approves the photo), deleting and adding photos in Edit, tap a pin and the map centers the spot above the card, swipe the card to jump between spots nearby. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 49, cs):

> Spotr 1.2.1, build 49, další aktualizace v App Storu po 1.2. Nové proti buildu 48, opravy: fotky u cizího spotu se načtou, i když kartu otevřeš hned po spuštění Spotru, a fotky nebo videa, které se kvůli slabému signálu nestáhly, se zkusí znovu samy. Zveřejněný spot a street knowledge se po slabém signálu nahrají samy, do té doby karta spotu píše Čeká na nahrání. Nový spot jde ke kontrole moderátorovi správně, i když se nějaká fotka napoprvé nenahraje. Veřejné spoty kamarádů z crew nahrává jen jejich vlastní telefon. Import mapy už nesloučí tvoje místo do cizího veřejného spotu poblíž. Uložení v Upravit už nesmaže fotky, které přibyly během úpravy. Přidání víc spotů najednou už nepíše, že spoty bez popisu zůstanou jen u tebe. Z buildu 48: spoty komunity se načtou i při oddálené mapě, se štítkem Načítám spoty komunity… pod lištou (když se to nepovede, ťuknutím zkusíš znovu), a skateparky a pumptracky s vlastní fotkou se počítají do odznaků Cestovatel. Novinky v 1.2.1: tlačítko Moje poloha vpravo dole nad +. První ťuknutí ukáže modrou tečku a mapa jede za tebou, druhé přidá směr pohledu (mapa se otáčí s tebou), třetí vrátí sever nahoru. Navrhnout úpravu u cizího veřejného spotu (karta spotu > Navrhnout úpravu): oprav název, typ, popis nebo pin a pošli. Autorovi přijde upozornění a jedním ťuknutím návrh přijme nebo odmítne. Když 7 dní nereaguje, rozhodne moderace (role Moderator nebo hlasy LVL 21+). Přijatý návrh ti dá body. Opravené sekání u hodně spotů a menší mezipaměť komunity: Menu > Účet > Místo v tomto iPhonu ukáže, co zabírá místo, s tlačítkem Vyčistit mezipaměť komunity. Už ve verzi 1.2: Je to spot, poslat ke schválení, když se filtr fotek spletne (fotku schválí moderátor), mazání a přidávání fotek v Upravit, po ťuknutí na pin mapa posune spot doprostřed nad kartu, swipe karty přepíná mezi spoty v okolí. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

Build 48 (předchozí):
**Build 48 (2026-12-22) nahrazuje pro 1.2.1 build 47.** Navíc proti 47: spoty komunity se načtou i při oddálené mapě (dřív jen výřez do asi 35 km, jinak nic, proto Krystof neviděl nové spoty v Brně a v Maroku), štítek Načítám spoty komunity… a chyba se Zkusit znovu nahoře pod lištou, skateparky a pumptracky s vlastní fotkou v odznacích Cestovatel. Z větve `v1.2` (f90005d, číslo buildu nad 2dfc945 a 6972493), nahraný 2026-12-22 kolem 21:16 přes API klíč (`scripts/testflight.sh`), archiv v `SPOTR/backups/Spotr-1.2.1-build48.xcarchive`. Zpracovaný (VALID) po asi 70 minutách, ve skupině Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW), What to Test anglicky i česky nastavené přes API (před odesláním k review). Schéma CloudKitu beze změny.

What to Test (build 48, verze 1.2.1, en-GB):

> Spotr 1.2.1, build 48, the next App Store update after 1.2. New since build 47: community spots now load when you zoom out. Zoom out to the whole country, Europe or the world and spots from other cities and countries show up as bubbles right away, no need to zoom in first. While they download, a small "Loading community spots…" label shows under the top bar. If the download fails, the label says so: tap it to try again. Skateparks and pumptracks with your own photo now count towards the Traveller badges. New in 1.2.1: the My location button bottom right above +. First tap shows the blue dot and the map follows you, second tap adds the way you're facing (the map turns with you), third tap puts north back up. Suggest an edit on someone else's public spot (spot card > Suggest an edit): fix the name, type, description or pin and send it. The author gets a notification and accepts or declines with one tap. If the author doesn't answer in 7 days, moderation decides (role Moderator or LVL 21+ votes). An accepted edit gives you points. Fixed freezes with lots of spots and a smaller community cache: Menu > Account > Storage on this iPhone shows what takes space, with Clear community cache. Already in 1.2: "It's a spot, send for review" when the photo filter gets it wrong (a moderator approves the photo), deleting and adding photos in Edit, tap a pin and the map centers the spot above the card, swipe the card to jump between spots nearby. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 48, cs):

> Spotr 1.2.1, build 48, další aktualizace v App Storu po 1.2. Nové proti buildu 47: spoty komunity se načtou i při oddálené mapě. Oddal mapu na celou republiku, Evropu nebo svět a spoty z jiných měst a zemí se hned ukážou jako bubliny, není potřeba přibližovat. Když se stahují, ukáže se nahoře pod lištou malý štítek Načítám spoty komunity… Když se stažení nepovede, štítek to řekne a ťuknutím to zkusíš znovu. Skateparky a pumptracky s vlastní fotkou se počítají do odznaků Cestovatel. Novinky v 1.2.1: tlačítko Moje poloha vpravo dole nad +. První ťuknutí ukáže modrou tečku a mapa jede za tebou, druhé přidá směr pohledu (mapa se otáčí s tebou), třetí vrátí sever nahoru. Navrhnout úpravu u cizího veřejného spotu (karta spotu > Navrhnout úpravu): oprav název, typ, popis nebo pin a pošli. Autorovi přijde upozornění a jedním ťuknutím návrh přijme nebo odmítne. Když 7 dní nereaguje, rozhodne moderace (role Moderator nebo hlasy LVL 21+). Přijatý návrh ti dá body. Opravené sekání u hodně spotů a menší mezipaměť komunity: Menu > Účet > Místo v tomto iPhonu ukáže, co zabírá místo, s tlačítkem Vyčistit mezipaměť komunity. Už ve verzi 1.2: Je to spot, poslat ke schválení, když se filtr fotek spletne (fotku schválí moderátor), mazání a přidávání fotek v Upravit, po ťuknutí na pin mapa posune spot doprostřed nad kartu, swipe karty přepíná mezi spoty v okolí. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

Build 47 (předchozí):
Krystof 2026-12-20 zvolil B: verze 1.2 vychází s buildem 45, novinky z buildu 46 jako **1.2.1**. Build 47 je stejný kód jako build 46 (20dbbf3), jen `MARKETING_VERSION = 1.2.1` a `CURRENT_PROJECT_VERSION = 47` (commit afa25cf na `v1.2`, CI zelené). Nahraný 2026-12-20 kolem 01:50 přes API klíč (`scripts/testflight.sh`), zpracovaný (VALID), ve skupině Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW), What to Test anglicky i česky nastavené přes API. Archiv v `SPOTR/backups/Spotr-1.2.1-build47.xcarchive`.

**Verze 1.2.1 v App Store Connect je založená (2026-12-24)** s buildem 50 a texty níž, přečtené zpátky přes API. Dřív: dokud je 1.2 ve stavu Pending Developer Release, Apple novou verzi založit nedovolí (API 2026-12-20: 409 "You cannot create a new version of the App in the current state"). Hned po vydání 1.2 ji Claude založí (iOS, ruční vydání), připojí build 48 a uloží texty níž. Popis, promo text, klíčová slova, URL a screenshoty se přenesou z 1.2 samy.

### Vydání 1.2.1: Krystof klikne
1. [x] Na stránce **iOS App 1.2** > **Release This Version**. Verze 1.2 vyjde s buildem 45. (Pak Claude mergne `v1.2` do `main`.)
2. [x] Napiš Claudovi "1.2 je venku". Claude založí verzi 1.2.1, připojí build 50, uloží What's New (cs, en-GB, en-US) a poznámky pro Apple a přečte je zpátky.
3. [ ] Vyzkoušej build 50 z TestFlightu (What to Test výš, zbytek jako [build 46](#co-testovat-build-46-verze-12)). Hlavně: oddal mapu na celou ČR a Evropu, spoty z Brna a jiných měst se ukážou bez přibližování, nahoře se ukáže Načítám spoty komunity….
4. [ ] Na stránce **iOS App 1.2.1** zkontroluj What's New, Build **50** a **Manually release this version**.
5. [ ] **Add for Review** > souhrn > **Submit to App Review**.
6. [ ] Po schválení (Pending Developer Release): **Release This Version**.
7. [ ] Kdyby Apple verzi vrátil (Rejected), pošli Claudovi text z **Resolution Center**.

What to Test (build 47, verze 1.2.1, en-GB):

> Spotr 1.2.1, build 47, the next App Store update after 1.2. Same app as build 46, only the version number changed. New in 1.2.1: the My location button bottom right above +. First tap shows the blue dot and the map follows you, second tap adds the way you're facing (the map turns with you), third tap puts north back up. Suggest an edit on someone else's public spot (spot card > Suggest an edit): fix the name, type, description or pin and send it. The author gets a notification and accepts or declines with one tap. If the author doesn't answer in 7 days, moderation decides (role Moderator or LVL 21+ votes). An accepted edit gives you points. Fixed freezes with lots of spots and a smaller community cache: Menu > Account > Storage on this iPhone shows what takes space, with Clear community cache. Already in 1.2: "It's a spot, send for review" when the photo filter gets it wrong (a moderator approves the photo), deleting and adding photos in Edit, tap a pin and the map centers the spot above the card, swipe the card to jump between spots nearby. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 47, cs):

> Spotr 1.2.1, build 47, další aktualizace v App Storu po 1.2. Stejná appka jako build 46, změnilo se jen číslo verze. Novinky v 1.2.1: tlačítko Moje poloha vpravo dole nad +. První ťuknutí ukáže modrou tečku a mapa jede za tebou, druhé přidá směr pohledu (mapa se otáčí s tebou), třetí vrátí sever nahoru. Navrhnout úpravu u cizího veřejného spotu (karta spotu > Navrhnout úpravu): oprav název, typ, popis nebo pin a pošli. Autorovi přijde upozornění a jedním ťuknutím návrh přijme nebo odmítne. Když 7 dní nereaguje, rozhodne moderace (role Moderator nebo hlasy LVL 21+). Přijatý návrh ti dá body. Opravené sekání u hodně spotů a menší mezipaměť komunity: Menu > Účet > Místo v tomto iPhonu ukáže, co zabírá místo, s tlačítkem Vyčistit mezipaměť komunity. Už ve verzi 1.2: Je to spot, poslat ke schválení, když se filtr fotek spletne (fotku schválí moderátor), mazání a přidávání fotek v Upravit, po ťuknutí na pin mapa posune spot doprostřed nad kartu, swipe karty přepíná mezi spoty v okolí. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

### Texty 1.2.1 pro App Store Connect
Jen novinky proti 1.2 s buildem 45 (Moje poloha, Navrhnout úpravu, oprava sekání a mezipaměti komunity, od buildu 48 spoty komunity i z oddálené mapy a parky v Cestovateli, od buildu 49 opravy z auditu). Uložit hned po založení verze 1.2.1.

What's New 1.2.1 (EN, en-GB i en-US):

> NEW
> - The My Location button shows where you are and which way you're facing.
> - Spotted a mistake on a spot? Suggest an edit: the author accepts it with one tap, and if they don't answer in 7 days, the moderators decide. Accepted edits earn you points.
>
> IMPROVED
> - Community spots now load when you zoom out, and you can see when they're loading.
> - Faster, smoother map, a smaller community cache and a button to clear it in Account.
> - Skateparks and pumptracks with your own photo now count towards the Traveller badges.
>
> FIXED
> - Photos on community spots, more reliable spot sharing.

Co je nového 1.2.1 (cs):

> NOVĚ
> - Tlačítko Moje poloha ukáže, kde jsi a kam se díváš.
> - Vidíš u spotu chybu? Navrhni úpravu: autor ji jedním ťuknutím přijme, a když 7 dní nereaguje, rozhodne moderace. Přijatý návrh ti dá body.
>
> LÉPE
> - Spoty komunity se načtou i při oddálené mapě a vidíš, když se stahují.
> - Rychlejší a plynulejší mapa, menší mezipaměť komunity a tlačítko na její vyčištění v Účtu.
> - Skateparky a pumptracky s vlastní fotkou se počítají do odznaků Cestovatel.
>
> OPRAVENO
> - Fotky u spotů komunity, spolehlivější zveřejňování spotů.

Poznámky pro Apple 1.2.1: text z verze 1.2 (v ASC) s těmito změnami, 3994 ze 4000 znaků:
- How to test: místo výčtu karty jen "Tap a pin to open the spot card."
- Filtr: bez "(videos: a few frames)", "Filter override:" bez "(new in 1.2)".
- Za řádek Filter override nový řádek:
  > - Suggest an edit (new in 1.2.1): riders can propose changes to someone else's public spot (text fields, pin within 150 m). Only the author applies it; after 7 days moderators or level 21+ votes decide.
- Other notes místo New in 1.2 a polohy:
  > - New in 1.2.1: Suggest an edit and a My Location button with heading. No new permissions.
  > - Location permission is asked only when the user taps My Location. Location and heading are only shown on the map, never stored or sent.
- Sdílení: "(Universal Links), otherwise a page with the App Store link", bez věty "A public link holds only the spot ID" (zůstává "Private data sits after the # and is not sent to the server.").

## Vydání 1.2 v App Storu (připraveno 2026-12-17, build 45)
Stav 2026-12-20 (přes API): verze **1.2** je ve stavu **PENDING_DEVELOPER_RELEASE** s buildem **45**. Krystof ji poslal ke kontrole 2026-12-19 ráno, Apple ji schválil, čeká na ruční vydání. Ve schválené verzi nejde build vyměnit ani změnit What's New a poznámky pro Apple. Build 46 je proto jen v TestFlightu, nic ve verzi 1.2 se neměnilo.

Stav 2026-12-17: verze **1.2** v App Store Connect je založená přes API a má připojený **build 45** (Spotr 1.2 z větve `v1.2`, 5159cc5). Vydání **ručně** (Manually release this version). What's New je pro en-GB, en-US (stejný anglický text) a cs: swipe mezi spoty, vycentrování nad kartou, přebití filtru fotek se schválením moderátorem a oprava mazání fotek v Upravit. Poznámky pro Apple jsou převzaté z 1.1, doplněné o přebití filtru (fotka jde ven až po schválení moderátorem) a o vycentrování a swipe (bez nových dat a oprávnění), zkrácené na 3974 ze 4000 znaků. Popis, promo text, klíčová slova, URL a 10 screenshotů pro en-GB, en-US a cs se přenesly z 1.1 samy, kontakt pro App Review taky (ověřeno přes API). Kategorie, věk, cena, země a App Privacy patří k appce, ne k verzi, zůstávají z 1.1. Schéma CloudKitu se od 1.1 nezměnilo. **Nic není odeslané ke kontrole pro App Store.**

### Vydání 1.2 s buildem 46: Krystof rozhodne
**Rozhodnuto 2026-12-20: B.** 1.2 vychází s buildem 45, novinky z buildu 46 jako 1.2.1 s buildem 47, viz [Verze 1.2.1](#verze-121-build-50). Volba A už neplatí.

Build 45 nemá Moje poloha, Navrhnout úpravu ani opravu sekání a 1 GB mezipaměti. Dvě cesty:

**A) Build 46 do verze 1.2 (doporučeno, oprava sekání je pro jezdce s hodně spoty důležitá, vydání se posune asi o den kvůli nové kontrole):**
1. [ ] Vyzkoušej build 46 z TestFlightu ([Co testovat (build 46)](#co-testovat-build-46-verze-12)).
2. [ ] Na [appstoreconnect.apple.com](https://appstoreconnect.apple.com) > Aplikace > **Spotr: Where to Ride** > **iOS App 1.2**: odmítni schválenou binárku (Reject Binary, Developer Reject). Verze přejde do stavu Developer Rejected a jde znovu upravit.
3. [ ] Napiš Claudovi. Vymění build 45 za 46 a uloží připravené What's New a poznámky pro Apple (texty níž v [Připravené texty pro build 46](#připravené-texty-pro-build-46-uložit-až-po-developer-reject)) a přečte je zpátky.
4. [ ] **Add for Review** > souhrn > **Submit to App Review**.
5. [ ] Po schválení: **Release This Version**. Pak Claude mergne `v1.2` do `main` (napiš "1.2 je venku").

**B) Vydat 1.2 hned s buildem 45:** na stránce verze 1.2 **Release This Version**. Build 46 pak nejde použít (má číslo verze 1.2): Claude zvedne verzi na 1.2.1, nahraje build 47 a připraví verzi 1.2.1 s texty níž.

### Vydání 1.2: Krystof klikne
Původní checklist pro build 45. Body 1 až 3 hotové (odesláno 2026-12-19, schváleno), dál platí volba A nebo B výš.

Na [appstoreconnect.apple.com](https://appstoreconnect.apple.com) > Aplikace > **Spotr: Where to Ride** > vlevo **iOS App 1.2**.

1. [x] **Vyzkoušej build 45 (Spotr 1.2) na telefonu z TestFlightu.** Bez toho Add for Review nedělej. Podrobně [Co testovat (build 45)](#co-testovat-build-45-verze-12). Projdi hlavně:
   - **Přebití filtru fotek:** fotka, o které Spotr řekne, že nevypadá jako spot (třeba byt nebo kancelář zevnitř), > Je to spot, poslat ke schválení. Při přidání spotu, v Upravit, u Přidat fotky na kartě a u cizího spotu. Z druhého telefonu ji nesmí být vidět, dokud ji neschválíš v Menu > Moderace (karta Fotka ke kontrole).
   - **Mazání fotek v Upravit:** křížek, Uložit, znovu Upravit, přepnout do jiné appky a zpět. Fotka se nesmí vrátit, ani u zveřejněného spotu.
   - **Vycentrování a swipe** (z buildu 44): ťuk na pin, swipe karty doleva a doprava přes název i přes fotku.
   - Co nesedí, do inboxu, opravím, nahraju další build a připojím ho místo 45.
2. [x] **Zkontroluj na stránce verze 1.2:** What's New u English (UK), English (U.S.) a češtiny, Build **45**, Version Release **Manually release this version**, App Review Information > Notes (doplněné o přebití filtru). Kontakt pro App Review se přenesl z 1.1. App Privacy se nemění (přebití filtru ani swipe nesbírají nic nového).
3. [x] **Add for Review** (vpravo nahoře) > zkontrolovat souhrn > **Submit to App Review**.
4. [ ] Po schválení (stav **Pending Developer Release**): **Release This Version**.
5. [ ] Po vydání: Claude **mergne `v1.2` do `main`** (napiš "1.2 je venku").
6. [ ] Kdyby Apple verzi vrátil (Rejected), pošli Claudovi text z **Resolution Center**.

### Texty 1.2 v App Store Connect
Nastavené přes API 2026-12-17 a přečtené zpátky. What's New má anglicky 767 a česky 681 znaků. Poznámky pro Apple mají 3974 ze 4000 znaků: z 1.1 zmizelo "(new in 1.1)", odstavec o sdílení je kratší, přibyl řádek Filter override (new in 1.2) v části o obsahu od jezdců a řádek New in 1.2 (vycentrování a swipe) v Other notes.

What's New 1.2 (EN, en-GB i en-US):

> NEW
> - Swipe between spots: swipe the spot card left and the next spot nearby slides in, swipe right to go back. The map follows every spot.
> - On a spot with more photos, a swipe over the photo still flips through the photos. Anywhere else on the card it switches the spot.
> - Photo filter got it wrong? When Spotr says a photo doesn't look like a spot and you know it is (an indoor spot, for example), tap "It's a spot, send for review". The photo stays with the spot and a moderator checks it before anyone else sees it.
>
> IMPROVED
> - Tap a spot and the map moves it to the middle of the free map above the card, without zooming in or out.
>
> FIXED
> - Deleting photos in Edit: a deleted photo no longer comes back from iCloud. The delete cross is bigger and easier to tap.

Co je nového 1.2 (cs):

> NOVĚ
> - Swipe mezi spoty: posuň kartu spotu doleva a přijede další spot z okolí, doprava se vrátíš. Mapa jde s tebou na každý spot.
> - U spotu s víc fotkami swipe po fotce dál listuje fotkami. Jinde na kartě přepne spot.
> - Filtr fotek se spletl? Když Spotr řekne, že fotka nevypadá jako spot, a ty víš, že je (třeba spot uvnitř), ťukni na Je to spot, poslat ke schválení. Fotka zůstane u spotu a než ji uvidí ostatní, zkontroluje ji moderátor.
>
> LÉPE
> - Po ťuknutí na spot se mapa posune, aby byl spot uprostřed volné mapy nad kartou, bez přiblížení a oddálení.
>
> OPRAVENO
> - Mazání fotek v Upravit: smazaná fotka se už nevrací z iCloudu. Křížek na smazání je větší a líp se na něj ťuká.

### Připravené texty pro build 46 (uložit až po Developer Reject)
Připravené 2026-12-20, v App Store Connect zatím **nejsou** (schválená verze je nepustí). What's New: anglicky 1103, česky 969 znaků. Poznámky pro Apple 3977 ze 4000 znaků: nový řádek Suggest an edit v části o obsahu od jezdců, New in 1.2 a poloha v Other notes přepsané (Moje poloha se směrem, poloha se jen ukáže), zkrácené: popis karty v How to test, "(videos: a few frames)" a dvě věty v odstavci o sdílení. Celý text poznámek je v ASC po uložení, tady jen změněné řádky.

What's New 1.2 (EN, en-GB i en-US):

> NEW
> - Spotted a mistake on a spot? Suggest an edit: the author accepts it with one tap, and if they don't answer in 7 days, the moderators decide. Accepted edits earn you points.
> - The My Location button shows where you are and which way you're facing.
> - Swipe between spots: swipe the spot card left and the next spot nearby slides in, swipe right to go back. The map follows every spot.
> - On a spot with more photos, a swipe over the photo still flips through the photos. Anywhere else on the card it switches the spot.
> - Photo filter got it wrong? When Spotr says a photo doesn't look like a spot and you know it is (an indoor spot, for example), tap "It's a spot, send for review". The photo stays with the spot and a moderator checks it before anyone else sees it.
>
> IMPROVED
> - Faster, smoother map, a smaller community cache and a button to clear it in Account.
> - Tap a spot and the map moves it to the middle of the free map above the card, without zooming in or out.
>
> FIXED
> - Deleting photos in Edit: a deleted photo no longer comes back from iCloud. The delete cross is bigger and easier to tap.

Co je nového 1.2 (cs):

> NOVĚ
> - Vidíš u spotu chybu? Navrhni úpravu: autor ji jedním ťuknutím přijme, a když 7 dní nereaguje, rozhodne moderace. Přijatý návrh ti dá body.
> - Tlačítko Moje poloha ukáže, kde jsi a kam se díváš.
> - Swipe mezi spoty: posuň kartu spotu doleva a přijede další spot z okolí, doprava se vrátíš. Mapa jde s tebou na každý spot.
> - U spotu s víc fotkami swipe po fotce dál listuje fotkami. Jinde na kartě přepne spot.
> - Filtr fotek se spletl? Když Spotr řekne, že fotka nevypadá jako spot, a ty víš, že je (třeba spot uvnitř), ťukni na Je to spot, poslat ke schválení. Fotka zůstane u spotu a než ji uvidí ostatní, zkontroluje ji moderátor.
>
> LÉPE
> - Rychlejší a plynulejší mapa, menší mezipaměť komunity a tlačítko na její vyčištění v Účtu.
> - Po ťuknutí na spot se mapa posune, aby byl spot uprostřed volné mapy nad kartou, bez přiblížení a oddálení.
>
> OPRAVENO
> - Mazání fotek v Upravit: smazaná fotka se už nevrací z iCloudu. Křížek na smazání je větší a líp se na něj ťuká.

Změněné řádky v poznámkách pro Apple:

> - Suggest an edit (new in 1.2): riders can propose changes to someone else's public spot (text fields, pin within 150 m). Only the author applies it; after 7 days moderators or level 21+ votes decide.
> - New in 1.2: pin centering, swiping between spots, Suggest an edit and a My Location button with heading. No new permissions.
> - Location permission is asked only when the user taps My Location. Location and heading are only shown on the map, never stored or sent.

## Vydání 1.1 v App Storu (připraveno 2026-12-13, build 43, vydáno 2026-12-13)
Stav 2026-12-13: verze **1.1** v App Store Connect má připojený **build 43** (Spotr 1.1 z větve `v1.1`, zpracovaný, VALID, beta review schválená) místo buildu 42. Je to stejná rozpracovaná verze, která byla nejdřív 1.0.1 (samostatně nevychází, všechny její opravy jsou v 1.1). Vydání **ručně** (Manually release this version). What's New je pro en-GB, en-US (stejný anglický text) a cs: videa, místo z Google a Apple Map, sdílení spotu odkazem, pozvánka do crew rovnou v appce, kontrola nových spotů fotku po fotce, Skate/bikepark, moderace a opravy z 1.0.1. Poznámky pro Apple jsou doplněné o sdílení spotu (Universal Links, co pošle veřejný a co soukromý spot) a o moderaci (napřed každá fotka, pak spot, i hlasy od LVL 21 po 48 h), mají 3997 ze 4000 znaků. Popis, promo text, klíčová slova, URL, 10 screenshotů a Header a Search Results zůstávají z 1.0, se sdílením ani se Skate/bikeparkem v rozporu nejsou. Schéma s polem `video` je v Production. **Nic není odeslané ke kontrole pro App Store.**

### Vydání 1.1: Krystof klikne
Na [appstoreconnect.apple.com](https://appstoreconnect.apple.com) > Aplikace > **Spotr: Where to Ride** > vlevo **iOS App 1.1**.

1. [ ] **Vyzkoušej build 43 (Spotr 1.1) na telefonu z TestFlightu** (u sdílení na obou telefonech). Bez toho Add for Review nedělej. Podrobně [Co testovat (build 43)](#co-testovat-build-43-verze-11) a [build 42](#co-testovat-build-42-verze-11). Projdi hlavně:
   - **Sdílení spotu:** pošli veřejný a soukromý spot kamarádovi přes Messenger, Instagram a Zprávy. Veřejný mu otevře kartu ve Spotru, soukromý přidání spotu s názvem, typem a místem. Bez Spotru se otevře stránka s App Storem. Odkaz na veřejný spot je krátký. V Messengeru ťukni na samotný odkaz i na náhled pod ním: u veřejného spotu má obojí otevřít kartu spotu. Posílej nové odkazy, náhled starých si Messenger pamatuje.
   - **Pozvánka do crew** otevře rovnou Spotr.
   - **Videa:** přidání, zkrácení na 8 s, přehrávání na kartě, spot z videa s polohou a **rozmazání obličejů ve videu** u zveřejněného spotu (podívej se na video, jak ho uvidí ostatní).
   - **Místo z Map:** Sdílet > Spotr z **Google Map** i **Apple Map** a vložený odkaz v Import mapy.
   - **Moderace po fotkách:** swipe jen listuje fotkami a videi, nic nerozhodne, rozhodují tlačítka dole. U nového spotu s víc fotkami jde napřed každá fotka zvlášť, pak celý spot. Jednu fotku zamítni a spot schval: z druhého telefonu je spot vidět bez té fotky a autorovi přijde Fotka neprošla. Zpět vrací i rozhodnutí o fotce.
   - **Moderace, když není co schvalovat:** dole není křížek ani fajfka.
   - **Skate/bikepark:** ve filtru i ve výběru typu je jedna kategorie, v Pumptracích jen Asfalt a Hlína. Dřív uložený bikepark je pod Skate/bikeparky.
   - **Opravy z 1.0.1:** úprava ABD, galerie Pokračovat, kde jsi skončil.
   - Co nesedí, do inboxu, opravím, nahraju další build a připojím ho místo 43.
2. [ ] **App Privacy** (vlevo App Privacy): zkontroluj, že je zaškrtnuté **User Content > Photos or Videos** (vyplněné u 1.0, videa spadají pod stejnou položku). Kdyby chybělo, doplň se stejnými odpověďmi jako u 1.0 (App Functionality, Linked Yes, Tracking No) a **Publish**. Kvůli sdílení se nic nemění: odkaz vzniká v telefonu a posílá ho jezdec sám. U veřejného spotu je v něm jen id veřejného záznamu, údaje soukromého spotu jsou za # a na server nejdou.
3. [ ] **Zkontroluj na stránce verze 1.1:** What's New u English (UK), English (U.S.) a češtiny, Build **43**, Version Release **Manually release this version**, App Review Information > Notes (doplněné o videa, odkazy z Map, sdílení spotu a moderaci po fotkách).
4. [ ] **Add for Review** (vpravo nahoře) > zkontrolovat souhrn > **Submit to App Review**.
5. [ ] Po schválení (stav **Pending Developer Release**): **Release This Version**.
6. [ ] Po vydání: Claude **mergne `v1.1` do `main`** (napiš "1.1 je venku").
7. [ ] Kdyby Apple verzi vrátil (Rejected), pošli Claudovi text z **Resolution Center**.

### Texty 1.1 v App Store Connect
Nastavené přes API 2026-12-13 spolu s buildem 43 a přečtené zpátky. What's New má anglicky 1489 a česky 1376 znaků. Poznámky pro Apple mají 3997 ze 4000 znaků, při dalším doplnění se musí něco zkrátit. U sdílení je v nich, že odkaz na veřejný spot nese jen id spotu, údaje soukromého spotu jsou za # a stránka bez Spotru ukáže u veřejného spotu jen App Store.

What's New 1.1 (EN, en-GB i en-US):

> NEW
> - Spot videos: add up to 2 short videos to a spot, 8 seconds each, 720p, no sound. They play silently on the spot card, tap for full screen.
> - Pick videos in the same gallery as photos, also in Edit, and trim longer ones to 8 seconds. You can start a new spot from a video with location too.
> - Videos go to your crew and the community, with faces blurred.
> - Share a single place from Google Maps or Apple Maps to Spotr, or paste the link in Import map, and a new spot opens right there.
> - Share a spot and your friends open it right in Spotr, not in a maps app. Friends without Spotr see a simple page with a link to the App Store.
> - Private and crew spots share only the name, type and place. Your friend can save the spot to their own map, even without a photo.
>
> IMPROVED
> - Adding spots from photos picks up where you left off in your gallery.
> - Add photos on a spot shows photos and videos taken right there first.
> - Crew invites open right in Spotr.
> - The spot you opened is bigger on the map, so you always know which one it is.
> - Map import: each layer gets a type from its name (Rails = rail), or "By name" for every spot.
> - Skateparks and bikeparks are now one category: Skate/bikepark.
> - New spots are checked photo by photo. One bad photo no longer holds back the whole spot.
> - Moderation: when there is nothing left to review, you only see a message and a small Undo.
>
> FIXED
> - Editing street knowledge. Tap an ABD or video part to edit or delete it, also at community spots.

Co je nového 1.1 (cs):

> NOVĚ
> - Videa ze spotu: ke spotu přidáš až 2 krátká videa, každé 8 sekund, 720p, bez zvuku. Na kartě spotu hrají samy potichu, ťuknutím je zvětšíš.
> - Videa vybereš ve stejné galerii jako fotky, i v Upravit, a delší zkrátíš na 8 sekund. Spot založíš i z videa s polohou.
> - Videa jdou i do crew a do komunity, s rozmazanými obličeji.
> - Místo z Google Map nebo Apple Map pošli přes Sdílet > Spotr, nebo vlož odkaz v Import mapy, a otevře se nový spot přímo na něm.
> - Nasdílej spot a kamarádům se otevře rovnou ve Spotru, ne v mapách. Kdo Spotr nemá, uvidí jednoduchou stránku s odkazem do App Storu.
> - Soukromý spot a spot z crew pošle jen název, typ a místo. Kamarád si ho uloží na svoji mapu, i bez fotky.
>
> LÉPE
> - Přidání spotů z fotek pokračuje v galerii tam, kde jsi skončil.
> - Přidat fotky u spotu ukáže napřed fotky a videa natočená přímo tam.
> - Pozvánka do crew se otevře rovnou ve Spotru.
> - Otevřený spot je na mapě větší, ať víš, který to je.
> - Import mapy: každá vrstva dostane typ podle jména (Raily = rail), nebo "Podle jména" pro každý spot.
> - Skateparky a bikeparky jsou jedna kategorie: Skate/bikepark.
> - Nové spoty se kontrolují fotku po fotce. Jedna špatná fotka už nezdrží celý spot.
> - Moderace: když není co schvalovat, uvidíš jen zprávu a malé Zpět.
>
> OPRAVENO
> - Úprava street knowledge. Ťukni na ABD nebo video part a uprav ho nebo smaž, i u komunitních spotů.

## Vydání 1.0 v App Storu (vydáno 2026-12-08)
Spotr 1.0 (build 37) Apple schválil a od 2026-12-08 je v App Storu. Níž původní příprava a checklist.

Stav 2026-12-08: verze **1.0** v App Store Connect je vyplněná přes API (texty, screenshoty, kategorie, věk, cena, země, poznámky pro Apple) a má připojený **build 37** (Spotr 1.0, z `main`, zpracovaný, VALID). Build 37 je zároveň ve skupině Spotr Beta a čeká na beta review. **Nic není odeslané ke kontrole pro App Store.** Odeslání (Submit for Review) a vydání kliká Krystof, checklist hned níž.

### Vydání 1.0: Krystof klikne
Všechno v prohlížeči na [appstoreconnect.apple.com](https://appstoreconnect.apple.com) > Aplikace > **Spotr: Where to Ride**.

1. [ ] **Vyzkoušej build 37 (Spotr 1.0) na telefonu z TestFlightu. Podmínka před odesláním, bez toho Submit for Review nedělej** (Krystof 2026-12-08 vybral do App Storu build 37, ne 36): buildy 33 až 36 zatím nikdo na telefonu nezkoušel a 1.0 je obsahuje všechny. Projdi aspoň: přidání spotu z fotky a uložení (zveřejní se?), mapa s komunitou (spoty se po startu ukážou samy), karta cizího spotu, Nahlásit se zapnutým Zároveň zablokovat jezdce, Menu > Moderace, Menu > Účet. Co nesedí, do inboxu, opravím a nahraju další build. Do App Storu jde jen build, který jsi vyzkoušel.
2. [ ] **Dej si roli Moderator** (postup níž v [Role moderátora](#role-moderátora)). V poznámkách pro Apple stojí, že nahlášení řeší vývojář do 24 hodin. Ověř v appce z TestFlightu, že v menu vidíš **Moderace**. Upozornění na nahlášení ti přijdou jen s povolenými upozorněními pro Spotr.
3. [ ] **App Privacy** (vlevo **App Privacy**, přes API to nejde): **Get Started** > Do you or your third-party partners collect data from this app? **Yes**. Zaškrtni jen tyhle tři a u každé odpověz stejně (účel **App Functionality**, Linked to the user **Yes**, Used for tracking **No**):
   - **Identifiers > User ID** (anonymní iCloud id v rámci Spotru a přezdívka u veřejných příspěvků)
   - **User Content > Photos or Videos** (fotky zveřejněných spotů)
   - **User Content > Other User Content** (název, popis, hodnocení, stav, street knowledge, nahlášení)
   - Nic dalšího: poloha jezdce se nikam neposílá (poloha spotu je obsah, ne tvoje poloha), žádné kontakty, analytika, diagnostika ani reklama. Odpovídá privacy manifestu `Spotr/PrivacyInfo.xcprivacy`. Nakonec vpravo nahoře **Publish**.
4. [ ] **Verze 1.0 > App Review Information** (dole na stránce verze): **Contact Information** vyplň sám (jméno, příjmení, telefon, e-mail, do gitu nepatří). **Sign-in required** nech vypnuté. **Notes** už jsou vyplněné (text níž), přečti si je.
5. [ ] **Verze 1.0 > Build:** má být **37** (připojený přes API 2026-12-08). Kdyby po testu přišel opravený build, Claude ho připojí místo 37.
6. [ ] **Zkontroluj** (vyplnil Claude, změnit jde kdykoli před odesláním):
   - **App Information:** kategorie **Sports**, druhá **Navigation**. Content Rights: appka ukazuje obsah třetích stran (obsah od jezdců, data OpenStreetMap) a práva k němu máme. Věk: dotazník vyplněný (všechno Ne / None, jen **User-Generated Content: Yes**), výsledné hodnocení ukáže App Store Connect.
   - **Pricing and Availability:** **Free**, **175 zemí, všechny kromě pevninské Číny** (Čína chce pro appky zvláštní licenci ICP, bez ní by Apple appku vrátil). Nové země automaticky ano.
   - **Verze 1.0:** screenshoty 6,9" ve stylu v3 (schválil Krystof 2026-12-08: lomená bílá, velký černý nadpis s červeným koncem, telefon s modrým obrysem, bez podtržení), 10 kusů pro en-GB, en-US (anglické) a cs (české): 1 mapa (FIND WHERE TO RIDE.), 2 karta (EVERY SPOT. EVERY DETAIL.), 3 víc spotů z fotek (IMPORT ALL YOUR SPOTS WITH ONE CLICK.), 4 oslava moderátora (COMMUNITY MODERATED.), 5 filtr, 6 menu s levelem, 7 import mapy, 8 street knowledge, 9 3D, 10 Je to skatepark?. Hotové obrázky v `assets/store/2026-12-08-v3/en` a `/cs`, zdrojové screenshoty v `assets/store/2026-12-08/`, hlavička 1200 × 630 pro web a sociální sítě `assets/store/hlavicka-1200x630.png`. Popis, promo text, klíčová slova, Support URL, Marketing URL, Copyright **2026 Kryštof Krechler**. Jazyky: English (UK) hlavní, English (U.S.) a čeština.
   - **Header a Search Results** (Product Page Information > záložka Header and Search Results, novinka App Storu pro iOS 27 od 5. 10. 2026): obrázek nahoře na stránce appky a obrázek ve výsledcích hledání. Nahrané přes API (Asset Library, `appAssetLibraryImages` s kategorií `CREATIVE_ASSETS` a `appAssetLibraryPlacements` s typem `PRODUCT_PAGE_HEADER_ASSET` a `APP_STORE_SEARCH_RESULTS_ASSET`) pro en-GB, en-US a cs, 2026-12-08. Header 3840 × 1646 PNG (důležité jen uprostřed v bezpečné zóně 1646 × 661, telefony po stranách se na menším displeji oříznou), Search Results 3840 × 2560 (3:2, bezpečná zóna 2168 × 1030), bez průhlednosti, styl v3, nadpis FIND WHERE TO RIDE. / NAJDI, KDE SE JEZDÍ. Soubory v `assets/store/2026-12-08-v3/en` a `/cs` (`header-3840x1646.png`, `search-results-3840x2560.png`). Apple je zkontroluje spolu s verzí 1.0, ukážou se až na iOS 27 a novějším. Zkontroluj tlačítkem Preview na té záložce.
   - **Version Release:** nastavené **Manually release this version** (po schválení nic nevyjde samo, vydáš tlačítkem). Kdo chce hned po schválení, přepne na **Automatically release this version**.
7. [ ] **Add for Review** (vpravo nahoře na stránce verze) > zkontrolovat souhrn > **Submit to App Review**. Apple obvykle odpoví do 1 až 2 dnů (mail a stav v App Store Connect).
8. [ ] Po schválení (stav **Pending Developer Release**): **Release This Version**. Do pár hodin je Spotr v App Storu. Napiš Claudovi, doplní odkaz do App Storu na stránku Spotru.
9. [ ] Kdyby Apple appku vrátil (Rejected), pošli Claudovi text z **Resolution Center** (nebo napiš "do inboxu"), připraví opravu nebo odpověď.

Přes API nejde, proto je to v checklistu: App Privacy, kontakt pro App Review (osobní údaje), odeslání a vydání (dělá jen Krystof). What's New se u první verze nevyplňuje (App Store Connect ho u 1.0 nepovolí), text je níž pro 1.0.1.

### Co je v App Store Connect (2026-12-08, přes API)
- Jméno **Spotr: Where to Ride** / **Spotr: Kde se jezdí**, podtitul beze změny (od 2026-12-05).
- Popis, promo text, klíčová slova, Support URL `https://krechkry.github.io/spotr/` (stránka Spotru s kontaktem, `web/index.html`), Marketing URL `https://github.com/krechkry/spotr`, Privacy Policy URL `https://github.com/krechkry/spotr/blob/main/docs/privacy.md`, en-GB i cs.
- Screenshoty iPhone 6,9" (1320 × 2868, simulátor iPhone 17 Pro Max, ukázková data `-sampleSpots -demoCommunity -demoParks`, žádná skutečná data): `SPOTR/assets/store/2026-12-08/en` a `/cs` (mimo git). Menší iPhony si App Store zmenší sám. Fotky spotů jsou kreslené ukázky; až budou skutečné fotky od jezdců se svolením, jde screenshoty vyměnit bez nové verze.
- Kategorie Sports + Navigation, Content Rights, věkový dotazník, cena Free, dostupnost 175 zemí bez Číny, Copyright, ruční vydání, poznámky pro App Review bez přihlášení (demo účet není potřeba), build 37 připojený.
- Verze appky v kódu je od 2026-12-08 **1.0** (`MARKETING_VERSION` v `Config/Base.xcconfig`), build 37.
- CloudKit: schéma v Production je stejné jako v Development a obsahuje všechno z `Config/CloudKitSchema.ckdb` (ověřeno `cktool export-schema` 2026-12-08). Build z TestFlightu a App Storu mluví s produkčním prostředím (`iCloudContainerEnvironment = Production` v `Config/ExportOptions.plist`).
- Audit (2026-12-08): v Release buildu nejsou Debug argumenty ani ukázková data (ověřeno v binárce), privacy manifest doplněný o datum souboru (C617.1, mezipaměť výškových dlaždic), zásady soukromí v angličtině opravené (veřejné spoty jako výchozí, import, kontrola fotek, rozmazání obličejů, smazání dat), licence dat výšek a OpenStreetMap v `THIRD_PARTY_NOTICES.md`, stránka podpory bez "v betě".

What to Test (build 43, verze 1.1, nastavené u buildu 43 přes API 2026-12-13, en-GB):

> Spotr 1.1, new in this build: the link to a public spot is short now. Share a public spot via Messenger, Instagram, WhatsApp and Messages, then on another phone tap the link itself and also the preview below it. Both should open the spot in Spotr. Do the same with a private spot and a crew invite: the link has to work, the preview may tell you to tap the link instead. Both phones need this build, and please send a new link, older builds don't know the short one. Longer links you sent before should still open. Also in 1.1, please keep testing: photo by photo Moderation, where swiping only flips through photos and the buttons decide, the Skate/bikepark category and short spot videos. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 43, cs):

> Spotr 1.1, novinka v tomhle buildu: odkaz na veřejný spot je krátký. Pošli veřejný spot přes Messenger, Instagram, WhatsApp a Zprávy a na druhém telefonu ťukni na samotný odkaz i na náhled pod ním. Obojí má otevřít spot ve Spotru. To samé zkus se soukromým spotem a pozvánkou do crew: odkaz fungovat musí, náhled může poradit, ať ťukneš na odkaz. Tenhle build musí být na obou telefonech a pošli vždy nový odkaz, starší buildy krátký odkaz neumí. Dřív poslané dlouhé odkazy mají fungovat dál. Ve verzi 1.1 dál zkoušej: moderaci po fotkách, kde swipe jen listuje a rozhodují tlačítka, kategorii Skate/bikepark a krátká videa ze spotu. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

What to Test (build 42, verze 1.1, nastavené u buildu 42 přes API 2026-12-12, en-GB):

> Spotr 1.1, new in this build: in Moderation, swiping left and right only flips through photos and videos. You decide with the buttons at the bottom. A new spot now goes photo by photo: first every photo and video, then the whole spot. A rejected photo stays hidden from everyone else and the author gets a notification. Skateparks and bike parks are now one category, Skate/bikepark. Please also keep testing from build 41: send a spot link and a crew invite via Messenger, Instagram and Messages and tap them on another phone. Does Spotr open? If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 42, cs):

> Spotr 1.1, novinky v tomhle buildu: v moderaci swipe doleva a doprava jen listuje fotkami a videi. Rozhodují tlačítka dole. U nového spotu se napřed rozhodne o každé fotce a videu, pak o celém spotu. Zamítnutá fotka se ostatním neukáže a autor dostane upozornění. Skatepark a bikepark jsou jedna kategorie, Skate/bikepark. Dál prosím zkoušej z buildu 41: pošli odkaz na spot a pozvánku do crew přes Messenger, Instagram a Zprávy a ťukni na ně na jiném telefonu. Otevře se Spotr? Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

What to Test (build 41, verze 1.1, nastavené u buildu 41 přes API 2026-12-12, en-GB):

> Spotr 1.1, new in this build: Share on a spot now sends a link that opens Spotr, not a maps app. A public spot opens right on its card, a private one can be saved to your own map. Crew invites open right in the app too. Please send a spot link and a crew invite via Messenger, Instagram and Messages and tap them on another phone: does Spotr open? Moderation no longer shows the cross and tick when there is nothing to review or you are done. Also in 1.1, please keep testing: short videos (max 2 per spot, 8 s each, faces blurred once the spot is public) and sharing a single place from Google Maps or Apple Maps to Spotr. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 41, cs):

> Spotr 1.1, novinka v tomhle buildu: Sdílet u spotu teď posílá odkaz, který otevře Spotr, ne mapy. Veřejný spot se otevře rovnou na své kartě, soukromý si jde uložit k sobě na mapu. Pozvánka do crew se taky otevře přímo v appce. Pošli prosím odkaz na spot a pozvánku do crew přes Messenger, Instagram a Zprávy a ťukni na ně na jiném telefonu: otevře se Spotr? Moderace už neukazuje křížek a fajfku, když není co schvalovat nebo je hotovo. Dál ve verzi 1.1 zkoušej: krátká videa (nejvýš 2 na spot po 8 s, u veřejného spotu s rozmazanými obličeji) a sdílení jednoho místa z Google Map nebo Apple Map do Spotru. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

What to Test (build 40, verze 1.1, nastavené u buildu 40 přes API 2026-12-12, en-GB):

> Spotr 1.1, new in this build: share a single place to Spotr. Please try: in Google Maps or Apple Maps open a place or drop a pin, tap Share > Spotr. Or copy the link and paste it in + > Import map. Add spot should open with the pin right there and the name filled in. Short links work too. Also keep testing videos: max 2 per spot, 8 s each, trimming, playing on the card, and blurred faces once the spot is public. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 40, cs):

> Spotr 1.1, novinka v tomhle buildu: sdílení jednoho místa do Spotru. Vyzkoušej: v Google Mapách nebo Apple Mapách otevři místo nebo polož špendlík a dej Sdílet > Spotr. Nebo zkopíruj odkaz a vlož ho v + > Import mapy. Má se otevřít přidání spotu s pinem přímo tam a s vyplněným názvem. Fungují i zkrácené odkazy. Dál zkoušej videa: nejvýš 2 na spot po 8 s, oříznutí, přehrávání na kartě a rozmazané obličeje, když je spot veřejný. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.


Build 40 je od 2026-12-12 ve skupině Spotr Beta a čeká na beta review.

What to Test (build 39, verze 1.1, nastavené u buildu 39 přes API 2026-12-08, en-GB):

> Spotr 1.1: short videos from spots. Please try: pick a video in the gallery (+ > From photos, Edit > Add, Add photos on a spot). Longer than 8 s: move the yellow frame to trim. A video with location places the pin there. On the card it plays silently on a loop and doesn't stop your music, tap for full screen. Max 2 videos per spot. Try it in a crew on a second phone, publish a spot with a video (faces get blurred), and report a video. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 39, cs):

> Spotr 1.1: krátká videa ze spotu. Vyzkoušej: vyber video v galerii (+ > Z fotky, Upravit > Přidat, Přidat fotky u spotu). Delší než 8 s: posuň žlutý rámeček a ořízni. Video s polohou dá pin na místo videa. Na kartě hraje potichu dokola a nezastaví hudbu, ťuknutí přes celou obrazovku. Nejvýš 2 videa na spot. Zkus i crew na druhém telefonu, zveřejnění spotu s videem (obličeje se rozmažou) a nahlášení videa. Když se něco rozbije, pošli screenshot a pár slov přes TestFlight.

What to Test (build 38, verze 1.0.1, nastavené u buildu 38 přes API 2026-12-08):

> Spotr 1.0.1. Please try: edit and delete an ABD or video part in Edit (also at a community spot). Tap a spot: its pin gets bigger while the card is open. Import a map: each layer gets a type from its name (Rails = rail), or "By name". Add spots from photos: Spotr's own gallery asks "Continue where you left off?". Add photos on a spot shows photos taken right there first. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 37, nastavené u buildu 37 přes API 2026-12-08):

> Spotr 1.0, the version that goes to the App Store. Same as build 36 (faster map, cluster bubbles right after launch), now numbered 1.0. Please give it one last full run: add a spot from a photo, browse and rate community spots, report a spot with Also block this rider, lists and crews. If something breaks or feels off, send a screenshot and a few words through TestFlight.

### Texty pro verzi 1.0
Description (en-GB, upravil Krystof v App Store Connect 2026-12-08, en-US stejně, jen color místo colour):

> Spotr is a free community map of street spots for BMX, skate, scoot and inline riders. Find where to ride, save your own spots and share them with your crew or with everyone.
>
> FIND SPOTS
> • Rails, ledges, stairs, gaps, banks, wallrides and more, each with its own icon and colour
> • Skateparks and pumptracks next to street spots
> • Filter by type of spot, public or only yours
> • Satellite, 3D and an elevation map that shows hills
> • Look Around and Street View to check a spot before you go
> • Directions in Apple Maps or Google Maps
>
> ADD A SPOT IN SECONDS
> • Pick a photo in gallery: Spotr reads the location from it, you just fine-tune the pin
> • Share > Spotr straight from Photos, even a whole album at once
> • Import your Google My Maps map or KML, KMZ, GPX, GeoJSON and CSV files
> • When the app recognizes a skatepark it asks "Is it a skatepark?" and fills in the name, surface and opening hours
>
> RIDE WITH YOUR CREW
> • Lists and crews synced through iCloud, one invite for the whole crew
> • Rate spots and add street knowledge: ABDs and video parts with YouTube or Vimeo links
>
> A COMMUNITY THAT LOOKS AFTER ITSELF
> • Add photos to any spot, update its status (still there, skatestopped, demolished) and rate it
> • Points, levels and achievements for what you share.
> • Faces are blurred in public photos and a photo check keeps out what isn't a spot
>
> PRIVATE BY DESIGN
> • No account to create: Spotr uses your iCloud
> • Your location is never saved or shared. Public spots show the spot, never the rider
> • No ads, no tracking, no subscription, no locked features. Spot data belongs to the community.
>
> Spotr is made by a rider and filmmaker from Prague. Non-commercial and open source (GPLv3).

Popis (cs, překlad Krystofovy en-GB verze, 2026-12-08):

> Spotr je komunitní mapa street spotů pro BMX, skate, scoot a inline, zdarma. Najdi, kde se jezdí, ulož si svoje spoty a sdílej je s crew nebo se všemi.
>
> NAJDI SPOTY
> • Raily, bedny, schody, gapy, banky, wallridy a další, každý typ s vlastní ikonkou a barvou
> • Skateparky a pumptracky vedle street spotů
> • Filtr podle typu spotu, veřejné nebo jen tvoje
> • Satelit, 3D a výšková mapa, která ukáže kopce
> • Look Around a Street View, ať víš, jak spot vypadá, než vyrazíš
> • Navigace v Apple Mapách nebo Google Mapách
>
> PŘIDEJ SPOT ZA PÁR VTEŘIN
> • Vyber fotku z galerie: Spotr z ní vezme polohu, ty jen doladíš pin
> • Sdílet > Spotr přímo z Fotek, klidně i celé album najednou
> • Import tvojí mapy z Google My Maps nebo souborů KML, KMZ, GPX, GeoJSON a CSV
> • Když appka pozná skatepark, zeptá se "Je to skatepark?" a doplní název, povrch a otevírací dobu
>
> JEZDI S CREW
> • Seznamy a crew přes iCloud, jedna pozvánka pro celou crew
> • Hodnocení spotů a street knowledge: ABD a video party s odkazem na YouTube nebo Vimeo
>
> KOMUNITA, KTERÁ SI SAMA HLÍDÁ POŘÁDEK
> • Přidej fotky k jakémukoli spotu, změň jeho stav (stojí, zmetalovaný, zbouraný) a ohodnoť ho
> • Body, levely a úspěchy za to, co sdílíš.
> • Obličeje ve veřejných fotkách se rozmažou a kontrola fotek pustí jen to, co je spot
>
> SOUKROMÍ NA PRVNÍM MÍSTĚ
> • Žádný účet navíc: Spotr používá tvůj iCloud
> • Tvoje poloha se nikdy neukládá ani nesdílí. Veřejný je spot, nikdy jezdec
> • Žádné reklamy, sledování, předplatné ani zamčené funkce. Data o spotech patří komunitě.
>
> Spotr dělá jezdec a filmař z Prahy. Nekomerčně a s otevřeným kódem (GPLv3).

Promotional Text (en-GB a en-US, nejvíc 170 znaků, jde měnit kdykoli bez nové verze):

> Find where to ride. Street spots, skateparks and pumptracks on one map, shared by riders like you. Free, no ads, non-commercial. By riders for riders.

Promo text (cs):

> Najdi, kde se jezdí. Street spoty, skateparky a pumptracky na jedné mapě, sdílené jezdci jako ty. Zdarma, bez reklam, nekomerčně. Od jezdců pro jezdce.

Keywords (en-GB a en-US, nejvíc 100 znaků, slova z jména a podtitulu se neopakují):

> skatepark,skateboard,scooter,inline,street,map,pumptrack,rail,ledge,stairs,gap,diy,crew,freestyle

Klíčová slova (cs):

> skatepark,skateboard,koloběžka,inline,street,mapa,pumptrack,rail,zábradlí,schody,gap,crew

What's New (až od verze 1.0.1, u 1.0 ho App Store Connect nepovolí):

> First release of Spotr. Thanks to every rider who tested the beta and shared spots.

> První vydání Spotru. Díky všem jezdcům, kteří testovali betu a sdíleli spoty.

App Review Information > Notes (en-GB, vyplněné přes API):

> Spotr is a free, non-commercial community map of street spots for BMX, skate, scoot and inline riders. There is no own account or sign-in: the app uses the device's iCloud account (CloudKit) to sync and to contribute to the public database. Browsing public spots works without iCloud.
>
> HOW TO TEST
> 1. Open the app, pick a nickname and your sports (first launch).
> 2. Move the map to Prague, Czech Republic, to see public spots shared by riders. Tap a pin to open the spot card (photos, rating, status, street knowledge, Look Around).
> 3. Add a spot: + > From photos (the location is read from the photo) or + > Pin on the map. Add a photo, name and type and save. Complete spots are shared with the community by default, the switch "Don't share publicly" keeps a spot private.
> 4. Contributing to the community needs the device to be signed in to iCloud.
>
> USER-GENERATED CONTENT (Guideline 1.2)
> - Community rules with zero tolerance for objectionable content and abusive users must be accepted before the first public post. They can be read any time in Menu > Community rules.
> - Filter: before a photo goes public, an on-device check (Apple Vision) stops screenshots and photos that are clearly not a spot. Faces are blurred in all public photos.
> - Report: on a public spot card tap Report (spot or photo). Street knowledge notes are reported by holding a note.
> - Block: the "Also block this rider" switch in the report sheet hides everything from that rider at once. Unblock in Menu > Blocked riders.
> - Reported content is hidden for the reporter immediately and for everyone after 3 reports. Moderators (the developer has the CloudKit role Moderator) get a push notification and act within 24 hours in Menu > Moderation (keep or remove). New spots with a doubtful photo wait for moderator approval.
> - Contact: GitHub Issues, linked in Menu > About Spotr and on the support page.
>
> OTHER NOTES
> - Location permission is requested only when the user taps the location button. The location is never stored or sent.
> - Photo library access is requested only for the optional "Pair" step after importing a map. Otherwise photos come from the system photo picker.
> - The share extension "Spotr" accepts photos from the share sheet in Photos.
> - Elevation tiles come from AWS Open Data (Terrain Tiles), skatepark details from OpenStreetMap (ODbL), both credited in the app.
> - Menu > About Spotr: tapping the version 7 times rechecks the CloudKit Moderator role. It only matters for moderators and does nothing for other users.

## Verze 1.2: schéma (Navrhnout úpravu)
Funkce Navrhnout úpravu cizího spotu (staví se v krocích 1 až 4, viz [roadmap](roadmap.md)) potřebuje ve veřejné databázi nový typ záznamu **EditSuggestion**. Ve vývojovém prostředí už je (Claude, `cktool import-schema`, 2026-12-18). **Před prvním buildem s touhle funkcí do TestFlightu** ho nasaď do produkce (TestFlight a App Store mluví s produkcí). Nasadit jde kdykoli dřív, je to jen přidání: build 45 ani starší verze ho nepoužívají a nic se jim nerozbije.

1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr**, prostředí **Development**.
4. Vlevo dole **Deploy Schema Changes...**
5. V okně má být jen jedna změna: nový typ **EditSuggestion** (pole authorID, authorName, changes, comment, createdAt, geohash, spotID, spotOwnerID). Kdyby tam bylo něco dalšího, nedeployuj a napiš Claudovi.
6. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: v Development i v Production (Krystof nasadil, ověřeno `cktool export-schema` 2026-12-20: Production je shodná s Development, `EditSuggestion` se všemi poli). Build 46 je první build s touhle funkcí.

## Verze 1.1: schéma (videa)
Verze 1.1 (větev `v1.1`) posílá u typů **Photo** (můj iCloud a crew) a **PublicPhoto** (komunita) nové pole **video** (typ Asset). Ve vývojovém prostředí už je (Claude, `cktool import-schema`, 2026-12-08). **Před prvním buildem 1.1 do TestFlightu** ho nasaď do produkce. Hotovo: nasazeno do produkce 2026-12-08 (Krystof), ověřeno `cktool export-schema`, první build 1.1 je build 39. Bez nasazení by se fotky s videem neuložily do iCloudu ani do komunity (verze 1.0.x nic nepoužívá, nasazení jim nevadí).

1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr**, prostředí **Development**.
4. Vlevo dole **Deploy Schema Changes...**
5. V okně mají být jen dvě změny: pole **video** u **Photo** a pole **video** u **PublicPhoto**. Kdyby tam bylo něco dalšího, nedeployuj a napiš Claudovi.
6. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

### Co testovat (verze 1.1, videa)
- + > Z fotky: v galerii jsou i videa s délkou. Vyber video delší než 8 s: ořez (posuň žlutý rámeček, nahoře se úsek přehrává), Hotovo. Spot z videa s polohou má pin na místě videa.
- Video na výšku i na šířku: na kartě rovně, hraje samo potichu dokola, nezastaví hudbu. Ťuknutí = přes celou obrazovku.
- Upravit > Přidat: galerie s fotkami a videi (z místa spotu nahoře), třetí video nejde (hláška Nejvýš 2 videa na spot). Pořadí podržením, video jako titulní.
- Crew: video na druhém telefonu v crew se stáhne a hraje.
- Zveřejněný spot s videem: v komunitě je video s rozmazanými obličeji (zkus video, kde je vidět obličej). Video k cizímu spotu jde autorovi ke schválení.
- Nahlásit > Tohle video, Moderace: video na kartě hraje.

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
- [x] **1. Jméno do App Storu: "Spotr: Street Spots"** (2026-11-30), od 2026-12-05 **"Spotr: Where to Ride"** s podtitulem (viz Texty v angličtině). Přesně "Spotr" už v App Storu je (jiná appka), na ploše telefonu zůstává "Spotr".
- [x] **2. Appka založená** (2026-11-30) na [appstoreconnect.apple.com](https://appstoreconnect.apple.com): platforma iOS, jméno "Spotr: Street Spots", hlavní jazyk English (UK), Bundle ID `cz.krechler.spotr` (v nabídce už je, Xcode ho zaregistroval), SKU třeba `spotr`, uživatelský přístup plný.
- [x] **3. Napsat Claudovi "appka založená".**

### Claude (po bodu 2, z Mac Studia)
- [x] 4. Spotr 0.1 (build 2) nahraný do App Store Connect (2026-11-30). Nahrává se přes API klíč a ruční podpis: certifikát Apple Distribution z Klíčenky a App Store profily "Spotr App Store" a "Spotr Share App Store" (založené přes API, platí do 2027-10-22, pak je založit znovu). Issuer ID je v `~/.appstoreconnect/spotr.env` (mimo git), další build stačí `scripts/testflight.sh`.
- [x] 5. Build 2 zpracovaný (2026-11-30, stav VALID), v TestFlightu připravený k přidání do skupiny.
- [x] Build 3 nahraný a zpracovaný (2026-11-30, stav VALID): angličtina, lišta bez posouvání, jednodušší filtr, burger menu, Curved wallride a Drop, celý formulář při přidávání spotu. V TestFlightu ho stačí přidat do skupiny místo buildu 2.
- [x] Build 4 nahraný a zpracovaný (2026-11-30, stav VALID): bez řádku ikonek typů, bez ukázkových spotů, menu zleva přes celou obrazovku, ikona mapy bez modré, Jazyk v menu. V TestFlightu ho stačí přidat do skupiny místo buildu 3.

### Krystof v App Store Connect > TestFlight
- [ ] 6. **Interní testování:** + u Interní testování > nová skupina (třeba "Krystof") > přidat sebe > přidat build. Do telefonu appka TestFlight z App Storu, pozvánka přijde mailem. Bez kontroly Applu, jde hned.
- [x] 7. **Informace o testu** (stav 2026-12-04, ověřeno přes App Store Connect API): kontakt pro review a e-mail pro zpětnou vazbu vyplnil Krystof (údaje nejsou v gitu), přihlášení (Sign-in required) vypnuté. Popis bety (en-GB, text níž) aktualizovaný na komunitu a iCloud a Privacy Policy URL doplnil Claude přes API.
- [ ] 8. Vyzkoušet na telefonu (seznam níž). Co nesedí, do inboxu, opravím a nahraju další build.
- [ ] 9. **Externí testování** (kamarádi, jezdci): + u Externí testování > nová skupina > přidat build > Co testovat (text níž) > kontakt pro review (jméno, e-mail, telefon, vyplníš ty, do gitu nepatří) > Odeslat ke kontrole. Po schválení zapnout veřejný odkaz a poslat ho lidem (až 10 000 testerů).
  - Stav 2026-12-04: build 24 je zpracovaný (VALID) a má vyplněné What to Test (en-GB, text v sekci Texty v angličtině). Skupina **Jezdci** s veřejným odkazem zatím **není založená** a build 24 **není odeslaný** ke kontrole: Claude to přes API neudělal, protože souhlas s veřejnou betou přišel jen přes jinou session, ne od Krystofa přímo. V App Store Connect už je externí skupina "Spotr Beta" (bez veřejného odkazu).
  - Stav 2026-12-05 (ověřeno přes API): externí skupina **Spotr Beta** má zapnutý veřejný odkaz a build 25 v ní Apple schválil (Krystof ho tam přidal sám). Skupina Jezdci se nezakládala, beta běží přes Spotr Beta.
  - Skupiny: **OG Spotrz** je interní a má přístup ke všem buildům, každý nový build v ní je sám, nic se nepřidává. **Spotr Beta** je externí: přidat do ní nový build znamená poslat ho Applu na beta review (další buildy stejné verze bývají schválené rychle, ale review to je). Proto to `scripts/testflight.sh` nedělá samo.
  - **Krystof 2026-12-05 schválil natrvalo** (přes inbox session, jeho slova "ano, posílej vždycky"): každý nový build přidat do externí skupiny Spotr Beta a poslat Applu na **beta review**. Platí jen pro beta review v TestFlightu, ne pro vydání v App Storu. Postup přes API: po zpracování buildu (VALID) `POST /v1/betaGroups/{id skupiny Spotr Beta}/relationships/builds` a `POST /v1/betaAppReviewSubmissions` s buildem.
  - Krystof to 2026-12-05 potvrdil i přímo v session, která nahrává buildy ("posílej buildy do Spotr Beta k review"). **Build 26 je ve skupině Spotr Beta a čeká na beta review** (Waiting for Review, odesláno přes API 2026-12-05).
  - Od buildu 27 to dělá `scripts/testflight.sh` sám: po nahrání spustí `scripts/beta-review.sh <číslo buildu>`, ten počká na zpracování (VALID), přidá build do Spotr Beta a odešle k beta review. Vypnout jde `SPOTR_BETA=0 scripts/testflight.sh`. What to Test se dál vyplňuje zvlášť (Claude přes API po nahrání).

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
Jméno v obchodě: **Spotr: Where to Ride** anglicky, **Spotr: Kde se jezdí** česky (od 2026-12-05, dřív "Spotr: Street Spots", nastavené v App Store Connect > App Info přes API, lokalizace en-GB a cs). Podtitul anglicky **BMX, Scoot and Skate spots**, česky **Spoty pro BMX, scoot a skate** (nastavené tamtéž, pořadí změněné 2026-12-05). Na ploše telefonu zůstává "Spotr". Appka sama je od 2026-11-30 anglicky i česky (podle jazyka telefonu).

Beta App Description (TestFlight > Test Information):

> Spotr is a community map of street spots for BMX, skate, scoot and inline. Save a spot from a photo in a few taps: the location comes from the photo and you just fine-tune the pin. Rails, ledges, stairs and transitions get their own colors and icons. Spots are shared with the community by default, so you can browse, rate and add photos to spots from other riders. Your own spots, lists and crews sync through your iCloud. Free, no ads, non-commercial.

(Aktualizováno v App Store Connect 2026-12-04.)

What to Test (build 24, veřejná beta, nastavené u buildu 24 přes API 2026-12-04):

> Spotr is a community map of street spots for BMX, skate, scoot and inline. Free, no ads, non-commercial. Please try: add a spot from a photo (+ > From photos, or Share > Spotr in Photos), the location comes from the photo, just fine-tune the pin. Fill in name, type, photo and description. Spots are shared with the community by default; switch "Don't share publicly" on if you want to keep one private. Browse public spots from other riders, rate them, add photos, report anything wrong. Import your own map from Google My Maps or a Google Maps list (Menu > Import a map), then pair the spots with photos from your gallery. Filter, lists and crews (share a list with friends via iCloud). 3D map: tilt with two fingers up. Elevation map in the map switcher shows hills. Your spots sync through your iCloud. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 36, nastavené u buildu 36 přes API 2026-12-08):

> Faster map: with thousands of spots the map should stutter less when you pan, zoom or open a spot. After launch, spots and the numbered cluster bubbles should show up on their own, without moving the map. Still in from build 35: the leaderboard refreshes by itself while many spots upload. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 35, nastavené u buildu 35 přes API 2026-12-07):

> Fix: after publishing many spots at once, your points, level and place in the leaderboard now go up on their own while the spots upload. An open leaderboard refreshes by itself, and while uploading it shows "Uploading, N spots left. Your points will keep coming." at the top. Still in from build 34: the moderator window can be closed, new handshake icon. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 34, nastavené u buildu 34 přes API 2026-12-07):

> Fix: the "Congrats, you're a moderator!" window can be closed again. Before, taps went through to the map underneath and the buttons did nothing. New handshake icon (Microsoft Fluent Emoji, MIT licence, listed in About > Open source licences) with a new animation. Still in from build 33: unpublished spots upload first and keep uploading after you close Spotr, more reliable map downloads, spots from imports no longer wait for a moderator. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 33, nastavené u buildu 33 přes API 2026-12-07):

> Fixes for public spots: spots you published that haven't reached the community yet now upload first, and uploading keeps going for a while after you close Spotr. Menu > Account shows how many are left ("Uploading to the community: N spots left"). Community spots on the map load more reliably while you move the map, and Menu > Account shows the last map download. Spots from an imported map no longer wait for a moderator because of their photos, and your spots that were waiting are released automatically. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 32, nastavené u buildu 32 přes API 2026-12-06):

> Fix: publishing many spots at once no longer stops halfway. After publishing a batch, or after installing this build, keep Spotr open for a while: your public spots finish uploading ("Publishing: N spots") and the app re-uploads any that are missing. Then other riders can see them. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 31, nastavené u buildu 31 přes API 2026-12-06):

> New: when you become a moderator for the first time (level 21 or the Moderator role), a window with an animated handshake shows up once, with a button straight to Moderation. Still in from build 30: crew invites via a web page, photo filter and photo order in Edit, moderation from level 21, bold new notifications. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 30, nastavené u buildu 30 přes API 2026-12-06):

> New in this build: crew invites now open a web page with "Open in Spotr", so a link sent via Messenger or Instagram opens the app and shows "You're in the crew". Photos added in Edit go through the photo filter. Reorder photos by holding a finger on one (the first is the cover). Moderation of new spots from level 21: your level comes only from public data, a new spot needs at least 1 yes and no no after 48 h, otherwise moderators get a reminder. Notifications: new ones are bold, seen ones are normal. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 29, nastavené u buildu 29 přes API 2026-12-06):

> Fix: the app no longer crashes when you open the leaderboard while your spots are being published (sync of published spots). Also in: after importing a map, Spotr offers to publish the ready spots. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 28, nastavené u buildu 28 přes API 2026-12-06):

> New: after importing a map, Spotr asks once "Publish N ready spots to the community?" (ready = photo, name and type). It asks once for maps you imported earlier too, and Menu > My imports > an import has a button to publish them any time. Edit > Save without any change publishes nothing. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 27, nastavené u buildu 27 přes API 2026-12-05):

> Fix: a spot from an imported map that has photos from the map now counts as complete. Open such a spot > Edit: the progress bar is full and Publish to community is green. Publishing works only with that button, spots from an import never publish on their own. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 26, nastavené u buildu 26 přes API 2026-12-05):

> New in this build: skateparks and pumptracks. The filter now has Skateparks, Pumptracks and Street spots. Add a spot at a real skatepark or pumptrack: does the app ask "Is it ...?" and fill in the name, address and opening hours? Move a pin: open a spot from an imported map > Edit > Location > Move pin, then Save. New app icon. Still in: elevation map without flicker, 3D with two fingers, search with the magnifier. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (build 25, nastavené u buildu 25 přes API 2026-12-04):

> New in this build: search on the map (magnifier next to the bell) finds addresses, streets, cities and neighbourhoods, no shops. The elevation map no longer flickers while you move the map and loads faster. 3D is now only a gesture: tilt with two fingers up, back with two fingers down; an almost flat map snaps back to flat. Please also keep trying: add a spot from a photo, share it with the community (switch "Don't share publicly" on to keep one private), browse and rate spots from other riders. If something breaks or feels off, send a screenshot and a few words through TestFlight.

What to Test (0.1, původní):

> Spotr 0.1, the first test version. For now your spots live only on your phone and disappear if you delete the app. Try importing your own map from Google My Maps (+ > Import a map), adding a spot from a photo (+ > From photos, or Share > Spotr in Photos, a whole album works too), the spot card with photos, directions and street view, the satellite map (button above +) and the category filter at the top. If something breaks or feels off, send a screenshot and a few words.

Subtitle (nejvíc 30 znaků, nastavené v App Store Connect 2026-12-05):

> BMX, Scoot and Skate spots

Podtitul česky (lokalizace cs):

> Spoty pro BMX, scoot a skate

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

> Spotr umí crew. Spoty, fotky a seznamy se zálohují do tvého iCloudu, smazáním appky už o ně nepřijdeš. Vyzkoušej: 1) Menu > Účet: nastav si přezdívku a koukni, jestli je "Zálohováno v iCloudu". 2) Menu > Crew > Nová crew, pak v crew Vytvořit pozvánku a pošli odkaz kámošům (jeden odkaz pro všechny). 3) Kámoš odkaz otevře a crew se mu objeví na mapě. 4) V crew založ seznam (Nový seznam v crew) nebo do ní přesuň svůj seznam. Kámoš ho má vidět sám, bez dalšího odkazu. 5) Kámoš přidá do seznamu crew spot s fotkou (na kartě spotu Seznamy). Objeví se ti do minuty? Je u něj "Přidal" a jeho přezdívka? 6) Oba ohodnoťte stejný spot hvězdami. Sedí průměr a počet? Co nefunguje, pošli screenshot.

Anglicky (What to Test):

> Spotr now has crews. Your spots, photos and lists are backed up to your iCloud, so deleting the app no longer loses them. Try this: 1) Menu > Account: set a nickname and check it says "Backed up in iCloud". 2) Menu > Crews > New crew, then Create an invite link and send it to your friends (one link for everyone). 3) Your friend opens the link and the crew shows up on their map. 4) Make a list in the crew (New list in the crew) or move one of your lists there. Your friend should see it without another link. 5) Your friend adds a spot with a photo to a crew list (Lists on the spot card). Does it show up for you within a minute? Does it say "Added by" with their nickname? 6) Both rate the same spot. Are the average and count right? If something breaks, send a screenshot.

Testovací scénář navíc (Krystof sám, dvě zařízení se stejným iCloudem, třeba iPhone a iPad, nebo smazání a nová instalace appky):
- Po zapnutí iCloudu se tvoje stávající spoty nahrají (menu > Účet ukazuje, kolik zbývá). U stovek fotek to chvíli trvá, appka může být zavřená, pokračuje při dalším otevření.
- Smaž appku, nainstaluj znovu z TestFlightu: spoty a fotky se vrátí.
- Úprava spotu na jednom zařízení se objeví na druhém.
- Odhlášení z iCloudu: spoty v telefonu zůstanou, zmizí jen cizí crew seznamy.

## Build 13: schéma (obrázek crew a upozornění)
Build 13 posílá u typu **Crew** nová pole **image** (obrázek crew) a **imageDate** (kdy se změnil) a u typu **PublicRating** nové pole **spotOwnerID** (komu přijde upozornění o hodnocení). Ve vývojovém prostředí už jsou (Claude, `cktool import-schema`, 2026-12-01). Do produkce je nasadí Krystof. Bez nasazení appka funguje, jen se obrázek crew neuloží do iCloudu a nechodí upozornění o hodnocení (hodnocení samo se uloží).
1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr** (pozor, v nabídce je i Bombocut).
4. Nahoře prostředí **Development**.
5. Vlevo dole **Deploy Schema Changes...**
6. V okně mají být jen nová pole **image** a **imageDate** u typu **Crew** a **spotOwnerID** u typu **PublicRating**. Nic se nemaže.
7. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: nasazeno v produkci (ověřeno `cktool export-schema` 2026-12-01).

## Build 14: schéma (Ověřeno na místě)
Build 14 posílá u typu **PublicSpot** nové pole **verifiedOnSite** (spot je ověřený fotkou s polohou u pinu, jen ano / ne, žádná poloha). Ve vývojovém prostředí už je (Claude, `cktool import-schema`, 2026-12-01). Krystof ho nasadil do produkce 2026-12-01 (ověřeno `cktool export-schema`).
1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr** (pozor, v nabídce je i Bombocut).
4. Nahoře prostředí **Development**.
5. Vlevo dole **Deploy Schema Changes...**
6. V okně má být jen nové pole **verifiedOnSite** u typu **PublicSpot**. Nic se nemaže.
7. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: nasazeno v produkci (ověřeno 2026-12-01).

### Co testovat (build 14)
- Zveřejni spot s fotkou jídla, psa nebo se screenshotem: v okně Zveřejnit je "Tohle nevypadá jako spot", spot se zveřejní bez té fotky (kámoš ji neuvidí).
- Zveřejni normální street spot (i noční fotku): fotky projdou.
- Přidej fotku jídla k cizímu spotu: "Tohle nevypadá jako spot... Neodesláno."
- Vyfoť spot s polohou a přidej ho z fotky: karta má zelené Ověřeno na místě. Přidej spot z fotky a posuň pin o víc než 1 km: otázka Fotka je odjinud.
- Po aktualizaci se jednou ukáže Zapni polohu u fotek. Otevřít Nastavení, vrátit se, tlačítko je Hotovo. V menu je Poloha u fotek.
- Fotka bez polohy (třeba stažená): nahoře tip Zapni polohu u fotek, křížek ho schová napořád.

### Co testovat (build 15)
- Přidej spot z fotky: bez typu a popisu Uložit nejde (Ještě doplň: typ, popis). Po vyplnění Uložit a zveřejnit, poprvé pravidla komunity, pak Spot je teď veřejný. Kámoš ho vidí na mapě.
- Zapni Nesdílet veřejně > vyber crew: spot je jen v crew, nikdy veřejně, ani po doplnění.
- Víc fotek najednou bez popisu: uloží se jako rozpracované (šedá tužka u pinu), po doplnění popisu se samy zveřejní.
- Import mapy: spoty mají tužku, nic se nezveřejní. Přidej k jednomu vlastní fotku (a popis, kdyby chyběl): zveřejní se jen s tvojí fotkou, fotky z mapy ne.
- Menu > Účet > Zveřejňovat nové spoty anonymně: další spot je bez přezdívky.
- Zveřejněný spot > Zrušit: už se sám znovu nezveřejní.

### Co testovat (build 16)
Schéma se od buildu 15 nezměnilo, Deploy Schema Changes netřeba.

**Nejdřív (tohle nikdo neproklikal ani v simulátoru, jen build a testy):**
- Přidej spot z fotky a rovnou v něm přidej ABD nebo video part (street knowledge je poslední část formuláře). Ulož: spot se uloží a zápis je na kartě spotu (u crew spotu jen v crew, u veřejného ho vidí i kámoš).
- Přidej víc fotek najednou (různá místa): spoty se uloží, hotové se zveřejní, nic nespadne.

**Dál:**
- Tip Zapni polohu u fotek: na čistě nainstalované appce přidej spot přes plus bez fotky, tip je nahoře. Pak přidej spot z fotky s polohou. Další přidání (i fotka bez polohy) už tip nemá.
- Klávesnice: šipka dolů nad klávesnicí ji schová (přidání a úprava spotu, street knowledge, nahlášení, přezdívka). Enter v popisu nedělá nový řádek, jen schová klávesnici. S českou klávesnicí zkontroluj, že Enter nepřepíše poslední opravené slovo.
- Limity: název se zastaví na 60 znacích, popis na 500 (u konce počítadlo). Dlouhý vložený text se ořízne, víc řádků se spojí do jednoho.
- Pořadí polí v přidání i úpravě: Fotky, Název, Typ, Další typy, Popis (nepovinné), Vyhazování (Nevím), Nejlepší doba (Přes den), Street knowledge. Uložit jde už s fotkou, názvem a typem (ukazatel pak ukáže Hotovo, popis a nejlepší doba jsou bonus).
- Starší spot, kterému chyběl jen popis (měl tužku): po aktualizaci tužka zmizí a sám se zveřejní (ne v crew, ne s Nesdílet veřejně, ne import bez vlastní fotky).
- Nahlas cizí spot a zapni Zároveň zablokovat jezdce: jeho spoty zmizí. Na kartě je už jen Nahlásit (žádné samostatné Zablokovat). Odblokuj v menu > Zablokovaní jezdci.
- Žebříček je pro všechny stejný: zablokovaný jezdec v něm zůstane a tvoje pořadí se nezmění.

### Co testovat (build 17)
Schéma se od buildu 16 nezměnilo, Deploy Schema Changes netřeba.

**Nejdřív (tohle nikdo neproklikal ani v simulátoru):**
- Přidej spot pár metrů od jiného spotu (nebo ze stejné fotky jako existující spot). Na otázku Není to tenhle spot? odpověz **Ne, je to jiný spot**: přidání pokračuje, formulář zůstane vyplněný, u stejného přidání se už znovu nezeptá a nový spot se uloží.

**Dál:**
- Přidej spot ze stejné fotky jako tvůj existující spot: Spotr se zeptá Není to tenhle spot? (s fotkou, názvem, typem a vzdáleností). Odpověz **Ano**: nový spot nevznikne, fotky se přidají k tvému spotu (stejná fotka znovu ne) a otevře se jeho karta.
- Totéž u cizího veřejného spotu: Ano pošle fotky autorovi ke schválení.
- Víc fotek najednou, kde je jedna skupina u existujícího spotu: otázka je u té skupiny (Ano / Ne, nový spot).
- Nesdílet veřejně je při přidání až úplně na konci formuláře (sekce Sdílení). V panelu dole je jen ukazatel vyplnění a Uložit.
- Mapa v polozoomu v Praze (přiblížená na čtvrť): při málo spotech (do 25) rovnou ikonky typů, při víc tečky a jen Nové (modrá jiskra) a Top (oranžová hvězda) jako ikonky navrchu. Sedí práh 25 na tvých spotech? Nebliká to při posouvání? Legenda má řádky Nové a Top.

### Co testovat (build 18)
Schéma moderace (pole `review` u PublicSpot, `reason` u Moderation, typ `ModConfig`) je v produkci, Development a Production jsou shodné (ověřeno 2026-12-02), Deploy Schema Changes netřeba.

**Pozor: rozpoznávání fotek (byt, kancelář, lidi, obličeje) je ověřené jen na Macu, ne na telefonu.** V simulátoru Vision nefunguje, takže na telefonu je to poprvé. Když něco projde nebo se zablokuje špatně, pošli screenshot do inboxu.

**Nejdřív (filtr fotek na telefonu):**
- Přidej spot z fotky stěny v bytě nebo z kanceláře: hned po výběru fotky má být krátce Kontroluju fotku… a pak **Tohle nevypadá jako spot**, s volbami Vybrat jinou fotku a Přidat jen pro mě. Přidávací okno se neotevře.
- Selfie (nebo fotka, kde jsou hlavně lidi): neprojde, důvod Na fotce jsou hlavně lidi.
- Spot s jezdcem na fotce: projde. Po zveřejnění se podívej na veřejnou verzi (třeba z telefonu kámoše): obličej je rozmazaný. Tvoje fotka v telefonu zůstane ostrá.
- Obyčejná fotka spotu venku: nic nezdrží, přidání se otevře hned.

**Dál:**
- Zoom mapy v Praze: shluky s číslem jen při oddálení na město. Blíž žádné, spoty jsou ikonky, kde mají místo, jinak tečky. Nové a Top vždy ikonkou. Nebliká to při posouvání? Ťuk na dva spoty na stejném místě ukáže seznam.
- Duplicitní spot ze stejné fotky jako existující spot: jen jedno okno (otázka Není to tenhle spot? nad mapou), bez přidávacího formuláře pod ní. Ne otevře přidání, Ano přidá fotku k existujícímu spotu.
- Nový level: kolečko s XP se doplní do plna, naskočí nový level a padá jemné confetti. Je confetti dost jemné?
- Moderace: zatím nejsou žádní moderátoři, takže sporné spoty (čekají na schválení) nikdo neschválí. Autor je vidí se štítkem Čeká na schválení, ostatní ne. S rolí Moderator jde vyzkoušet menu > Moderace > Projet swipem (doprava schválit, doleva odmítnout s důvodem, Zpět).

### Co testovat (build 19)
Opravy po testu buildu 18. Schéma se od buildu 18 nezměnilo, Deploy Schema Changes netřeba. Rozpoznávání fotek je pořád ověřené jen na Macu, ne na telefonu.

- Uložený obrázek ze Spotify Wrapped (nebo jiný obrázek uložený z appky, plakát, grafika s textem): po výběru má vyskočit **Tohle nevypadá jako spot**.
- Běžná fotka spotu z fotoaparátu telefonu musí projít bez otázky, přidání se otevře hned.
- Víc fotek najednou: u spotu odpověz na Není to tenhle spot? **Ne, nový spot** a vyplň název a podrobnosti. Po chvíli se nesmí nic přepnout a vyplněné údaje se uloží.
- Pozor: fotka bez údajů o fotoaparátu (stažená, z WhatsAppu) je teď sporná, takže spot z ní čeká na schválení. Dokud nejsou moderátoři, nikdo ho neschválí.

### Co testovat (build 20)
Schéma se od buildu 19 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-02), Deploy Schema Changes netřeba.

**Nejdřív (neověřené proti skutečné veřejné databázi, simulátor nemá iCloud):**
- Otevři svůj zveřejněný spot s lidmi na fotce: obličeje jsou rozmazané na kartě i přes celou obrazovku (stejná fotka jako v komunitě). Zruš zveřejnění: zase originál.
- Po prvním spuštění chvilku počkej a otevři svůj starší zveřejněný spot (z doby před buildem 18) z druhého účtu nebo telefonu: i staré fotky mají být rozmazané. Appka je jednou sama přenahraje.

**Dál:**
- Filtr: typy jsou malé řádky ve dvou sloupcích. V Komunitě jsou zaškrtávátka Veřejné a Soukromé (místo Jen moje, Nové a Top). Vypni Soukromé: zůstanou jen veřejné spoty. Vypnout i Veřejné nejde. Nové a Top jsou na mapě dál zvýrazněné.
- Menu > Moje importy: seznam importů s počtem a datem. Otevři import a zkus Přejmenovat, Přidat všechny do seznamu, Schovat z mapy (a zase ukázat). Smazání zkus jen na importu, který nepotřebuješ: zveřejněné, crew spoty a spoty v seznamech zůstanou.
- Legenda vlevo dole: ťukni třikrát, přepne se na všechny typy, pak na malé tlačítko, pak zpátky. Po zavření a otevření appky zůstane, jak jsi ji nechal.
- Random jib je světle zelený: je dobře vidět v parku a na satelitu?

### Co testovat (build 21)
Schéma se od buildu 20 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-03), Deploy Schema Changes netřeba.

**Nové oprávnění: přístup ke galerii.** Appka se zeptá až po ťuknutí na Spárovat. Popis u otázky je česky i anglicky (podle jazyka telefonu).

**Párování spotů z importu s fotkami z galerie:**
- Importuj svoji mapu. V dalším kroku má být okno **Spárovat spoty s obrázky z galerie podle polohy?** Ťukni na Spárovat a povol přístup.
- Rychlost: jak dlouho trvá procházení galerie a pak kontrola fotek na velké galerii? Průběh je vidět a jde zastavit (při kontrole ukáže, co se už našlo).
- Sedí fotky ke spotům (do 40 m)? Nenabízí appka selfie, lidi, screenshoty nebo uložené obrázky? Sporné fotky mají být na konci a nevybrané.
- Přidej pár fotek: spot s názvem a typem se pak sám zveřejní (když u něj není Nesdílet veřejně), obličeje ve veřejné verzi rozmazané.
- Přístup jen k vybraným fotkám: funguje taky, další fotky jde vybrat přímo v okně.
- Totéž v menu > **Moje importy** > import > **Spárovat s fotkami z galerie**.

### Co testovat (build 22)
Schéma se od buildu 21 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-03), Deploy Schema Changes netřeba.

- **Zveřejnit pro komunitu je dole v Upravit**, na kartě spotu už není. Otevři svůj soukromý spot > Upravit: tlačítko je šedé a píše, co chybí. Doplň to: zezelená. Ťukni a spot se zveřejní.
- **Smazat import:** menu > Moje importy > import > Smazat import. Smaže všechno kromě zveřejněných spotů, i spoty v seznamech a v crew (zmizí i ostatním členům crew, potvrzení řekne počet). Zkus to na importu, kde zůstaly nějaké spoty (v seznamu nebo crew): zmizí, zůstanou jen zveřejněné. Import zmizí ze seznamu.
- Stejný soubor nebo mapu pak **importuj znovu**: nahraje se načisto. Jen spoty, které zůstaly zveřejněné, ukáže jako běžné duplicity podle polohy. Smaž import i na jednom zařízení a podívej se na druhé: spoty zmizí i tam (iCloud).

### Co testovat (build 23)
Schéma se od buildu 22 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-04), Deploy Schema Changes netřeba. Překlad od Applu (Translation) nepotřebuje žádné nové oprávnění ani položku v Info.plist, App Store nic dalšího nechce vysvětlit. Google Překladač se otevírá jen odkazem v prohlížeči (popsané v [privacy.md](privacy.md)).

- **Filtr:** typy a Zdroj mají bez výběru u všech matně šedou fajfku (vidíš všechno). Ťukni na typ: dostane modrou fajfku, ostatní se odškrtnou a na mapě jsou jen vybrané. Zrušit filtr vrátí šedé fajfky.
- **Překlad cizích spotů:** otevři cizí spot v jiném jazyce (třeba španělsky nebo anglicky s telefonem v češtině, iOS 18 a novější). Název, popis, nejlepší doba a street knowledge se přeloží přímo na kartě, pod názvem je štítek Přeloženo s přepínačem Originál / Přeloženo. Když jazyk není stažený, je tam tlačítko Přeložit a iPhone se zeptá na stažení.
- **Čeština a jazyky, které Apple neumí:** u českého spotu s telefonem v angličtině je tlačítko Přeložit se šipkou, otevře Google Překladač v prohlížeči. Tvoje vlastní spoty se nepřekládají nikdy.
- **Menu > Jazyk:** stránka ve Spotru s Podle telefonu / Čeština / English. Vyber jazyk, zavři appku (přejeď nahoru z přepínače aplikací) a otevři znovu: appka je v novém jazyce. Podle telefonu vrátí jazyk iPhonu.

### Co testovat (build 24)
Schéma se od buildu 23 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-04), Deploy Schema Changes netřeba. Info.plist a entitlements beze změny.

- **Nabídka tlačítka mapy** (vpravo nahoře): Mapa / Satelit / Výšky a 3D pohled. Volba se pamatuje i po zavření appky.
- **Sklopení dvěma prsty:** dva prsty nahoru sklopí mapu do 3D, dolů zpátky. Nesmí se to plést se zoomem (roztažení prstů) ani s posunem mapy.
- **Kompas:** když je mapa sklopená nebo otočená, ukáže se vpravo dole. Ťuk vrátí plochou mapu na sever.
- **Výšková mapa:** barvy od modré (nízko) po červenou (vysoko), ulice a názvy dál vidět. Po posunu nebo zoomu se stupnice vlevo dole přepočítá na výřez (je vidět i malý kopec v ulici). Jak rychle se výšky načtou na mobilních datech?
- **Plynulost 3D:** sklop mapu na satelitu nad Prahou a posouvej: neseká se to? Spoty, tečky a shluky se chovají jako na ploché mapě?

### Co testovat (build 25)
Schéma se od buildu 24 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-04), Deploy Schema Changes netřeba. Info.plist a entitlements beze změny.

- **Výšková mapa bez blikání:** zapni Výšky a rychle posouvej a zoomuj po Praze, i na mobilních datech. Barvy nesmí blikat ani mizet, přebarví se naráz až po zastavení. Zůstane někde bílý čtverec bez barev?
- **3D jen gestem:** nabídka mapy má jen Mapa / Satelit / Výšky. Dva prsty nahoru do 3D, dolů zpět. Když mapu pustíš skoro rovně, sama se dosklopí na plochou. Nepřekáží to?
- **Hledání:** lupa nahoře vlevo od zvonku. Napiš ulici, čtvrť nebo město: návrhy z okolí nahoře, žádné obchody ani restaurace. Po výběru se mapa posune a přiblíží podle druhu místa (město celé, ulice zblízka), místo krátce zabliká.

## Build 26: schéma (skateparky a pumptracky)
Stav: hotovo, Krystof nasadil do Production 2026-12-05, Development a Production shodné.
Build 26 posílá u typů **Spot** a **PublicSpot** nové pole **parkInfo** (údaje o skateparku a pumptracku: krytý, zdarma, otevírací doba, web, adresa). Ve vývojovém prostředí už je (Claude, `cktool import-schema`, 2026-12-05). Do produkce ho před buildem 26 nasadí Krystof stejně jako dřív: CloudKit Console > CloudKit Database > kontejner iCloud.cz.krechler.spotr > Development > Deploy Schema Changes > má tam být jen nové pole parkInfo u Spot a PublicSpot > Deploy. Bez nasazení appka funguje, jen se park s vyplněnými údaji neuloží do iCloudu (zveřejní se bez údajů).

**Co testovat (skateparky a pumptracky):**
- Filtr: nahoře Skateparky, Pumptracky, Street spoty. Ťuk na kategorii vybere celou skupinu (modře), ťuk na jeden typ jen ten (u kategorie pak modrá pomlčka).
- Přidej spot u skutečného skateparku nebo pumptracku: nahoře ve formuláři má být Je to …? Ano doplní název, typ a co ví (adresa, web, otevírací doba). Sedí to?
- U skateparku není vyhazování ani ABD, místo toho krytý / venku, zdarma / placený, otevírací doba, web, adresa.
- Ikonky parků na mapě (šedý skatepark, hnědé pumptracky) a legenda.

### Co testovat (build 26)
Schéma: nové pole **parkInfo** u Spot a PublicSpot, Krystof ho nasadil do Production 2026-12-05. Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-05). Info.plist a entitlements beze změny. Nová ikona appky.

- **Skateparky a pumptracky:** ve filtru nahoře kategorie Skateparky, Pumptracky a Street spoty, ťuk na kategorii vybere celou skupinu. Přidej spot u skutečného skateparku nebo pumptracku: zeptá se appka Je to …? a doplní název, adresu a otevírací dobu? Karta parku ukáže krytý, zdarma, web. Ikonky parků na mapě a v legendě čitelné?
- **Posunout pin:** spot z importované mapy > Upravit > Poloha > Posunout pin, posuň, Použít tohle místo, Uložit. Je pin na novém místě? U zveřejněného spotu ho kamarád vidí taky na novém místě?
- **Nová ikona:** nohy zábradlí stojí přesně na schodech, na ploše telefonu i v App Storu.
- Dál z buildu 25: výšková mapa bez blikání, 3D gestem, hledání lupou.

## Moderace od LVL 21: schéma
Hotovo: nasazeno do produkce 2026-12-06 (Krystof), ověřeno `cktool export-schema`, v buildu 30.

Build 30 posílá nový typ **ReviewVote** (hlas jezdce s LVL 21+ o novém spotu) a u typu **PublicRating** index **QUERYABLE** u pole **authorID** (body za hodnocení). Ve vývojovém prostředí už je (Claude, `cktool import-schema`, 2026-12-06). **Před dalším buildem do TestFlightu** to nasaď do produkce. Bez nasazení appka funguje, jen hlas moderátora s LVL 21 nejde uložit a hodnocení se do bodů nepočítají.
1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr** (pozor, v nabídce je i Bombocut).
4. Nahoře prostředí **Development**.
5. Vlevo dole **Deploy Schema Changes...**
6. V okně má být nový typ **ReviewVote** (pole choice, reason, spotID s indexem, votedAt, voterID) a nový index u **authorID** typu **PublicRating**. Nic se nemaže.
7. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Oprávnění ReviewVote (nastaví se samo s nasazením): číst může každý, vytvořit každý s iCloudem, měnit a mazat jen tvůrce.

### Co testovat (moderace od LVL 21, build 30)
- **Level:** menu > Úspěchy. Level a body jsou teď jen z toho, co je veřejně (může být jiný než dřív). Za co jsou body: rozbal a zkontroluj seznam.
- **Upozornění:** otevři zvonek, nová jsou tučně s modrou tečkou. Zavři a otevři znovu: všechna normálně a šedá, tečka na zvonku zmizela. Ťuk na nové ho hned zešedí.
- **Moderace od LVL 21:** kdo má LVL 21, uvidí v menu Moderaci. Swipe je hlas, na kartě počet hlasů a kdy rozhodnou. Po 48 h se spot zveřejní (aspoň 1 ano a žádné ne), nebo rozhodne většina. Bez hlasů vyjede znovu nahoře v upozorněních.
- **Role Moderator** (CloudKit Console) dál rozhoduje hned a vidí i nahlášení.

### Co testovat (build 43, verze 1.1)
Krátký odkaz na spot. Build je z větve `v1.1` (d8af75e), nahraný 2026-12-13 kolem 00:08, ve skupině Spotr Beta, beta review schválená týž den. Associated Domains je v archivu i v nahraném buildu. Schéma beze změny, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-12). Web je živý od 2026-12-12 večer. Build 41 a 42 krátký odkaz neumí, **na obou telefonech musí být build 43**. V App Store Connect je od 2026-12-13 připojený k verzi 1.1 místo buildu 42.
1. Veřejný spot: Sdílet do Messengeru. Odkaz je krátký (`.../spotr/spot?` a 22 znaků). Ťukni na **samotný odkaz** i na **náhled pod ním**, obojí má otevřít kartu spotu. Totéž Instagram, WhatsApp a Zprávy.
2. Soukromý spot a pozvánka do crew v Messengeru: ťukni na odkaz i na náhled. Odkaz fungovat musí. Náhled buď taky, nebo Spotr poradí ťuknout na samotný odkaz.
3. Starý dlouhý odkaz na veřejný spot z dřívější zprávy pořád otevře spot.
4. Bez Spotru (nebo na počítači): stránka "Spot ve Spotru" s App Storem, u veřejného spotu bez názvu a bez map.
- Posílej vždy **nový odkaz**: Messenger si náhled staršího odkazu může pamatovat.

### Co testovat (build 42, verze 1.1)
Build je z větve `v1.1` (b3601d3), nahraný 2026-12-12 kolem 22:12, ve skupině Spotr Beta, beta review schválená týž den. Associated Domains je v archivu i v nahraném buildu. Schéma CloudKitu beze změny, Development a Production jsou shodné, Deploy Schema Changes netřeba (moderace po fotkách používá typy Moderation a ReviewVote tak, jak v Production jsou, ověřeno `cktool export-schema` 2026-12-12). V App Store Connect ho u verze 1.1 2026-12-13 nahradil build 43.
1. Moderace: swipe doleva a doprava listuje fotkami a videi, nic se tím nerozhodne. Rozhodují jen tlačítka dole.
2. Nový spot s víc fotkami: napřed každá fotka (Fotka 1 ze 3...), pak Celý spot. Jednu fotku zamítni a spot schval. Z druhého telefonu: spot je vidět bez té fotky.
3. Autor spotu: přijde mu Fotka neprošla, fotku má na kartě se štítkem Vidíš ji jen ty. Uprav spot a ulož: fotka se ostatním nevrátí.
4. Zamítni všechny fotky: spot neprojde a vybereš důvod. Zpět vrací i rozhodnutí o fotce.
5. Filtr a výběr typu: Skate/bikepark je jedna kategorie, v Pumptracích je jen Asfalt a Hlína. Dřív uložený bikepark je pod Skate/bikeparky.
6. Dál z buildu 41: odkaz na spot a pozvánka do crew přes Messenger, Instagram a Zprávy.

### Co testovat (build 41, verze 1.1)
Schéma se od buildu 40 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-12). Nové oprávnění Associated Domains je v archivu i v nahraném buildu (ověřeno `codesign` a přes API), soubor pro Apple je živý. Build je z větve `v1.1`, od 2026-12-12 ve skupině Spotr Beta, beta review schválená týž den. V App Store Connect ho u verze 1.1 týž den nahradil build 42.

- **Sdílet spot:** pošli veřejný i soukromý spot přes Messenger, Instagram a Zprávy a ťukni na odkaz na druhém telefonu. Veřejný otevře svoji kartu, soukromý přidání spotu s místem, názvem a typem (jde uložit i bez fotky).
- **Bez Spotru:** odkaz otevře stránku se spotem, App Storem a mapami.
- **Pozvánka do crew:** odkaz otevře rovnou Spotr a okno Jsi členem crew.
- **Moderace:** když není co schvalovat nebo je hotovo, křížek a fajfka dole nejsou, jen zpráva a malé Zpět.
- Dál z buildů 39 a 40: videa ([Co testovat (verze 1.1, videa)](#co-testovat-verze-11-videa)) a odkaz na jedno místo z Map.

### Co testovat (build 39, verze 1.1)
Schéma: pole `video` u Photo a PublicPhoto je v produkci (Deploy Schema Changes udělal Krystof 2026-12-08), Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-08). Build je z větve `v1.1`, jde do skupiny Spotr Beta k beta review. Verze 1.0.1 (build 38) v App Store Connect zůstává beze změny.

Co přesně zkoušet: [Co testovat (verze 1.1, videa)](#co-testovat-verze-11-videa).

### Co testovat (build 38, verze 1.0.1)
Schéma se od buildu 37 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-08). Build jde do skupiny Spotr Beta k beta review. Verze 1.0 (build 37) pro App Store zůstává beze změny.

- **Street knowledge v Upravit:** ťukni na ABD nebo video part, uprav ho a smaž, i u veřejného spotu. Na kartě mají moje zápisy tužku.
- **Vybraný pin:** ťukni na spot, pin otevřené karty je větší a navrch, po zavření karty se vrátí.
- **Import:** importuj svoji mapu, vrstvy Rails, Ledges, Transitions mají sedět na typ, ostatní "Podle jména".
- **Galerie při přidání z fotek:** první otázka na přístup k fotkám, pak "Pokračovat, kde jsi skončil?" a posun na poslední přidanou fotku. Rychlost scrollu s 5000+ fotkami. Bez přístupu systémový výběr.
- **Přidat fotky na kartě:** nahoře fotky vyfocené u spotu, pod nimi celá galerie, kontrola fotek jako v Upravit.

### Co testovat (build 36)
Schéma se od buildu 35 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-08). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Mapa s hodně spoty:** s tisíci spotů (velký import, Vídeň, Praha) posouvej mapu, zoomuj a otevři kartu spotu. Má se míň sekat než v buildu 35.
- **Bubliny po startu:** zavři Spotr úplně a spusť znovu. Spoty a bubliny s čísly se mají ukázat samy, bez posunutí mapy.
- Dál z buildu 35: žebříček se po hromadném nahrání obnovuje sám.

### Co testovat (build 35)
Schéma se od buildu 34 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-07). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Žebříček po hromadném nahrání:** zveřejni hodně spotů najednou (nabídka po importu), otevři žebříček a nech ho otevřený. Body, level a pořadí přibývají samy (po pár vteřinách, při dlouhém nahrávání nejdýl po 45 s), seznam neskáče. Nahoře "Nahrává se, zbývá N spotů", po konci zmizí.
- Dál z buildu 34: oslava moderátora jde zavřít, nová ikonka.

### Co testovat (build 34)
Schéma se od buildu 33 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-07). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Oslava moderátora jde zavřít:** Otevřít moderaci vede do menu na Moderaci, Později okno zavře. Mapa pod oknem se při ťuknutí nehýbe. Kdo už oslavu viděl, znovu ji neuvidí (jednou na účet a telefon).
- **Nová ikonka:** podání rukou bez kruhu vyskočí, potřese se, bliknou čárky a padají papírky. O appce > Licence open source ukazuje licenci MIT.
- Dál z buildu 33: nenahrané spoty napřed, stažení mapy, spoty z importu bez čekání.

### Co testovat (build 33)
Schéma se od buildu 32 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-07). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Nenahrané spoty napřed:** autor vídeňských spotů nainstaluje build 33 a spustí Spotr. Menu > Účet ukazuje "Nahrává se do komunity, zbývá spotů: N", číslo klesá. Když appku zavře, nahrávání ještě chvíli doběhne.
- **Stažení mapy:** přibliž Vídeň a posouvej mapu během načítání. Komunitní spoty se ukážou. V Menu > Účet je řádek Poslední stažení mapy (oblasti, spoty, zobrazené, čekající, blokované). Screenshot pomůže, kdyby něco chybělo.
- **Spoty z importu:** zveřejněný spot z importu (fotky z My Maps) je hned veřejný, nečeká na moderátora. Dřív čekající spoty se po aktualizaci uvolní samy.

### Co testovat (build 32)
Schéma se od buildu 31 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-06). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Hromadné zveřejnění:** zveřejni víc spotů najednou (třeba z importu). Appka píše "Zveřejňuje se: N spotů", nech ji otevřenou. Nahrávání se nepřeruší ani při stahování fotek nebo posunu mapy.
- **Kontrola při spuštění:** po instalaci buildu si appka sama zkontroluje tvoje veřejné spoty a chybějící nahraje znovu. Kámoš s vídeňskými spoty jen spustí appku a nechá ji chvíli otevřenou, pak je ostatní uvidí.

### Co testovat (build 31)
Schéma se od buildu 30 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-06). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Oslava moderátora:** kdo poprvé získá Moderaci (LVL 21 nebo role Moderátor), uvidí jednou okno s animovaným podáním rukou a confetti. Otevřít moderaci vede rovnou do menu na Moderaci, Později okno zavře. Při LVL 21 nahradí oznámení levelu. Krystof má roli, uvidí ho po instalaci sám.
- Dál z buildu 30: pozvánka do crew přes stránku, fotky v Upravit, moderace od LVL 21, upozornění.

### Co testovat (build 30)
Schéma: nový typ ReviewVote a index QUERYABLE u PublicRating.authorID jsou v produkci (Deploy Schema Changes udělal Krystof 2026-12-06), Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-06). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Pozvánka do crew:** pošli pozvánku přes Messenger nebo Instagram, na druhém telefonu otevři odkaz, Otevřít ve Spotru. Okno "Jsi členem crew". Starý iCloud odkaz ze Zpráv dál funguje.
- **Fotky v Upravit:** přidej v Upravit screenshot nebo kresbu, appka se zeptá Odebrat fotku / Přidat jen pro mě.
- **Pořadí fotek:** podrž fotku v Upravit nebo při přidání spotu a posuň ji. První je titulní, u zveřejněného spotu i v komunitě.
- **Moderace od LVL 21:** level a body jen z veřejných dat (Úspěchy, žebříček). Nový spot schválí aspoň 1 ano a žádné ne po 48 h, bez hlasů přijde moderátorům připomínka. Role Moderator rozhoduje hned.
- **Upozornění:** nová tučně s modrou tečkou, po zavření seznamu nebo ťuknutí normálně a šedší.

### Co testovat (build 29)
Schéma se od buildu 28 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-06). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Pád na žebříčku:** zveřejni hotové spoty z importu (Moje importy > import > Zveřejnit). Během nahrávání smaž jiný zveřejněný spot nebo import a otevři žebříček. Appka nespadne.
- Dál z buildu 28: nabídka Zveřejnit N hotových spotů po importu a v Moje importy.

### Co testovat (build 28)
Schéma se od buildu 27 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-06). Nové pole `importPublishApproved` je jen v telefonu, do iCloudu nejde. Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Staré importy:** po spuštění se appka jednou zeptá "Zveřejnit N hotových spotů pro komunitu?" pro mapy, které už v telefonu máš. Zveřejnit, pak na kartě spotu Veřejné. Rozpracované spoty a spoty v crew zůstaly jen pro tebe?
- **Nový import:** po zavření importu stejná otázka s počtem hotových spotů. Teď ne je nechá jen pro tebe.
- **Moje importy:** Menu > Moje importy > import: tlačítko "Zveřejnit N hotových spotů pro komunitu".
- **Uložit bez změny:** spot z importu > Upravit > Uložit bez jakékoli změny. Úprava se zavře, nic se nezveřejní.

### Co testovat (build 27)
Schéma se od buildu 26 nezměnilo, Development a Production jsou shodné (ověřeno `cktool export-schema` 2026-12-05). Info.plist a entitlements beze změny. Build jde do skupiny Spotr Beta k beta review.

- **Fotky z importu:** spot z importované mapy s fotkami z mapy (třeba "ledge + 5 stairs") > Upravit. Ukazatel vyplnění je plný, nepíše Chybí: fotka, a Zveřejnit pro komunitu je zelené.
- **Zveřejnění tlačítkem:** ťukni na Zveřejnit. Fotky z mapy jsou v komunitě, obličeje rozmazané. Ostatní spoty z importu se samy nezveřejnily (Moje importy, filtr Veřejné).

## Inbox z buildu 10: schéma
Build 11 posílá nové pole **avatar** (profilovka) u typu **Profile**. Ve vývojovém prostředí už je (Claude, `cktool import-schema`, 2026-12-01). Do produkce ho nasadí Krystof, jinak se vlastní profilovka v TestFlightu neuloží do iCloudu (profil bez fotky a všechno ostatní funguje i bez toho).
1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr** (pozor, v nabídce je i Bombocut).
4. Nahoře prostředí **Development**.
5. Vlevo dole **Deploy Schema Changes...**
6. V okně má být jen nové pole **avatar** u typu **Profile**. Nic se nemaže.
7. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: nasazeno, pole avatar je v produkci (ověřeno 2026-12-01).

## Inbox z buildu 5: schéma
Build 7 posílá do iCloudu nové věci: typ **Knowledge** (ABD a video party), pole **sports** u typu Profile a pole **bestTimeTags** u typů Spot a PublicSpot. Ve vývojovém prostředí už jsou (Claude, `cktool import-schema`, 2026-12-01). Než se build 7 začne testovat, je musí Krystof nasadit do produkce, jinak iCloud odmítne uložit spot s bublinkami, sporty i street knowledge (v telefonu zůstanou, nahrají se po nasazení).
1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **iCloud.cz.krechler.spotr** (pozor, v nabídce je i Bombocut).
4. Nahoře musí být prostředí **Development**.
5. Vlevo dole **Deploy Schema Changes...**
6. V okně zkontroluj: nové typy **Knowledge** a **Crew** (crew jako skupiny, build 8), nové pole **sports** u Profile a **bestTimeTags** u Spot a PublicSpot. Nic se nemaže.
7. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: nasazeno 2026-12-01 po buildu 8 (Knowledge, Crew, sports, bestTimeTags), ověřeno `cktool export-schema --environment production`.

## Komunita (fáze 3)
Stav 2026-12-01: kód fáze 3 je v appce (build 6). Schéma s novými typy je ve vývojovém i produkčním prostředí: Krystof ho nasadil spolu s opravou sdílení crew (Deploy Schema Changes nasadí celé Development), ověřeno `cktool export-schema`, obě prostředí jsou shodná. Build 6 z TestFlightu tak komunitu rovnou vidí.

### ~~Krystof: nasadit schéma do produkce~~ (hotovo 2026-12-01, postup pro příští změny schématu)
1. Otevři [CloudKit Console](https://icloud.developer.apple.com) a přihlas se.
2. Dlaždice **CloudKit Database**.
3. Nahoře vyber kontejner **`iCloud.cz.krechler.spotr`** (POZOR, v nabídce je i Bombocut, ten ne).
4. Nahoře musí být prostředí **Development**.
5. Vlevo dole **Deploy Schema Changes...**
6. V okně zkontroluj, že se nasazuje: nové typy **PublicSpot, PublicPhoto, PublicRating, SpotUpdate, Report, Moderation, PublicProfile**, role **Moderator** a nová pole u typu **Spot** (status, statusAt, statusBy, publishedAt, publishedAnonymously, publishedPhotoIDs, privatePhotoIDs, rejectedPhotoIDs). Nic se nemaže.
7. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: nasazeno 2026-12-01 po buildu 8 (Knowledge, Crew, sports, bestTimeTags), ověřeno `cktool export-schema --environment production`.

### Role moderátora
Moderátorů může být víc. Moderátor rozhoduje o nahlášeném obsahu (Nechat / Odstranit) a dostane upozornění, když má spot, fotka nebo zápis street knowledge 3 a víc nahlášení. Role se dává iCloud účtu v CloudKit Console, appka v sobě žádný seznam moderátorů nemá.

Co potřebuješ od moderátora: jeho **iCloud id ze Spotru**. Najde ho v appce z TestFlightu nebo App Storu (ne z Xcode, to je jiné prostředí): Menu > Účet > dole **Tvoje iCloud id** > **Kopírovat** a pošle ti ho (třeba do Zpráv). Začíná podtržítkem, např. `_3f2a...`. Není v něm jméno ani e-mail.

Přidání role (jen Krystof, jednou pro každého moderátora):
1. [CloudKit Console](https://icloud.developer.apple.com) > dlaždice **CloudKit Database**.
2. Nahoře kontejner **`iCloud.cz.krechler.spotr`** (ne Bombocut) a prostředí **Production**.
3. Vlevo **Records**. Databáze **Public Database**, zóna **_defaultZone**, typ záznamu **Users**.
4. **Query Records** (případně filtr **recordName** = id od moderátora). Otevři záznam, jehož Record Name je to id.
5. U pole **Roles** přidej **Moderator** > **Save**.
6. Moderátor v appce: od dalšího buildu se role pozná sama při spuštění (nejvýš jednou za 12 h), stačí appku zavřít a otevřít. Dřív (a jako záloha) Menu > O appce > 7× ťuknout na řádek s verzí. Role platí bez ohledu na level a rozhodnutí platí hned. V menu přibude **Moderace** a v Upozorněních druh **Nahlášení (pro moderátory)**. Push mu chodí, jen když má v telefonu povolená upozornění.
7. Odebrání: stejná cesta, u pole Roles **Moderator** smazat.

Bez role appka při Nechat / Odstranit napíše "Nejde to. Tvůj iCloud účet potřebuje roli Moderator." Tvoje vlastní role se přidává stejně (tvoje id je v menu > Účet).

Pravidla: nahlášený obsah se nikdy sám nesmaže. U nahlašovatele se skryje hned, všem po 3 nahlášeních od různých lidí, a moderátorům přijde jedno upozornění. **Nechat** vrátí obsah všem a vynuluje nahlášení. **Odstranit** ho skryje natrvalo pro všechny (jde vrátit v Moderaci > Odstraněno), autorovi zůstane soukromý spot a přijde mu upozornění. App Store chce, aby se nahlášení řešila do 24 hodin.

## Build 18: schéma (moderace nových spotů)
Build 18 posílá u typu **PublicSpot** nové pole **review** (spot čeká na schválení, s indexem QUERYABLE), u typu **Moderation** nové pole **reason** (důvod odstranění nebo neschválení) a nový typ **ModConfig** (nastavení, které spoty čekají). Ve vývojovém prostředí už jsou (Claude, `cktool import-schema`, 2026-12-02). Bez nasazení appka funguje jako dřív: spoty jsou veřejné hned a nic nečeká.
1. [CloudKit Console](https://icloud.developer.apple.com) > **CloudKit Database**.
2. Nahoře kontejner **iCloud.cz.krechler.spotr** (pozor, ne Bombocut) a prostředí **Development**.
3. Vlevo dole **Deploy Schema Changes...**
4. V okně má být nový typ **ModConfig**, pole **review** u PublicSpot (s indexem) a pole **reason** u Moderation. Nic se nemaže.
5. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: hotovo, v produkci (Development a Production shodné, ověřeno 2026-12-02 před buildem 18).

### Moderace nových spotů (pro moderátory)
- Nový veřejný spot může čekat na schválení. Které čekají, se nastavuje v menu > **Moderace** > **Čeká na schválení**: **Jen sporné** (výchozí, spoty s fotkou, u které si filtr fotek není jistý) nebo **Všechny nové spoty**. Platí pro všechny hned, bez nového buildu. Změnit to jde jen s rolí Moderator.
- Moderátorovi přijde upozornění **Nový spot ke schválení**. Ťuk otevře obrazovku se spotem přes celý displej (nebo menu > Moderace > **Projet swipem**). Doprava = schválit (spot uvidí všichni), doleva = neschválit a vybrat důvod (autorovi zůstane soukromý a přijde mu upozornění s důvodem). Další fotky ťukem vlevo / vpravo na fotce. **Zpět** vrátí poslední rozhodnutí.
- Na stejné obrazovce jsou i nahlášené spoty, fotky a zápisy (3 a víc nahlášení): doprava **Nechat**, doleva **Odstranit**.
- Nastavení bez moderátora (Krystof v prohlížeči): [CloudKit Console](https://icloud.developer.apple.com) > **CloudKit Database** > kontejner **iCloud.cz.krechler.spotr**, prostředí **Production** > **Records** > **Public Database**, **_defaultZone**, typ **ModConfig** > **Query Records**. Když tam záznam je, otevři ho a pole **reviewMode** změň na `all` (všechny nové) nebo `unsure` (jen sporné) > **Save**. Když tam žádný není, **+** (nový záznam), typ **ModConfig**, pole **reviewMode** = `all` nebo `unsure` > **Save**. Platí poslední změněný záznam. Appka si ho načte při dalším spuštění nebo posunu mapy.
- Dokud nejsou moderátoři, spoty ve frontě nikdo neschválí. V režimu Jen sporné to postihne jen sporné spoty (dokud filtr fotek sporné neumí, žádné).

## Build 15: schéma (moderace a street knowledge veřejně)
Build 15 posílá nové typy **PublicKnowledge** (ABD a video party u veřejných spotů) a **ModQueue** (obsah se 3+ nahlášeními, push moderátorům), u typu **Report** nové pole **note** (text u důvodu Jiné) a u typu **Moderation** nová pole **spotID** a **targetUserID** a indexy (QUERYABLE) u **action**, **targetKind** a **targetUserID**. Ve vývojovém prostředí už jsou (Claude, `cktool import-schema`, 2026-12-01). Bez nasazení appka funguje, jen se street knowledge nezveřejní, moderátorům nechodí push a autor se nedozví o odstranění.
1. [CloudKit Console](https://icloud.developer.apple.com) > **CloudKit Database**.
2. Nahoře kontejner **iCloud.cz.krechler.spotr** (pozor, ne Bombocut) a prostředí **Development**.
3. Vlevo dole **Deploy Schema Changes...**
4. V okně mají být nové typy **PublicKnowledge** a **ModQueue**, pole **note** u Report, **spotID** a **targetUserID** u Moderation a nové indexy u Moderation. Nic se nemaže.
5. **Deploy**. Napiš Claudovi, ověří to (`xcrun cktool export-schema --environment production`).

Stav: nasazeno v produkci 2026-12-01, ověřeno `cktool export-schema`.

### Co testovat (komunita)
Dva telefony se dvěma různými iCloud účty (ty a kamarád), oba s buildem 6 z TestFlightu. Schéma v produkci je (2026-12-01).

Česky (pro testery):

> Spotr má komunitu: spoty jde zveřejnit pro všechny. Vyzkoušej: 1) Na kartě svého spotu dole Zveřejnit pro komunitu (poprvé odsouhlasíš pravidla). Vyber přezdívku nebo anonymně. 2) Kámoš si posune mapu na stejné místo: objeví se mu tvůj spot do minuty? Má štítek Nové? 3) Kámoš na kartě tvého spotu ťukne Přidat fotky a pošle fotku. Přijde ti upozornění? V menu > Fotky ke schválení ji schval. Objeví se mu u spotu? 4) Kámoš změní stav spotu (Stav > Změnit, třeba Zmetalovaný). Vidíš to u sebe i s jeho přezdívkou? 5) Oba ohodnoťte spot. 6) Kámoš spot nahlásí (Nahlásit, v okně jde zároveň zablokovat jezdce): u něj zmizí. 7) Menu > Žebříček a odznaky: máš body? 8) Zruš zveřejnění: zmizí spot kámošovi? Co nefunguje, pošli screenshot.

Anglicky (What to Test):

> Spotr now has a community: you can share spots with everyone. Try this: 1) On one of your spot cards, tap Share with the community (agree to the rules the first time). Pick a nickname or share anonymously. 2) Your friend moves the map to the same place: does your spot show up within a minute? Does it have the New badge? 3) Your friend taps Add photos on your spot and sends a photo. Do you get a notification? Approve it in Menu > Photos to approve. Does your friend see it on the spot? 4) Your friend updates the status (Status > Update, e.g. Skatestopped). Do you see it with their nickname? 5) Both rate the spot. 6) Your friend reports the spot (Report, blocking the rider is an option there): it disappears for them. 7) Menu > Leaderboard and badges: do you have points? 8) Stop sharing: does the spot disappear for your friend? If something breaks, send a screenshot.

## Checklist: App Store (veřejné vydání), krok 3.7
Odeslání ke kontrole a vydání dělá Krystof. Stav 2026-12-01, **nahrazený sekcí [Vydání 1.0](#vydání-10-v-app-storu-připraveno-2026-12-08) (2026-12-08)**: screenshoty, texty, věk, URL a poznámky jsou hotové, App Privacy, kontakt a role moderátora jsou v checklistu Krystofa.

### Hotovo v appce (Claude)
- [x] Nahlašování spotů, fotek a street knowledge, blokování jezdců (od 2026-12-01 jen v okně nahlášení a při odmítnutí fotky, žebříček neovlivní), skrytí po 3 nahlášeních, moderátorský pohled (App Review pravidlo 1.2 pro obsah od lidí).
- [x] Pravidla komunity (podmínky pro obsah od lidí, nulová tolerance) se odsouhlasí před prvním příspěvkem, jdou si přečíst v menu.
- [x] Zásady soukromí česky i anglicky s komunitou: [docs/privacy.md](privacy.md).
- [x] Privacy manifest (`Spotr/PrivacyInfo.xcprivacy`): id uživatele, fotky a obsah od uživatele, jen pro funkci appky, žádné sledování.
- [x] Appka je celá anglicky i česky.

### Chybí (Krystof, nebo Krystof s Claudem)
- [ ] **Finální ikona a art** (teď pracovní ikona). Jméno, ikona a art jsou vyhrazené (`TRADEMARK.md`).
- [ ] **Screenshoty** pro iPhone 6,9" (1320 × 2868) a 6,5" (1284 × 2778), aspoň 3, nejlépe 5: mapa se spoty, karta spotu, přidání z fotky, crew seznam, komunita a žebříček. Claude je umí udělat ze simulátoru s ukázkovými daty (`-sampleSpots -demoCommunity`), stačí říct.
- [ ] **Popis, podtitul a klíčová slova** pro obchod: návrh výš v "Texty v angličtině", doplnit větu o komunitě. Čeština jako druhý jazyk.
- [ ] **Štítky soukromí v App Store Connect** (App Privacy): Data Linked to You > Identifiers (User ID), User Content (Photos, Other User Content), účel App Functionality, Tracking: No. Odpovídá privacy manifestu.
- [ ] **Věková kategorie** (Age Rating): otázka na obsah od uživatelů = ano (spoty, fotky, přezdívky), bez filtrování webu. Nejspíš vyjde 12+ nebo podle nového dotazníku 13+.
- [ ] **EULA:** stačí standardní Apple EULA, pravidla komunity jsou v appce. Volitelně odkaz na pravidla do popisu.
- [ ] **Kontakt pro App Review:** jméno, telefon a e-mail se vyplňují jen v App Store Connect (ne do repa). Do poznámky pro App Review: "Content is user-generated. Report: spot card > Report (also street knowledge: hold a note). Block: the Also block this rider switch in the report sheet, or Reject and block in Photos to approve. Unblock: menu > Blocked riders. Moderation: hidden view for the developer. Sign in to iCloud on the device to contribute."
- [ ] **Support URL a Privacy Policy URL:** GitHub repo a `docs/privacy.md` (odkaz na GitHub stačí).
- [x] Schéma fáze 3 v produkci (2026-12-01).
- [ ] Role moderátora pro Krystofův iCloud účet a další moderátory (postup výš v Role moderátora).
- [ ] Rozhodnout licenci veřejných dat (návrh ODbL jako OpenStreetMap) a doplnit ji do pravidel a zásad.
- [ ] Share Extension otevírá appku neoficiální cestou (krok 1.3), kdyby to App Review vadilo, stačí záloha (fotka počká).
