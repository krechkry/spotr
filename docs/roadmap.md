# Roadmap a aktuální stav

Poslední aktualizace: 2026-12-24 (**Verze 1.2 je v App Storu** (build 45, Krystof vydal 2026-12-24), `v1.2` spojená do `main`. **Verze 1.2.1 je v App Store Connect založená** (build 50, What's New cs, en-GB, en-US, poznámky pro Apple, ruční vydání), Add for Review a Submit klikne Krystof. G z kontroly buildu 50 zapsané v [Audit 2026-12-23](#audit-2026-12-23-další-nálezy-neschválené)). 2026-12-24 (**FIX z kontroly auditu, díry A až E, a build 50 (verze 1.2.1) v TestFlightu**: spot kamaráda v crew zveřejní a zruší jen on sám, zveřejněný spot, o kterém telefon neví, že je nový, jde přes moderaci, každá nestažená fotka se zkusí znovu, fotka bez veřejné kopie se po 3 pokusech vynechá (karta řekne, spot bez fotky nejde ven), přebitá fotka se po chybě nahraje znovu, pojistka schématu jen pro `invalidArguments`. F (veřejná duplicita z importu) jen zapsané v [Audit 2026-12-23](#audit-2026-12-23-další-nálezy-neschválené). Build 50 ve Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW), schéma beze změny). 2026-12-23 (**FIX z auditu, fotky komunity, zveřejňování, crew a moderace, a build 49 (verze 1.2.1) v TestFlightu**: fotky u cizího spotu hned po startu a po slabém signálu, zveřejněné spoty a street knowledge se po chybě nahrají samy (Čeká na nahrání na kartě), crew spot kamaráda už telefon nebere jako svůj, nový spot jde k moderátorovi i při neúspěšném nahrání fotky a při výpadku sítě. Build 49 se všemi opravami z auditu ve Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW), schéma beze změny). 2026-12-23 (**FIX z auditu v `v1.2`**: import nesloučí místo do cizího veřejného spotu, Upravit nesmaže fotky, které přibyly během úpravy, víc spotů najednou bez nepravdivé hlášky o rozpracovaných spotech, do dalšího buildu, schéma beze změny. Další nálezy auditu jsou neschválené v [Audit 2026-12-23](#audit-2026-12-23-další-nálezy-neschválené)). 2026-12-22 (**FIX spoty komunity i z oddálené mapy a build 48 (verze 1.2.1) v TestFlightu**: příčina neviditelných spotů v Brně a v Maroku nebyla v datech, appka stahovala spoty komunity jen do výřezu asi 35 km. Teď celý výřez i z dálky (hrubší oblasti, napřed střed), štítek Načítám spoty komunity a chyba se Zkusit znovu. Build 48 s touhle opravou a parky v Cestovateli ve Spotr Beta, zpracovaný (VALID), beta review odeslaná (WAITING_FOR_REVIEW), schéma beze změny). 2026-12-22 (**CHANGE skateparky a pumptracky v Cestovateli v `v1.2`**: parky s vlastní fotkou se počítají do Z galerie, Tour, Za hranicemi a Kontinentů, do dalšího buildu, schéma beze změny). 2026-12-20 (**verze 1.2.1, build 47 v TestFlightu**: Krystof zvolil B, 1.2 vychází s buildem 45, novinky z buildu 46 jako 1.2.1. Build 47 ve Spotr Beta, beta review odeslaná. Verzi 1.2.1 v App Store Connect Apple nedovolí založit, dokud 1.2 čeká na vydání, na řadě Krystof: Release 1.2, pak Claude založí 1.2.1, checklist v [app-store.md](app-store.md#verze-121-build-48)). 2026-12-20 (**build 46 (verze 1.2) v TestFlightu**: Moje poloha, Navrhnout úpravu, oprava sekání a mezipaměti komunity, ve Spotr Beta, beta review schválená, schéma `EditSuggestion` v Production ověřené. **Verze 1.2 v App Store Connect je s buildem 45 už schválená** (Pending Developer Release), build 46 do ní bez Developer Reject nejde, na řadě Krystof: volba A nebo B v [app-store.md](app-store.md#vydání-12-s-buildem-46-krystof-rozhodne)). 2026-12-19 (**FIX 1 GB dat a sekání od testera v `v1.2`**: kolo zveřejňování už nenačítá celou databázi pro každý veřejný spot, stažení komunity nespouští iCloud ani zveřejňování, mezipaměť komunity se sama čistí po 30 dnech, Místo v tomto iPhonu a Vyčistit mezipaměť v Účtu, do dalšího buildu, schéma beze změny, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-18 (**Navrhnout úpravu, krok 4 ze 4: moderace a body v `v1.2`, funkce v kódu hotová**, schéma beze změny proti kroku 1, na řadě Krystof: Deploy Schema Changes do Production a test na telefonu dvěma iCloud účty, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-18 (**Navrhnout úpravu, krok 3 ze 4: autor spotu přijme nebo odmítne návrh v `v1.2`**, schéma beze změny, moderace a body přijdou v kroku 4, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-18 (**Navrhnout úpravu, krok 2 ze 4: poslání návrhu z karty cizího spotu v `v1.2`**, autor a moderace přijdou v krocích 3 a 4, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-18 (**tlačítko Moje poloha i se směrem pohledu v `v1.2`**, do dalšího buildu, build 45 ho nemá, schéma beze změny, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-18 (**Navrhnout úpravu cizího spotu do 1.2, krok 1 ze 4: logika, testy a nový typ `EditSuggestion` v Development**, na řadě Krystof: Deploy Schema Changes do Production před buildem s touhle funkcí, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-17 (**verze 1.2 připravená pro App Store: build 45 v TestFlightu a připojený k verzi 1.2 v App Store Connect**, What's New a poznámky pro Apple vyplněné, ruční vydání, nic neodesláno, na řadě Krystof: test buildu 45, Add for Review, Submit, Release, checklist v [app-store.md](app-store.md#vydání-12-krystof-klikne)). 2026-12-17 (**mazání fotek v Upravit: smazaná fotka se nevrací z iCloudu, větší křížek**, do dalšího buildu, schéma beze změny, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-17 (**přebití filtru fotek od testera buildu 44: Je to spot, poslat ke schválení**, do dalšího buildu, schéma beze změny, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12). Předtím `main` s vydanou 1.1 a Webem 1.0 spojená do `v1.2`, feedback testera z buildu 44 se staví, pak release 1.2). 2026-12-13 (**build 44 (verze 1.2) v TestFlightu: vycentrování pinu nad kartou a swipe mezi spoty**, ve Spotr Beta, beta review čeká na Apple, schéma beze změny, viz [Verze 1.2](#verze-12-vycentrování-a-swipe-mezi-spoty-2026-12-13-větev-v12)). 2026-12-15 (**web: satelit, výšky a 3D jsou živě**, viz [Web 1.0](#web-10-od-2026-12-13)). 2026-12-13 (**verze 1.1 je vydaná v App Storu**, větev `v1.1` spojená s `main`). 2026-12-13 (**Web 1.0 je živě**: mapa veřejných spotů v prohlížeči na `krechkry.github.io/spotr/map`, jen prohlížení, viz [Web 1.0](#web-10-od-2026-12-13)). 2026-12-12 (web: oprava pozvánky do crew v prohlížečích uvnitř appek, App Store, pryč beta, viz [Pozvánka do crew](#pozvánka-do-crew-přímo-do-appky-2026-12-06-change-z-inboxu-build-30)). 2026-12-08 (**Spotr 1.0 je v App Storu od 2026-12-08.** Verze 1.0.1 s buildem 38 je v App Store Connect připravená (What's New, ruční vydání), nic neodesláno. Na řadě Krystof: test buildu 38, Add for Review, Submit, Release, checklist v [app-store.md](app-store.md#vydání-101-krystof-klikne). Předtím build 38 (verze 1.0.1) v TestFlightu a k beta review ve Spotr Beta, schéma beze změny. Předtím **Spotr 1.0.1 na `main`**: oprava úpravy street knowledge, větší vybraný pin, typ vrstvy v importu, galerie si pamatuje, kde jsi skončil, fotky z místa spotu na kartě. Čeká na TestFlight build (jiná session). Schéma beze změny. Tag `v1.0` = build 37 pro App Store. Předtím **Spotr 1.0 připravený pro App Store**: build 37 (verze 1.0) v TestFlightu, ve Spotr Beta k beta review a připojený k verzi 1.0 v App Store Connect, texty, screenshoty, věk, cena a země vyplněné přes API, nic neodesláno. Na řadě Krystof: test na telefonu, role Moderator, App Privacy, kontakt, Submit for Review, checklist v [app-store.md](app-store.md#vydání-10-krystof-klikne). Schéma beze změny. Předtím build 36 v TestFlightu a k beta review ve Spotr Beta: rychlejší mapa s tisíci spotů a bubliny hned po startu, schéma beze změny. Předtím výkon mapy s tisíci spotů a bubliny hned po startu, do dalšího buildu, schéma beze změny. Předtím build 35 v TestFlightu a k beta review ve Spotr Beta: žebříček se po hromadném nahrání obnovuje sám, schéma beze změny. Předtím žebříček po hromadném nahrání: body, level a pořadí se přepočítají samy během nahrávání, otevřený žebříček se obnoví sám, nahoře Nahrává se, zbývá N, do dalšího buildu, schéma beze změny. Předtím build 34 v TestFlightu a k beta review ve Spotr Beta: oslava moderátora jde odkliknout, nová ikonka podání rukou, schéma beze změny. Předtím oslava moderátora: jde odkliknout (ťuknutí propadala do mapy) a nová ikonka Microsoft Fluent Emoji Handshake (MIT) bez kruhu, licence v O appce, do buildu 34, schéma beze změny. Předtím build 33 v TestFlightu a k beta review ve Spotr Beta: FIX Vídeň, nenahrané spoty napřed a dokončení po zavření, počet v Menu > Účet, spolehlivější stahování dlaždic s diagnostikou, fotky z importu nejsou sporné, schéma beze změny. Předtím FIX Vídeň, příčina z produkčních dat: autorových 490 spotů se nenahrálo (starý build, přerušované nahrávání), Krystof vidí správně. Autor potřebuje build 32+. Do dalšího buildu: nenahrané napřed, nahrávání doběhne i po zavření, počet v Menu > Účet, fotky z importu nejsou sporné, dlaždice se nezaseknou, diagnostika stažení. Do dalšího buildu (po 32), schéma beze změny. Předtím build 32 v TestFlightu a k beta review ve Spotr Beta: FIX Vídeň, hromadné zveřejnění se nepřerušuje, schéma beze změny. Předtím FIX Vídeň: hromadné zveřejnění se už nepřerušuje, autor si veřejné spoty při spuštění sám zkontroluje a chybějící nahraje znovu, hláška Zveřejňuje se, do dalšího buildu, schéma beze změny. Příčina bez dat z produkce nepotvrzená, viz Otevřené: Vídeň. Předtím build 31 v TestFlightu a k beta review ve Spotr Beta: oslava moderátora, schéma beze změny. Předtím oslava moderátora: okno s animovaným podáním rukou, když jezdec poprvé získá Moderaci, tlačítko rovnou do Moderace, do dalšího buildu, schéma beze změny. Předtím build 30 v TestFlightu a k beta review ve Spotr Beta: pozvánka do crew přes stránku, fotky v Upravit s filtrem a pořadím, moderace od LVL 21, nová vs. zobrazená upozornění, schéma ReviewVote v produkci. Předtím moderace od LVL 21: level jen z veřejných dat, hlasy ReviewVote a rozhodnutí po 48 h, připomínky moderátorům, nová vs. zobrazená upozornění, do dalšího buildu, **schéma: nový typ ReviewVote a index PublicRating.authorID v Development, před dalším buildem Deploy Schema Changes**. Předtím fotky v Upravit: filtr fotek i při přidání fotky v Upravit s otázkou Odebrat / Jen pro mě, kresba a malba jako nový důvod, pořadí fotek podržením prstu v Upravit i při přidání, do dalšího buildu, schéma beze změny. Předtím pozvánka do crew přímo do appky: odkaz na stránku Spotru na GitHub Pages s tlačítkem Otevřít ve Spotru, okno Jsi členem crew, do dalšího buildu, schéma beze změny. Předtím build 29 v TestFlightu a k beta review ve Spotr Beta: oprava pádu na žebříčku, schéma beze změny. Předtím oprava pádu buildu 28 na žebříčku: zveřejňování spotů už nečte smazaný spot, do buildu 29, schéma beze změny. Předtím build 28 v TestFlightu a k beta review ve Spotr Beta: zveřejnit hotové spoty z importu, schéma beze změny. Předtím zveřejnit hotové spoty z importu: jednou nabídka po importu a u starých importů, tlačítko v Moje importy, Uložit bez změny nic nezveřejní, do dalšího buildu, schéma beze změny. Předtím build 27 v TestFlightu a k beta review ve Spotr Beta: fotky z importu se počítají jako fotka spotu, schéma beze změny. Předtím FIX z buildu 26: fotky z importované mapy se počítají jako fotka spotu, spot z importu jde zveřejnit, sám se nezveřejní, do buildu 27, schéma beze změny. Předtím build 26 v TestFlightu: skateparky a pumptracky, Posunout pin v Upravit, nová ikona, schéma parkInfo v produkci. Předtím skateparky a pumptracky: hlavní kategorie, filtr, Je to …? z Apple Map a OSM, nové pole parkInfo v Development, čeká na Deploy Schema Changes, do buildu 26. Předtím FIX z buildu 25: v Upravit jde posunout pin u každého mého spotu, i z importu, zveřejněný se propíše do komunity, do buildu 26, schéma beze změny. Předtím build 25 v TestFlightu: hledání na mapě, výšková mapa bez blikání a rychlejší, 3D jen gestem, schéma beze změny. Předtím hledání na mapě: lupa vlevo od zvonku, jen adresy, ulice, města a čtvrti bez firem, zoom podle druhu místa, do dalšího buildu, schéma beze změny. Předtím 3D jen gestem, bez položky v nabídce mapy, skoro plochá mapa se dosklopí, a oprava výškové mapy z buildu 24: bez blikání, rychlejší dlaždice, bez bílých čtverců, do dalšího buildu, schéma beze změny. Předtím build 24 v TestFlightu: výšková mapa a 3D, nabídka mapy Mapa / Satelit / Výšky a 3D pohled, schéma beze změny. Předtím build 23 v TestFlightu: filtr matně zaškrtnutý, překlad cizích spotů v telefonu a přes Google Překladač, Jazyk přímo ve Spotru, schéma beze změny. Předtím Jazyk v menu: výběr přímo ve Spotru místo odkazu do Nastavení iPhonu, které iOS otevíralo na jiné stránce, do dalšího buildu, schéma beze změny. Předtím překlad cizích spotů přes Apple Translation v telefonu, čeština a další jazyky, které Apple neumí, přes Google Překladač na ťuknutí, do dalšího buildu, schéma beze změny. Předtím filtr: typy a Zdroj ve výchozím stavu matně zaškrtnuté, vybrané modře, logika beze změny, do dalšího buildu, schéma beze změny. Předtím build 22 v TestFlightu: Zveřejnit pro komunitu dole v Upravit, Smazat import úplně, schéma beze změny. Předtím Smazat import v Moje importy maže import úplně, kromě zveřejněných spotů, aby šel nahrát znovu načisto, do dalšího buildu, schéma beze změny. Předtím Zveřejnit pro komunitu přesunuté z karty dolů do Upravit, šedé dokud chybí povinné, pak zelené, do dalšího buildu, schéma beze změny. Předtím build 21 v TestFlightu: párování spotů z importu s fotkami z galerie podle polohy, nové oprávnění ke galerii, schéma beze změny. Předtím build 20 v TestFlightu: filtr s Veřejné a Soukromé, Moje importy, rozmazané obličeje i u mého zveřejněného spotu a přenahrání starých fotek, legenda ve třech podobách, zelený Random jib. Schéma beze změny. Předtím legenda na mapě ve třech podobách a Random jib světle zelený, do dalšího buildu, schéma beze změny. Předtím přehlednější filtr s Veřejné a Soukromé a nová stránka Moje importy v menu, do dalšího buildu, schéma beze změny. Předtím rozmazané obličeje i u mého zveřejněného spotu a jednorázové přenahrání starých veřejných fotek rozmazaně, do dalšího buildu, schéma beze změny. Předtím build 19 v TestFlightu s opravami po testu buildu 18: filtr fotek pozná uložené obrázky z appek a velký text, víc fotek najednou nepřepíše volbu u duplicit. Schéma beze změny. Předtím build 18 v TestFlightu: zoom mapy, duplicity bez okna přes okno, oslava levelu, filtr fotek s kontrolou hned, interiérem, lidmi a rozmazáním obličejů, moderace nových spotů jako Tinder. Schéma moderace v produkci. Rozpoznávání fotek ověřené jen na Macu, na telefonu poprvé. Předtím filtr fotek: byt a kancelář zevnitř, lidi jako hlavní obsah, kontrola hned po výběru fotky, rozmazání obličejů ve veřejné verzi, sporné fotky pro moderaci, do dalšího buildu. Předtím moderace nových spotů jako Tinder: fronta ke schválení, swipe obrazovka pro moderátory, schéma v Development, čeká na Deploy Schema Changes, do dalšího buildu. Předtím zoom na mapě po testu buildu 17: shluky jen z dálky, blíž tečky a ikonky podle místa na obrazovce, do dalšího buildu. Předtím oslava nového levelu: kolečko s XP se doplní, jemné confetti, proužek levelu se doplní, do dalšího buildu. Předtím duplicity bez okna přes okno: napřed kontrola shody, pak přidávací okno, do dalšího buildu. Předtím build 17 v TestFlightu: duplicitní spoty při přidání (Není to tenhle spot?), Nesdílet veřejně na konci formuláře, mapa v polozoomu s ikonkami Nové a Top. Schéma beze změny. Předtím build 16 v TestFlightu: tip na polohu, blokování a žebříček, klávesnice a limity, pořadí polí. Předtím nové pořadí polí u spotu, povinná jen fotka, název a typ, street knowledge už při přidání, do dalšího buildu. Předtím schování klávesnice, Enter bez nového řádku a limity znaků ve všech polích, do dalšího buildu. Předtím blokování neovlivní žebříček, Zablokovat jen při nahlášení, do dalšího buildu. Předtím tip Zapni polohu u fotek jednodušeji, do dalšího buildu. Předtím nahlašování s důvody a moderace s víc moderátory, street knowledge veřejně, v buildu 15, schéma v produkci. Předtím spoty veřejně jako výchozí, povinné údaje a rozpracované spoty, do buildu 15. Předtím filtr fotek pro komunitu, Ověřeno na místě a návod Zapni polohu u fotek, build 14, čeká na Deploy Schema Changes. Předtím centrum upozornění se zvonkem, místo v žebříčku, menu se Žebříčkem, build 13, čeká na Deploy Schema Changes. Předtím kontinenty místo světadílů a obrázek crew (taky v buildu 13). Předtím nové ikonky sportů a jezdci ve vzduchu, build 12. Předtím level a body zpátky nahoře, Úspěchy s úrovněmi, Cestovatel podle zemí a světadílů, profilovka, build 11, čeká na Deploy Schema Changes. Předtím odznaky jako skilltree bez retention a legenda barev, build 10. Předtím inbox z buildu 7 a 8: vlastní ikonky sportů, onboarding bez Přeskočit, hravé menu s profilem, jen světlý vzhled, level podle pravidelnosti, 18 odznaků s oslavou, build 9. Předtím inbox z buildu 5: hromadně do seznamu, první spuštění se sporty, nejlepší doba jako bublinky, street knowledge, build 7 v TestFlightu, čeká na Deploy Schema Changes. Předtím: fáze 3 Komunita: kroky 3.1 až 3.6 v kódu a v simulátoru, 3.7 checklist App Store. Schéma je v produkci, na řadě test komunity s kamarády přes TestFlight build 6 a role moderátora pro Krystofa. Fáze 2 Crew je hotová, test crew běží). Tady je vždy aktuální stav a otevřené úkoly. Hotové věci jdou do [changelog.md](changelog.md).

## Stav
- [x] Workspace založený: repo, `CLAUDE.md`, `docs/`, složky `assets/`, `backups/`, `inbox/` (2026-11-29)
- [x] Zadání od Krystofa a research, návrh postupu v [navrh.md](navrh.md) (2026-11-29)
- [x] Ikonky verze 1 od Clauda: 10 typů ve 4 barvách + náhled mapy podle přiblížení v `design/` (2026-11-29)
- [x] Ikonky verze 3: siluety podle Krystofovy skici na jedné mřížce, se zemí a čárkovanou dráhou skoku u gapu, skica v `SPOTR/assets/skici/` (2026-11-29)
- [x] Směr schválen: Apple Maps + CloudKit, napřed iPhone (2026-11-29)
- [ ] **Fáze 1 "Moje mapa" běží** (od 2026-11-29), hotové kroky 1.1 až 1.5 a úpravy z prvního testu na telefonu. Spotr 0.1 (build 4) je v TestFlightu, zbývá test na telefonu (Krystof).
- [x] Testovací data (2026-11-29): Krystofova Google My Maps mapa, odkaz je v soukromém `SPOTR/inbox/inbox.md` (mimo git). Nic dalšího nepřijde, BCN mapa nebude.

## Audit 2026-12-23: další nálezy, neschválené
Z auditu buildu 48. Opravy schválené Krystofem jdou do 1.2.1 (viz [changelog](changelog.md)), tyhle zatím ne. Nestavět, dokud o to Krystof nepožádá.

Moderace
- [ ] Spot odmítnutý moderátorem, pak opravený a schválený hlasy, by měl být zase vidět (starší odmítnutí nemá platit).
- [ ] Smazané údaje o parku a zrušené Ověřeno na místě se mají smazat i ve veřejné databázi.
- [ ] Hlas, u kterého se kvůli síti nepodařilo ověřit level, nemá rozhodovat jako neplatný, ale počkat.
- [ ] Spot čekající na schválení nemá po nové instalaci appky ztratit svůj stav.
- [ ] Poslední rozhodnutí v moderaci se má zapsat hned, ne až při zavření obrazovky.
- [ ] Street knowledge smazané bez signálu se nemá vrátit.
- [ ] Moderace má při chybě načtení ukázat chybu, ne "nic nečeká".
- [ ] Upozornění na přijatou úpravu se nemá ztratit, když se napřed otevře karta spotu.

iCloud a crew
- [ ] Cizí veřejné spoty v mých seznamech se mají na novém telefonu dotáhnout.
- [ ] Záznam, který iCloud odmítne, se má zkusit znovu a appka nemá hlásit Zálohováno.
- [ ] Smazání crew bez signálu má napřed proběhnout na serveru, aby crew nezůstala ostatním.
- [ ] První spuštění se slabým signálem nemá nechat synchronizaci vypnutou do restartu.
- [ ] Přesun spotu do crew ho nemá vyhodit ze soukromých seznamů na druhém telefonu.
- [ ] Úprava bez signálu na druhém telefonu nemá zrušit zveřejnění spotu.
- [ ] Přezdívka zadaná na novém telefonu před stažením profilu nemá smazat profilovku.
- [ ] Když selže čtení databáze v telefonu, appka nemá nic mazat.

Přidávání a import
- [ ] Odkaz, sdílení nebo ťuk na upozornění nemá bez dotazu zavřít rozdělanou úpravu.
- [ ] Otevřený soubor s mapou nemá zahodit rozdělané přidání spotu.
- [ ] Fotky, které se nepodařilo načíst (jen v iCloudu, slabý signál), mají dát vědět, že chybí.
- [ ] Fotky poslané k cizímu spotu mají hlásit, když se část nenahrála.
- [ ] Sdílet > Spotr víckrát po sobě nemá zahodit starší sdílení.
- [ ] Import má hlásit, když seznam utne, soubor je poškozený nebo má jiný oddělovač.
- [ ] Fajfka u zmenšeného panelu přidání má fungovat i bez typu a počkat na načtení fotek.
- [ ] Fronta fotek bez polohy se nemá zaseknout po zrušení výběru.
- [ ] Formulář přidání nemá poskakovat, když se při psaní schová a vrátí pruh fotek.
- [ ] K rozhodnutí (Krystof, z kontroly buildu 49): místo z importu vedle cizího veřejného spotu je od buildu 49 můj nový spot (neslučuje se do cizího). Nabídka Zveřejnit N hotových spotů z něj pak může bez otázky udělat veřejnou duplicitu cizího spotu. Možnosti: v nabídce takové spoty vynechat, nebo se u nich zeptat (Není to tenhle spot?).
- [ ] Z kontroly buildu 50 (G): fotka bez veřejné kopie se vynechá po 3 pokusech (`PublicCopyFailures`), jenže pokusy se počítají bez ohledu na čas a vynechanou fotku už appka nikdy nezkusí. Kolo zveřejňování spouští i každé uložení (po 1,5 s), takže tři pokusy můžou proběhnout za pár sekund. Dočasná chyba (plný telefon, video se ještě stahuje z iCloudu) pak fotku vynechá natrvalo. Oprava později: nejvýš jeden započítaný pokus za 30 s a v `publish()` počítadlo fotek spotu vynulovat.

## Verze 1.2: vycentrování a swipe mezi spoty (2026-12-13, větev `v1.2`)
- [x] CHANGE z inboxu: po otevření spotu pin doprostřed volné mapy nad kartou, jen posun bez zoomu (`MapCentering`, `MapSelection.center`)
- [x] FEATURE z inboxu: swipe mezi spoty na kartě, pořadí od původního spotu podle vzdálenosti, swipe po fotce listuje fotky (u víc fotek), nápověda jednou (`SpotSwipeRules.swift`, `SpotSwipe.swift`)
- [x] Unit testy `MapCenteringTests`, `SpotSwipeTests`, simulátor a dočasný UI test se skutečnými tahy, schéma CloudKitu beze změny
- [x] TestFlight build 44 (verze 1.2): `MARKETING_VERSION` 1.2, nahraný 2026-12-13 kolem 10:07, přes API klíč, z 35793e4, ve Spotr Beta, beta review odeslaná, What to Test anglicky i česky. Co testovat v [app-store.md](app-store.md#co-testovat-build-44-verze-12). Verze 1.2 v App Store Connect (pro vydání) zatím není.
- [ ] Na telefonu: vycentrování (malá i vytažená karta, s filtrem a bez), swipe přes název a přes fotku, spot s jednou a s víc fotkami, scroll karty nahoru a dolů, nápověda při prvním otevření
- [x] FIX z auditu (2026-12-23): import nesloučí místo do cizího veřejného spotu (`DuplicateFinder.mergePool`), Upravit nesmaže fotky, které přibyly během úpravy (`EditorPhotoRule.savedPhotos`), víc spotů najednou bez hlášky o rozpracovaných spotech. Testy, schéma beze změny, do dalšího buildu.
- [x] FIX od testera buildu 44 (2026-12-17): přebití filtru fotek, volba Je to spot, poslat ke schválení (přidání, víc spotů, Upravit, karta, cizí spot), přebitá fotka jde jako sporná k moderátorovi, u schváleného spotu až po schválení, karta Fotka ke kontrole pro roli Moderator (`PhotoOverrule.swift`, `PhotoCheckSync.swift`, testy `PhotoOverruleTests`), schéma CloudKitu beze změny. Do dalšího buildu.
- [x] FIX od testera buildu 44 (2026-12-17): mazání fotek v Upravit. V simulátoru se chyba nezopakovala (UI test: křížek, Uložit, znovu otevřít, i zveřejněný spot). Nalezená příčina v kódu: iCloud vracel smazanou fotku ze starší verze spotu (`DeletedPhotos` v `SyncRecords.swift`), křížek mimo podržení a větší (`ReorderableRow.onRemove`). Testy `DeletedPhotoTests`, nový UI test `SpotrUITests/EditPhotosUITests`. Schéma CloudKitu beze změny. Do dalšího buildu.
- [ ] Na telefonu s iCloudem: přidat fotku v Upravit, Uložit, hned znovu Upravit, smazat ji, Uložit, přepnout do jiné appky a zpět. Fotka se nesmí vrátit. Zeptat se testera na verzi iOS a jestli šlo o vlastní spot, nebo o jeho fotku u cizího spotu.
- [x] TestFlight build 45 (verze 1.2, 2026-12-17): z 5159cc5 (jen číslo buildu nad 22dafaa), přes API klíč, ve Spotr Beta, beta review odeslaná, What to Test anglicky i česky. Co testovat v [app-store.md](app-store.md#co-testovat-build-45-verze-12).
- [x] Verze 1.2 v App Store Connect (2026-12-17, přes API): založená, build 45, What's New en-GB, en-US a cs, poznámky pro Apple doplněné o přebití filtru, ruční vydání. Popis, screenshoty a ostatní metadata z 1.1. Nic neodesláno.
- [x] FEATURE od Krystofa (2026-12-18): tlačítko Moje poloha vpravo dole nad +, modrá tečka, druhým ťuknutím i směr pohledu (MapKit `userTrackingMode`), bez povolení vysvětlení s Otevřít Nastavení, poloha se nikam neukládá (`MyLocation.swift`, `MyLocationRules.swift`, testy `MyLocationTests`). Ověřeno v simulátoru: tečka, sledování, tečka nad pinem, vysvětlení bez povolení, otevřená karta sledování vypne. Neověřeno: směr pohledu a kužel (simulátor nemá kompas). Schéma CloudKitu beze změny. Do dalšího buildu (build 45 ho nemá).
- [ ] Na telefonu: Moje poloha venku, druhé ťuknutí (mapa se otáčí, kužel u tečky), posun prstem vypne sledování, otevřený spot, kompas při sledování se směrem, první otázka na polohu a odmítnutí.
- [x] FIX od testera (2026-12-19): 1 GB dat, sekání a nenačtené veřejné spoty. Kolo zveřejňování bez načítání celé databáze pro každý spot (`PublishRound.isUpToDate`, `publishedSpotList`), uložení mezipaměti komunity nespouští iCloud, zveřejňování ani města (`isSavingCache`), `merge` jen se změnami, úklid mezipaměti komunity po 30 dnech a nad 40 dlaždic (`CommunityCache.swift`, `CommunityCacheSync.swift`, testy `CommunityCacheTests`), Místo v tomto iPhonu a Vyčistit mezipaměť komunity v Účtu. Ověřeno v simulátoru (`-demoManySpots 5000 -demoCacheFill 1000`: 1,8 GB na 200 MB, zůstaly spoty v seznamu; kolo zveřejňování 750 spotů z asi 2 min na jedno načtení). Neověřeno: skutečný iCloud (simulátor bez podpisu nemá veřejnou databázi), proč u testera chybí veřejné spoty (bez jeho dat nejde říct, jestli čekají na schválení). Schéma beze změny. Do dalšího buildu.
- [ ] Zeptat se testera s 1 GB (po buildu s opravou): screenshot Menu > Účet (Místo v tomto iPhonu a řádek Poslední stažení mapy s čísly), verze iOS, kolik má spotů a kolik zveřejněných, import velké mapy s fotkami, iCloud zapnutý, od kdy se to děje, a které veřejné spoty nevidí (u Krystofa vidět jsou?).
- [x] Krystof: verze 1.2 s buildem 45 odeslaná ke kontrole 2026-12-19, Apple ji schválil (Pending Developer Release, ověřeno přes API 2026-12-20).
- [x] TestFlight build 46 (verze 1.2, 2026-12-20): z 20dbbf3 (jen číslo buildu nad 8093d24), přes API klíč, VALID, ve Spotr Beta, beta review schválená, What to Test anglicky i česky. Co testovat v [app-store.md](app-store.md#co-testovat-build-46-verze-12). Do verze 1.2 v App Store Connect připojený není (schválená verze build vyměnit nedovolí), What's New a poznámky pro Apple připravené v docs.
- [x] Krystof (2026-12-20): volba B. 1.2 vychází s buildem 45, novinky z buildu 46 jako 1.2.1.
- [x] Verze 1.2.1, build 47 (2026-12-20): `MARKETING_VERSION = 1.2.1`, `CURRENT_PROJECT_VERSION = 47` (afa25cf, CI zelené), kód buildu 46, přes API klíč, VALID, ve Spotr Beta, beta review odeslaná, What to Test anglicky i česky.
- [x] CHANGE od Krystofa (2026-12-22): skateparky a pumptracky přidané v appce s vlastní fotkou se počítají do celé kategorie Cestovatel (`TravelStats.spots`, `BadgeStats.travelSpots`), import ne, street odznaky a body beze změny. Test `BadgeTests.testParkWithPhotoCountsForTravelButNotStreetBadges`, schéma beze změny. Do dalšího buildu.
- [ ] Na telefonu (kamarád se skateparkem v Maroku): po aktualizaci a spuštění se ukáže Za hranicemi a v Úspěších Afrika, bez další akce.
- [x] FIX z inboxu (2026-12-22): veřejné spoty jezdce v Brně a skatepark v Maroku se v appce neukazovaly, web je ukazoval. Příčina: spoty komunity se stahovaly jen pro výřez do 16 dlaždic (asi 35 km), z dálky vůbec, a jezdec to nepoznal. Teď `TilePlan`: zblízka až 400 dlaždic po dávkách 100, z dálky hrubší oblasti (`geohash BEGINSWITH`, nejvýš 48 dotazů), napřed střed, 3 najednou, mezipaměť 500 oblastí a co je vidět se nemaže, štítek Načítám spoty komunity… a chyba se Zkusit znovu nahoře pod lištou, hláška Přibliž mapu pryč (2dfc945, CI zelené). Testy `TilePlanTests`, ověřeno v simulátoru proti Production: celá ČR, Evropa (i Maroko), přes odkaz, `-demoManySpots 5000 -perfLog`.
- [x] Build 48 (verze 1.2.1, 2026-12-22): oprava výš a parky v Cestovateli, `CURRENT_PROJECT_VERSION = 48` (f90005d), přes API klíč, ve Spotr Beta, zpracovaný (VALID), beta review odeslaná (WAITING_FOR_REVIEW), What to Test anglicky i česky.
- [x] FIX z auditu (2026-12-23, druhá session): fotky cizího spotu hned po startu (`PhotoFetchRule`, ověřeno v simulátoru proti Production), neúspěšné stažení fotky se zkusí znovu (`PhotoFetchMemory`), kolo zveřejňování se po chybě samo zopakuje a karta píše Čeká na nahrání (`PublishRetry`), crew spot kamaráda se nenahrává ani nemaže (`PublishOwner`), nový spot se rozhodne až po nahrání všech fotek (`PublishReview`), pojistka bez pole review jen při chybě schématu (`SchemaFallback`). Vše v `PublishRules.swift`, testy `PublishRulesTests`, schéma beze změny.
- [x] Build 49 (verze 1.2.1, 2026-12-23): všechny opravy z auditu, `CURRENT_PROJECT_VERSION = 49` (ff957ca), přes API klíč, ve Spotr Beta, zpracovaný (VALID), beta review odeslaná (WAITING_FOR_REVIEW), What to Test anglicky i česky, CI zelené (51372895985 napoprvé bez volného Macu na GitHubu, po rerunu 669 testů).
- [x] FIX z kontroly auditu (2026-12-24, díry A až E): `PublishControl` (crew spot zveřejní a zruší jen autor), `PublishReview.needsServerCheck` (neznámý nenahraný spot přes moderaci), `PhotoFetchMemory.nextRetry` (další pokusy o stažení, dokud něco čeká), `PublicCopyFailures` a `PublishReview.noPhoto` (fotka bez veřejné kopie po 3 pokusech vynechaná, spot bez fotky nejde ven, na kartě vidět), `PhotoCheckRoute` (kolo ví o chybě přebité fotky), `SchemaFallback` jen `invalidArguments`. Testy `PublishRulesTests` (ověřené i na Macu, simulátory se zasekávaly), schéma beze změny. F jen zapsané v auditu výš.
- [x] Build 50 (verze 1.2.1, 2026-12-24): Krystof schválil "50 ano", `CURRENT_PROJECT_VERSION = 50` (fe6b511, nahraný z 165f5ca), přes API klíč, zpracovaný (VALID), What to Test anglicky i česky, ve Spotr Beta, beta review odeslaná (WAITING_FOR_REVIEW), CI zelené na 165f5ca (51482239173, napoprvé 40 min bez volného Macu na GitHubu, po rerunu 679 testů bez chyby).
- [ ] Na telefonu (build 50) se dvěma účty v crew: u kamarádova spotu v Upravit není Zveřejnit pro komunitu a na kartě jeho zveřejněného spotu není Stop. Můj nový spot s poškozeným videem: po pár minutách v appce karta napíše, že spot nešel ven.
- [ ] Na telefonu (build 49): karta cizího spotu hned po spuštění má fotky, po letadlovém režimu se šedé fotky samy načtou. Zveřejnit spot v letadlovém režimu: karta Čeká na nahrání, po zapnutí sítě a návratu do appky zmizí. Se dvěma účty v crew: veřejný spot kamaráda se u mě nepočítá v Účtu mezi nenahranými.
- [ ] Na telefonu (build 48): oddálit na celou ČR a Evropu, spoty z Brna a skatepark v Maroku se ukážou bez přibližování, nahoře štítek Načítám spoty komunity…, v letadlovém režimu štítek s chybou a Zkusit znovu, mapa se nesekne.
- [ ] Verze 1.2.1 v App Store Connect: API založení odmítlo, dokud je 1.2 Pending Developer Release. Texty (What's New cs, en-GB, en-US a poznámky pro Apple) připravené v [app-store.md](app-store.md#texty-121-pro-app-store-connect).
- [ ] **Krystof:** Release This Version u 1.2 (build 45), napsat "1.2 je venku".
- [ ] Po vydání 1.2: Claude spojí `v1.2` do `main`, založí verzi 1.2.1 (ruční vydání), připojí build 50, uloží texty a přečte je zpátky.
- [ ] **Krystof:** test buildu 50, u 1.2.1 Add for Review, Submit, po schválení Release. Checklist [Vydání 1.2.1](app-store.md#vydání-121-krystof-klikne).
- Nápad (nestavět bez pokynu): smazat moji fotku přidanou k cizímu spotu (teď nejde, cizí spot nemá Upravit). Možná tohle tester myslel "vlastními fotkami".
- [ ] Na telefonu dvěma účty: přebít fotku u nového spotu (čeká na schválení), u už schváleného spotu (druhý účet ji nevidí, dokud ji role Moderator neschválí, pak ano) a u cizího spotu, zamítnutí (fotka zůstane jen autorovi, přijde upozornění)
- [ ] **FEATURE Navrhnout úpravu cizího spotu** (od testera buildu 44, Krystof 2026-12-18 do 1.2). Rozhodnutí v [decisions.md](decisions.md), kdo rozhoduje po 7 dnech potvrzeno (LVL 21+ hlasují, role hned).
  - [x] Krok 1 (2026-12-18): čistá logika `Spotr/Community/EditSuggestion.swift` (`EditChanges`, `EditDiff`, `EditApplyRule`, `EditLimits`, `EditVote`, `EditDecision`), body `PublicPoints.acceptedEdit` a `PublicActivity.acceptedEdits`, `TextKind.editComment`, testy `EditSuggestionTests`, nový typ `EditSuggestion` v `Config/CloudKitSchema.ckdb` a v Development.
  - [x] Krok 2 (2026-12-18): poslání z karty cizího spotu ("Navrhnout úpravu" nad Nahlásit, `SuggestEditSheet` s posunem pinu do 150 m, zápis `EditSuggestion`, "Tvůj návrh čeká na autora" se Stáhnout), funkce pro kroky 3 a 4 v `EditSuggestionSync.swift`, Debug argumenty, překlady, testy `EditSuggestionSendTests`. Ověřeno v simulátoru česky (karta, formulář, posun pinu, čekající stav), skutečný zápis do veřejné databáze zatím ne (simulátor bez iCloudu, v Production typ ještě není).
  - [x] Krok 3 (2026-12-18): autor spotu. Upozornění Návrh úpravy (push `edits-for-my-spots`, jde vypnout), řádek Návrh úpravy od … na kartě mého spotu, náhled `EditReviewView` (stará hodnota přeškrtnutá, nová zeleně, typ s ikonkou, poloha mapkou s posunem, komentář), Přijmout (změní můj spot a nahraje ho) a Odmítnout se Zároveň zablokovat jezdce, zapékání návrhů schválených moderací do mého spotu s upozorněním Komunita upravila tvůj spot, navrhovateli Tvůj návrh úpravy prošel / neprošel (push `edit-decisions-for-me` z rozhodnutí role). Testy `EditOwnerTests`, schéma beze změny. Ověřeno v simulátoru česky (náhled s polohou, přijetí změní název spotu, odmítnutí s blokací, upozornění, řádky na kartě). Neověřeno: skutečný iCloud (hlasy, push, zapékání podle skutečného rozhodnutí moderace), v Production typ ještě není.
  - [x] Krok 4 (2026-12-18): moderace a body. Karta Návrh úpravy v Moderaci po 7 dnech bez autora (`EditModeration.swift`), role Moderator schválí (`Moderation` + přepis `PublicSpot` jen polí s "from") nebo zamítne, návrh schválený hlasy jen Zapíše, LVL 21+ hlasuje, počet na kartě Moderace, upozornění Návrh úpravy ke kontrole, body za přijaté návrhy v `riderRecords`. Opravená rizika z kroku 3 (poloha v `checkPublishedSpots`, navrhovatel a hlasy LVL 21+). Vratký `EditPhotosUITests` odolnější. Testy `EditModerationTests`, schéma beze změny. Ověřeno v simulátoru česky (karta pro roli i Schváleno hlasy, karta pro LVL 21+ s hlasy a důvodem, počet na kartě Moderace, pravidlo bodů v Úspěších). Neověřeno: skutečný iCloud (zápis role do `PublicSpot`, hlasy, body z veřejné databáze), v Production typ ještě není.
  - [x] Krystof: Deploy Schema Changes do Production (nový typ `EditSuggestion`), ověřeno `cktool export-schema` 2026-12-20, build 46 je první build s touhle funkcí. Postup v [app-store.md](app-store.md#verze-12-schéma-navrhnout-úpravu).
  - [ ] **Test na telefonu dvěma iCloud účty** (A = autor spotu, B = navrhovatel; po Deploy schématu a s buildem z `v1.2`):
    1. A zveřejní spot. B ho najde na mapě, na kartě Navrhnout úpravu, změní název a posune pin o pár metrů, připíše proč, Odeslat. Na kartě B je Tvůj návrh čeká na autora. Zkus i Stáhnout a poslat znovu.
    2. A dostane upozornění Návrh úpravy (push i zvonek), ťukne, otevře se karta a náhled. Přijmout: spot se změní u A a po chvíli i u B (a na webu). B dostane Tvůj návrh úpravy prošel a body v Úspěších (+2).
    3. Druhý návrh od B: A dá Odmítnout (zkus i Zároveň zablokovat jezdce). B dostane Tvůj návrh úpravy neprošel, spot zůstane.
    4. Moderace (jen když jde počkat nebo s třetím účtem): návrh, na který A 7 dní nereaguje, se ukáže roli Moderator (Krystof) v Moderaci jako Návrh úpravy. Schválit: spot se změní všem hned. A pak otevře appku: upozornění Komunita upravila tvůj spot, pin zůstane na nové poloze (neskočí zpátky). Zamítnout: B dostane upozornění.
    5. Bez Deploy schématu: Odeslat má skončit hláškou Navrhování úprav ještě není připravené, nic jiného se nerozbije.

## Web 1.0 (od 2026-12-13)
Zadání od Krystofa (2026-12-13): webová verze jen na prohlížení mapy, s odkazem na appku Spotr, kde jde přispívat. Termín úterý 2026-12-15 večer. Řídí master session "Web / 1.0 / Web verze", práci dělají očíslované sessions "Web / 1.0 / NN / popis".

- Adresa: `krechkry.github.io/spotr/map`, statické soubory ve `web/`, nasazuje `.github/workflows/pages.yml` při změně ve `web/` na `main` (merge do `main` = hned živě, před mergem screenshoty a Krystofovo "jo").
- Data: veřejná databáze CloudKitu jen pro čtení (CloudKit Web Services nebo CloudKit JS), dotaz po dlaždicích geohashe se 4 znaky jako iOS (`Geohash` v `Spotr/Community/CommunityModel.swift`, typ záznamu `PublicSpot`). Potřebuje API token z CloudKit Console (jen čtení, povolená adresa `krechkry.github.io`). Před commitem tokenu do veřejného repa se zeptat Krystofa.
- Mapa: MapLibre GL JS s podkladem OpenStreetMap z OpenFreeMap, zdarma, bez klíčů, s atribucí OSM. Apple MapKit JS ne (potřebuje podepsaný token).
- Soukromí: žádná analytika, cookies ani sledování. Web ukáže jen to, co appka u veřejného spotu (anonymní zůstanou anonymní). Web nic nezapisuje.

- [x] 01 Mapa veřejných spotů (2026-12-13, větev `web-map`, zatím ne na `main`): `web/map.html`, `map.js`, `map-data.js`, `map-config.js`, ikonky `web/pins/`, MapLibre ve `web/vendor/`. Shluky, tečky a ikonky, filtr, karta, sdílení `spot?<kód>`, App Store, cs a en, odkaz z `index.html`. Ověřeno s `?demo` (asi 3500 spotů) na širokém i úzkém okně, dotazy ověřené proti Development databázi. Postavila to master session, protože přes Remote Control nešlo založit session 01.
- [x] API token pro Production "Spotr Web" (2026-12-13, jen z `krechkry.github.io`, konzole při vytvoření hlásila chybu, ale token funguje). Krystof odsouhlasil token v gitu (`web/map-config.js`).
- [x] Ověřeno se skutečnými daty (2026-12-13): 1508 veřejných spotů, fotky z iCloudu, celá ČR z dálky, Praha, Vídeň, mobil. Krystof řekl "jo", `web-map` spojená s `main`, živě.
- [x] 02 Úpravy z inboxu (2026-12-13, živě, 22b30c1): hledání spotů a míst vlevo místo loga, Filtr vlevo nad okny, rovný křížek, tlačítka filtru přilepená dole, fotka na celou obrazovku celá se šipkami, Skate/bikepark jako appka 1.1.
- [x] 03 Satelit, výšky a 3D z inboxu (2026-12-14, živě od 2026-12-15, commit 51f05de): přepínač Mapa / Satelit / Výšky vpravo dole, satelit ČÚZK + basemap.at + Sentinel-2, výšky s legendou jako appka, 3D kolečkem myši pro Mapu i Satelit s terénem a budovami, kompas. Soubor `web/map-base.js`.
- [ ] Později: Google Play vedle App Storu, až bude Android (`googlePlayURL` v `web/map-config.js`, tlačítko se ukáže samo). Street knowledge na kartě. Spoty schválené hlasy moderátorů.

## Verze 1.1: krátký odkaz na spot a náhled v Messengeru (2026-12-12, větev `v1.1`)
- [x] Web (živě): `og:url` pryč ze `spot.html` a `crew.html`, stránka čte krátký odkaz, u neúplného odkazu poradí ťuknout na samotný odkaz ve zprávě
- [x] Appka: veřejný spot se sdílí jako `https://krechkry.github.io/spotr/spot?<22 znaků>`, starší odkazy fungují dál, odkaz bez údajů má vlastní hlášku (spot i pozvánka do crew)
- [x] Testy `SpotLinkTests`, `CrewInviteTests` a simulátor, schéma CloudKitu beze změny
- [x] TestFlight build 43 (verze 1.1): nahraný 2026-12-13 kolem 00:08, přes API klíč, z d8af75e, ve Spotr Beta, beta review schválená týž den, What to Test anglicky i česky
- [x] Build 43 připojený k verzi 1.1 v App Store Connect místo 42, What's New a poznámky pro Apple upravené (2026-12-13): [Texty 1.1](app-store.md#texty-11-v-app-store-connect). Nic neodesláno.
- [ ] Na telefonu: náhled v Messengeru, co zkoušet v [app-store.md](app-store.md#co-testovat-build-43-verze-11). V simulátoru Messenger není, nic z toho není ověřené.
- Kratší odkaz už jen s vlastní doménou (platí se ročně), teď se neřeší.

## Verze 1.1: moderace po fotkách a Skate/bikepark (2026-12-12, větev `v1.1`)
- [x] TestFlight build 42 (verze 1.1): nahraný 2026-12-12 kolem 22:12, přes API klíč, z b3601d3, ve Spotr Beta, beta review schválená týž den, What to Test anglicky i česky.
- Build 41 tohle nemá. Schéma CloudKitu beze změny, **Deploy Schema Changes netřeba**. Rozhodnutí v [decisions.md](decisions.md), co testovat v [app-store.md](app-store.md#co-testovat-build-42-verze-11).
- [x] Swipe v moderaci jen listuje fotkami a videi, rozhodují tlačítka dole. Texty v menu a v okně oslavy moderátora bez swipu.
- [x] Moderace po fotkách: `PhotoReview`, `PhotoVote`, `PhotoVoteRule` a `RejectedPhotoRule` v `ReviewQueue.swift`, napojení v `ModerationReview.swift` a `PublicLevelSync.swift`, obrazovka `ModerationDeck.swift`, upozornění `photoRejected`.
- [x] Skate/bikepark: jeden typ `skatepark`, starý text `bikepark` se čte jako on (`SpotType.init(rawValue:)`), uložený filtr, import, hledání parku, stránka sdíleného spotu.
- Ověřeno: 498 unit testů zeleně, v simulátoru česky a anglicky přes Debug argumenty: část fotek zamítnutá, všechny zamítnuté, video, Zpět, spot s jednou fotkou, hlasující, nahlášení, prázdná a dokončená moderace, karta a upozornění autora, filtr, legenda, výběr typu, import, starý bikepark. Spotr má jen světlý vzhled, tmavý režim se ho netýká.
- [ ] **Na telefonu vyzkoušet (build 42):** swipe prstem mezi fotkami v moderaci (v simulátoru jen přes Debug argumenty, ne skutečným prstem) a zápis do skutečné veřejné databáze: zamítnout jednu fotku ze spotu a podívat se z druhého telefonu.
- [x] Build 42 připojený k verzi 1.1 v App Store Connect a What's New doplněné o fotku po fotce a Skate/bikepark (2026-12-12). Nic neodesláno.

## Otevřené: Vídeň (2026-12-06)
- Oprava příčiny je v buildu 33 (nahraný do TestFlightu 2026-12-07 kolem 08:11, přes API klíč, z 836ff3b, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-33). Schéma beze změny.
- Předchozí oprava je v buildu 32 (nahraný do TestFlightu 2026-12-06 kolem 20:36, přes API klíč, z b34f81d, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-32). Schéma beze změny.
- [x] Spoty z importu by čekaly na schválení (fotky z map bez údajů fotoaparátu = sporné), opraveno v buildu 33, viz decisions.md. Krystofův případ to ale nevysvětluje.
- [x] Příčina z produkčních dat (2026-12-06 večer): ve veřejné databázi je ve Vídni jen 12 spotů, Krystof vidí správně. Autorových 490 spotů je zveřejněných jen v jeho telefonu (build 29 nebo starší, nahrávání se přerušovalo). Autor: build 32+ a nechat Spotr chvíli otevřený. Viz decisions.md.
- [ ] Ověřit: po aktualizaci u autora se Vídeň naplní (kontrola `cktool query-records` PublicSpot, filtr `geohash == "u2ed"`, nebo Krystofova mapa).
- [x] Druhý kámoš autorovy spoty vidí, takže čekání na schválení Krystofův případ nevysvětluje. V buildu 33: spolehlivější stahování dlaždic a diagnostika v Menu > Účet. Krystof po buildu 33 přiblíží Vídeň a pošle screenshot Menu > Účet (poslední stažení mapy).
- [ ] Po buildu 33: autor jen spustí appku a nechá ji chvíli otevřenou (sama pustí čekající spoty a doplní veřejné). Krystof pak ve Vídni přiblíží mapu. Ukáže se jich víc?
- [ ] Kdyby ne: ukázat skutečné záznamy. Buď Krystof v Terminálu `xcrun cktool save-token --type user` (přihlášení Apple ID, jen čtení) a Claude je přečte, nebo CloudKit Console: CloudKit Database > `iCloud.cz.krechler.spotr` > **Production** > **Public Database** > Records > typ **PublicSpot** > filtr `geohash` = `u2ed` (střed Vídně) > Query. Kolik jich je a jaké mají `geohash`, `review`, `photoIDs`, `authorName`. Pro srovnání filtr `authorID` = id kámoše (najdeš u jeho záznamu PublicProfile).

## Fáze 1 "Moje mapa" po krocích
Každý krok zhruba na jednu session. Data jsou zatím jen v telefonu (SwiftData).

- [x] **1.1 Základ appky a mapa** (2026-11-29): Xcode projekt (SwiftUI, iOS 17+, iPhone), model spotu ve SwiftData, ukázkové spoty v Praze a Brně, ztlumená Apple mapa bez obchodů a restaurací, zobrazení podle přiblížení (shluky s barevným koláčem a počtem, tečky, ikonky), ťuk na pin otevře kartu s typem a popisem, CI build pro simulátor.
- [x] **1.2 Detail spotu** (2026-11-29): karta zespodu s fotkou nahoře (posouvání mezi fotkami), název, typy, popis, vyhazování, nejlepší doba, tlačítka Navigovat (Apple/Google Maps), Sdílet a Upravit, úprava a smazání spotu, víc typů u jednoho spotu. Fotky v telefonu jako soubory (1600 px + náhled 300 px, bez GPS), přidání přes systémový výběr fotek.
- [x] **1.3 Spot z fotky** (2026-11-29): tlačítko + vpravo dole (Z fotky / Pin na mapě), výběr fotky bez přístupu ke galerii, GPS z fotky, satelitní mapa s pinem uprostřed (posouvá se mapa), výběr typu, nepovinný název (návrh: typ + ulice) a popis, uložení. Bez GPS nebo bez fotky: mapa začne tam, kde byla hlavní mapa, hledání adresy, tlačítko Moje poloha. Share Extension "Sdílet > Spotr" z Galerie předá fotku appce a ta otevře stejné doladění pinu. Po uložení se mapa posune na nový spot a otevře se jeho karta.
- [x] **1.4 Import** (2026-11-29): + > Import mapy. Odkaz na Google My Maps (appka stáhne KMZ export i s fotkami), soubory KML, KMZ, GPX, GeoJSON, CSV, "Otevřít ve Spotr" ze Souborů. Kontrola před uložením: vrstvy a barvy na typy (nebo neimportovat), typ z názvu, duplicity do 25 m (sloučit / přeskočit), smazání ukázkových spotů. Fotky se stahují na pozadí. Zdroj importu u spotu. Seznam uložených míst z Google Map experimentálně. Unit testy a testy v CI.
- [x] **1.5 Filtry a příprava buildu** (2026-11-30): lišta filtru nahoře (kategorie na ťuk, "Jen moje"), celý filtr s typy, počty a zdroji, "Zobrazeno X z Y" se zrušením, pracovní ikona appky, ověřený build pro iPhone (s podpisem, bez registrace u Applu), postup a texty pro TestFlight v `docs/app-store.md`.
- [ ] **1.5b První TestFlight:** appka založená ("Spotr: Street Spots", hlavní jazyk English UK), Spotr 0.1 (build 2) nahraný a zpracovaný (2026-11-30). Čeká na Krystofa: interní skupina v TestFlightu, informace o testu, test na telefonu, pak externí beta. Celý checklist v [app-store.md](app-store.md#checklist-beta-první-testflight).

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
- **Seznam uložených míst z Google Map ověřený na skutečném seznamu** (2026-11-30, Krystofův sdílený seznam, 47 míst): načte se celý i se souřadnicemi. Připnuté špendlíky bez jména ("Umístěný špendlík" nebo jen souřadnice) dostanou název z poznámky, typ se pozná i z poznámky. Pořád je to neoficiální cesta, kterou může Google kdykoli zavřít.
- "Otevřít ve Spotr" ze Souborů a z jiných appek je nastavené (typy souborů v `Spotr/Info.plist`), v simulátoru ověřené jen přes testovací argument. Na telefonu vyzkoušet: v Souborech podržet KMZ / KML > Sdílet > Spotr.
- Na telefonu vyzkoušet (Krystof): + > Import mapy > vložit odkaz na tvou mapu > Importovat. Sedí typy? Co je špatně, napiš do inboxu (typ se dá opravit u spotu).
- Typ z názvu je odhad podle slov (anglicky i česky). Kdo pojmenuje spot jinak, dostane Random jib (dřív Ostatní), jde to změnit u spotu.
- Nápad do budoucna: "Sdílet > Spotr" i pro odkaz z Google Map (teď Sdílet bere jen fotky), hromadná změna typu po importu.

Poznámky z kroku 1.5:
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) na naimportované testovací mapě (416 spotů): čip Rail (118 z 416), přidání části kategorie Schody v celém filtru (212 z 416, žlutý okraj na čipu), "Zrušit filtr". 23 unit testů (6 nových na filtr) zeleně.
- Build pro iPhone prošel bez podpisu (Release) i s podpisem tvého týmu (Debug). Postup v `docs/app-store.md`.
- Ikona je pracovní (bílý pin s railem na modrém), finální art je otevřená otázka.

Drobnosti, které se vejdou do kroků podle místa: animace "doskočení" pinu, haptika, poloha uživatele na mapě (jen po povolení, nikam se neukládá), navigace.

## Fáze 2 "Crew" po krocích (od 2026-11-30)
Technika a důvody v [decisions.md](decisions.md) (2026-11-30, Fáze 2). Krátce: SwiftData v telefonu + vlastní synchronizace `CloudSync` nad Apple `CKSyncEngine`, každý crew seznam = vlastní zóna v iCloudu sdílená odkazem.

- [x] **2.1 iCloud synchronizace (kód)** (2026-11-30): spoty, fotky (zvlášť jako záznamy), seznamy, hodnocení a přezdívka do soukromé iCloud databáze, mezi zařízeními, stávající spoty se po zapnutí nahrají samy. Deníček otisků (`SyncLedger`) hledá změny po každém uložení. Stav v menu > Účet. Zapnuté od buildu 5 (viz 2.5).
- [x] **2.2 Seznamy** (2026-11-30): menu > Seznamy a crew (nový, přejmenovat, smazat, spoty v seznamu), karta spotu > Seznamy (zaškrtávání, nový seznam), seznam na mapě (kapsle nahoře, i v trychtýři), nový spot při vybraném seznamu patří do něj.
- [x] **2.3 Crew (kód)** (2026-11-30): Sdílet s crew = odkaz (CKShare na zónu seznamu, kdo má odkaz, může přidávat), přijetí odkazu otevře Spotr a seznam se objeví, "Přidal" u cizích spotů, členové, zrušení sdílení, odchod z crew, smazání crew seznamu. Přezdívka v menu > Účet.
- [x] **2.4 Hodnocení** (2026-11-30): 1 až 5 hvězd na člověka, průměr, počet a kdo jak hodnotil na kartě spotu.
- [x] **2.5 Zapnutí iCloudu** (2026-11-30): Xcode přihlášený, kontejner `iCloud.cz.krechler.spotr` a push zaregistrované, iCloud zapnutý, schéma `Config/CloudKitSchema.ckdb` nahrané do Development (`cktool import-schema`) a Krystof ho nasadil do Production (ověřeno, shodné). Build 5 v TestFlightu. Postup v [app-store.md](app-store.md#icloud-faze-2).
- [ ] **2.6 Test s kamarády přes TestFlight (build 5, na řadě):** 2026-12-01 první pokus: Sdílet s crew selhalo, v produkčním schématu chyběl typ `cloudkit.share`. Doplněný do Development a Krystof ho nasadil do Production (ověřeno 2026-12-01). Další pokus o sdílení na řadě. testovací scénář v [app-store.md](app-store.md#co-testovat-crew). Ověřit synchronizaci mezi dvěma telefony a crew se dvěma různými iCloud účty (v simulátoru bez přihlášeného iCloudu nejde).
- [x] **2.8 Crew jako skupiny** (2026-12-01, z inboxu): menu > Crew (přehled mých crew, nová crew), detail crew (na mapě, jedna pozvánka pro celou crew, členové, seznamy crew, nový seznam v crew, přesun mého seznamu do crew, opustit nebo smazat crew). Seznamy v crew vidí a upravují všichni členové automaticky, bez odkazu ke každému seznamu. Spot může být ve víc seznamech jedné crew. Staré crew seznamy z buildu 5 a 6 se samy převedou na crew se stejným jménem a členy. Typ `Crew` je ve schématu v Development i Production (Krystof nasadil 2026-12-01, ověřeno `cktool export-schema`). V buildu 8 (TestFlight 2026-12-01), spolu s opravou zaseknuté synchronizace přezdívky. Oprava 2026-12-01: Pozvat do crew v buildech 10 až 12 nereagovalo (gesto pro odznak v řádku seznamu), opraveno, půjde v buildu 13. Pozvánka jako jediná položka s náhledem (2026-12-01, Instagram posílal jen obrázek crew). Kopírovat odkaz u pozvánky (2026-12-01, oprava po buildu 13: systémové Kopírovat dávalo do schránky text, odkaz i obrázek zvlášť a vložil se obrázek). Obrázek crew (2026-12-01, z inboxu): fotka v kruhu, vidí a mění ji všichni členové, v přehledu, detailu, menu a pozvánce. Pole `image` a `imageDate` u Crew jsou v Development i Production (ověřeno 2026-12-01) (postup v [app-store.md](app-store.md#build-13-schéma-obrázek-crew-a-upozornění)). Půjde v buildu 13.
- [x] **2.7 "Doplň fotky" z galerie** k pinům bez fotky (2026-12-03, jako párování po importu a v Moje importy, viz níže).

Poznámky z kroků 2.1 až 2.4:
- Ověřeno v simulátoru (iPhone 18 Pro, iOS 27.2) anglicky i česky, bez iCloudu: menu se sekcí Ty a tvoje crew, Účet (přezdívka, "Nepřihlášený iCloud"), Seznamy (crew a moje), detail seznamu (Ukázat na mapě, Sdílet s crew, spoty), seznam na mapě (Praha street, 5 z 60), karta crew spotu s "Přidal: Honza" a hodnocením 4,0 ze 2. Ukázková data přes `-demoLists`.
- 64 unit testů zeleně (19 nových: zóny, jména záznamů, převod spotu na záznam a zpět, otisky, co nahrát a smazat včetně fotek a přesunu do crew, hodnocení, filtr podle seznamu).
- Skutečný iCloud (záloha, druhé zařízení, crew s jiným účtem) jde ověřit až po 2.5 na telefonech.
- Omezení: spot může být jen v jednom crew seznamu (CloudKit sdílí celé zóny). Cizí spot z crew nejde přesunout do jiného crew seznamu.
- Nápady na později: komentáře u hodnocení, upozornění "Honza přidal spot do BCN výlet", spot do crew přímo při přidávání (výběr seznamu ve formuláři), web pro odkaz na seznam bez appky (fáze 4).

## Fáze 3 "Komunita" po krocích (od 2026-12-01)
Technika a důvody v [decisions.md](decisions.md) (2026-12-01, Fáze 3). Krátce: veřejná databáze CloudKitu, cizí spoty se stahují po dlaždicích mapy a ukládají jako mezipaměť, můj spot se zveřejní jen výslovně. Kód v `Spotr/Community`.

- [x] **3.1 Veřejné spoty na mapě** (2026-12-01): karta mého spotu > Zveřejnit pro komunitu (pod přezdívkou nebo anonymně, fotky z importu ve výchozím stavu ne). Cizí veřejné spoty se stahují po dlaždicích (geohash 4 znaky, v Praze asi 25 × 20 km, nejvíc 16 dlaždic na výřez, jinak "Přibliž mapu pro komunitní spoty"), mezipaměť v telefonu, číst jde i bez iCloudu. Změny zveřejněného spotu se nahrají samy, zrušení zveřejnění nebo smazání spot z veřejné databáze odstraní. Fotky ve veřejné databázi 1200 px bez GPS. Filtr: zdroj Komunita, Jen moje zpět.
- [x] **3.2 Vlastnictví a fotky se schválením** (2026-12-01): cizí spot nemá Upravit, místo toho Přidat fotky. Fotka jde autorovi spotu, ten ji v menu > Fotky ke schválení schválí nebo odmítne (push upozornění přes `CKQuerySubscription`, červené číslo v menu). Na kartě "Tvoje fotky čekají na schválení".
- [x] **3.3 Stav spotu** (2026-12-01): Stojí / Zmetalovaný / Zbouraný s datem a přezdívkou, u veřejných spotů pro všechny (záznam `SpotUpdate`, vyhrává poslední), u soukromých jen u mě a v mém iCloudu. Zmetalovaný a zbouraný spot má vybledlý pin.
- [x] **3.4 Hodnocení, Nové a Top** (2026-12-01): hvězdy u veřejných spotů pro všechny (jedno hodnocení na člověka). Nové = zveřejněné za 14 dní, Top = průměr aspoň 4,5 od aspoň 3 lidí. Štítky na kartě a na pinu, volby Nové a Top ve filtru.
- [x] **3.5 Nahlašování, blokování a moderace** (2026-12-01): Nahlásit spot nebo fotku (nevhodné, soukromý pozemek, nebezpečné, spam), u mě se skryje hned, všem po 3 nahlášeních od různých lidí. Zablokovat jezdce (jeho spoty, fotky a hodnocení zmizí, odblokovat v menu). Pravidla komunity se odsouhlasí před prvním příspěvkem. Moderace (7× ťuk na verzi v O appce): nahlášení, Skrýt / Vrátit / Smazat spot, role Moderator v CloudKit Console. (Od buildu 15 důvody navíc, Nechat / Odstranit, nic se nemaže, viz Moderace a street knowledge veřejně.)
- [x] **3.6 Body, odznaky a žebříček** (2026-12-01): spot 10, fotka 3 (schválená), popis 2 (od 20 znaků), update stavu 2. Sedm odznaků (První spot, Lovec spotů, Mapař, Fotograf, Vypravěč, Hlídač, Místní legenda). Menu > Žebříček a odznaky, top 50 podle bodů. Anonymní spoty body nedávají. Rozšířeno v inboxu z buildu 7 a 8: level s týdenním stropem, žebříček za 4 týdny, 18 odznaků.
- [x] **3.7 Příprava na App Store (hotovo, Spotr 1.0 je v App Storu od 2026-12-08):** verze 1.0 v App Store Connect vyplněná přes API (texty en a cs, screenshoty 6,9", kategorie, věk, cena Free, 175 zemí bez Číny, poznámky pro Apple, build 37). Krystof: vyzkoušet build 37 na telefonu (buildy 33 až 36 ještě nikdo nezkoušel), role Moderator, App Privacy, kontakt pro App Review, Submit for Review a vydání. Checklist [Vydání 1.0: Krystof klikne](app-store.md#vydání-10-krystof-klikne). Otázky pro Krystofa: kontaktní e-mail podpory, tlačítko Smazat moje veřejná data před vydáním, ruční nebo automatické vydání, země bez Číny.
- [ ] **3.8 Test (na řadě):** schéma fáze 3 je v produkci (Krystof ho nasadil spolu s opravou sdílení crew, ověřeno 2026-12-01), build 6 nahraný do TestFlightu (2026-12-01, 00:21, zpracovává se). Test se dvěma iCloud účty podle "Co testovat (komunita)". Role moderátora pro Krystofa.

Poznámky z kroků 3.1 až 3.6:
- Ověřeno v simulátoru (iPhone 18 Pro, iOS 27.2) česky i anglicky s ukázkovými daty `-demoCommunity`: karta cizího spotu (Nové a Top, Přidat fotky místo Upravit, hodnocení komunity 4,7 ze 3, stav Stojí s datem a přezdívkou, Zveřejnil Kuba), nahlášení (spot zmizí a karta se zavře), menu Komunita, Fotky ke schválení (schválení), Žebříček s body a odznaky, Zrušit zveřejnění a znovu Zveřejnit (pravidla, přezdívka nebo anonymně, fotky), pin s hvězdou Top a vybledlý zbouraný gap. Skutečný dotaz do veřejné databáze (vývojové prostředí, bez iCloud účtu) prošel bez chyby: 4 dlaždice, 0 spotů.
- 76 unit testů zeleně (11 nových: geohash a dlaždice, veřejný spot bez zdroje importu, anonymně, otisk soukromých spotů beze změny, stav, Nové a Top, filtr, pravidlo skrytí, body a odznaky, fotky ke schválení).
- Zápis do veřejné databáze (zveřejnění, fotka, stav, hodnocení, nahlášení, žebříček) jde ověřit až na telefonech s iCloudem (simulátor není přihlášený). To je test 3.8.
- Omezení: spot přesunutý o víc než pár km zůstane u starých hodnocení a nahlášení v původní dlaždici (vzácné). Fotky od ostatních k mému spotu po zrušení zveřejnění zůstanou ve veřejné databázi bez spotu (nikde se neukazují, smazat je může jen autor nebo moderátor). Body si appka počítá sama z veřejné databáze, kdo by chtěl podvádět, může (nic se za ně nedostává).
- Street knowledge u veřejných spotů je hotové (2026-12-01, typ `PublicKnowledge`, stahuje se s kartou spotu), viz sekce Moderace a street knowledge veřejně.
- Nápady na později: "Není to jeden z těchhle?" při přidávání spotu poblíž komunitních (duplicity mezi lidmi), komentáře u hodnocení, "Hot" spoty, upozornění na nové spoty v okolí, export GeoJSON (fáze 4).

### Plán na fázi 3 (veřejná komunitní databáze), navazuje na fázi 2 (původní plán, hotové v krocích 3.1 až 3.6)
- Stejné záznamy jako teď (Spot, Photo, Rating) půjdou i do **veřejné databáze CloudKitu**. Zveřejnění spotu = kopie záznamu s odkazem na původní id (`sourceSpotID`), autor (iCloud id a přezdívka) zůstává. Soukromé a crew spoty se nezveřejňují samy, jen výslovným krokem.
- Poloha je už teď `CLLocation`, ve veřejné databázi podle ní půjde hledat spoty v okolí (dotaz podle vzdálenosti, případně dlaždice podle geohashe).
- Hodnocení je záznam na člověka, ve veřejné databázi stejně (jeden člověk = jedno hodnocení spotu). Průměr a počet se počítá v appce, u velkých počtů souhrnný záznam.
- Navíc přibude: stav spotu (stojí / zmetalovaný / zbouraný) jako záznamy updatů, nahlášení a moderace, vlastnictví (upravit jen vlastní, u cizích přidat fotku ke schválení), export GeoJSON.

## Verze 1.1: sdílení spotu odkazem a moderace (2026-12-12, větev `v1.1`)
- [x] Vzniklo na větvi `v1.2`, 2026-12-12 začleněné do `v1.1` (Krystof chce všechno v 1.1). `MARKETING_VERSION = 1.1`. Schéma CloudKitu beze změny.
- [x] Moderace: křížek a fajfka jen s kartou, po dokončení jen malé Zpět u zprávy
- [x] Sdílet posílá odkaz do Spotru: veřejný spot s id, soukromý a crew spot jen název, typ a poloha (`SpotLink`, testy `SpotLinkTests`)
- [x] Otevření odkazu v appce: veřejný spot se stáhne podle id a ukáže jen když ho smí vidět i ostatní, soukromý otevře přidání spotu (jde uložit bez fotky), kontrola duplicit
- [x] Stránka `web/spot.html` (cs i en, i na `main`, živá na https://krechkry.github.io/spotr/spot)
- [x] Associated Domains v projektu, archiv i export pro App Store se podepíše (profil s novým oprávněním si Xcode přes API klíč vyrobí sám, staré profily zůstaly)
- [x] **Universal Links:** veřejné repo [krechkry/krechkry.github.io](https://github.com/krechkry/krechkry.github.io) se souborem pro Apple je živé (Krystof schválil 2026-12-12, checkout ve složce `SPOTR/krechkry.github.io`), Apple ho má na `https://app-site-association.cdn-apple.com/a/v1/krechkry.github.io`
- [x] V simulátoru (normální build, přes server Applu) odkaz na soukromý spot i pozvánka do crew otevřou rovnou Spotr. Ve vývojářském režimu ověřeno i: ukázkový veřejný spot, start z vypnuté appky, odkaz počká na konec úvodu po instalaci a hlavní stránka `/spotr/` zůstane v prohlížeči.
- [ ] Na telefonu: poslat veřejný i soukromý spot přes Messenger, WhatsApp a Instagram, pozvánku do crew, veřejný spot z druhého telefonu, který ho ještě nemá stažený (v simulátoru jen ukázková data, skutečné stažení z iCloudu neověřené)
- [x] TestFlight build 41 (verze 1.1): nahraný 2026-12-12 kolem 20:11, přes API klíč, z feaea6a, ve Spotr Beta, beta review schválená týž den, What to Test anglicky i česky. Co testovat v [app-store.md](app-store.md#co-testovat-build-41-verze-11).

## Verze 1.1: odkaz na jedno místo z Map (2026-12-09, větev `v1.1`)
- [x] Verze 1.1 v App Store Connect (2026-12-09, od 2026-12-13 build 43): What's New en-GB, en-US a cs, poznámky pro Apple, ruční vydání. Nic neodesláno.
- [ ] Krystof: test buildu 43, App Privacy, Add for Review, Submit a Release, checklist [Vydání 1.1: Krystof klikne](app-store.md#vydání-11-krystof-klikne). Po vydání merge `v1.1` do `main`.
Krystof: odkaz na konkrétní místo (ne seznam) z Map má import i Sdílet > Spotr vzít jako jeden nový spot, jezdec doplní fotku, název a typ. Rozhodnutí v [decisions.md](decisions.md), co uvidí jezdci v [changelog.md](changelog.md). Schéma beze změny.
- [x] Čtení odkazu `PlaceLink` (Google, Apple, geo:, souřadnice, jméno ze sdílení) s testy `PlaceLinkTests` (2026-12-09).
- [x] Import mapy: místo zavře import a otevře přidání spotu s pinem a názvem, napřed kontrola duplicit. My Maps a seznamy jako dřív (2026-12-09).
- [x] Sdílet > Spotr bere odkaz a text, Spotr se nabízí i v Google a Apple Mapách. Jiné než mapové odkazy extension odmítne hláškou (2026-12-09).
- [x] Simulátor (iPhone 17, iOS 27.2): místo z odkazu s `!3d!4d` (pin a název), sdílení s duplicitou (Není to tenhle spot?), hláška u odkazu bez polohy, hledání podle jména (Letenské sady), skutečný zkrácený odkaz na My Maps se rozbalí přes HEAD a otevře import. 468 testů zeleně.
- [ ] Do TestFlightu (build 40, jiná session).
- [ ] Na telefonu (Krystof): v Google Mapách místo > Sdílet > Spotr (je Spotr v nabídce? otevře se přidání na místě s názvem?), totéž s umístěným špendlíkem a v Apple Mapách. Odkaz zkopírovat a vložit v + > Import mapy. Hlavní otázka: jak vypadá skutečné sdílení z obou map (Apple `maps.apple/p/` jsem bez skutečného odkazu neověřil).
- Nápad: Sdílet > Spotr nabízí Spotr i u odkazů z prohlížeče (pravidlo aktivace nejde omezit na mapy), jiné odkazy extension rovnou odmítne hláškou.

## Verze 1.1: videa ze spotu (2026-12-08, větev `v1.1`)
Krystof: 8 s, 720p, bez zvuku, max 2 videa na spot, rovnou pro veřejnost, video jako fotka. Rozhodnutí v [decisions.md](decisions.md), co uvidí jezdci v [changelog.md](changelog.md). Větev `v1.1` z `main` (1.0.1), `MARKETING_VERSION = 1.1`, na `main` se zatím nemerguje.
- V buildu 39 (nahraný do TestFlightu 2026-12-08 kolem 21:16, přes API klíč, z 452df38 na `v1.1`, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-39-verze-11). What to Test anglicky i česky.
- [x] Pravidla na jednom místě `VideoRules` s testy (8 s, 720p, 2 na spot, 30 fps, 1,5 Mbit/s, snímky na kontrolu, výsledek filtru, poloha z metadat).
- [x] Export `VideoExporter`: úsek, 720p, HEVC (jinak H.264), bez zvuku a metadat, otočení zapečené, rozmazání obličejů v každém snímku. Ověřeno na Macu.
- [x] Ukládání `PhotoStore` (`<id>.mp4`, plakát jako fotka, veřejná kopie `<id>-public.mp4`), iCloud a crew (pole `video` u Photo), komunita (pole `video` u PublicPhoto, stažení až při zobrazení).
- [x] Karta: video hraje potichu dokola na zobrazené stránce, ťuknutí přes celou obrazovku, značka videa, pořadí podržením jako u fotek.
- [x] Galerie s videi (délka u náhledu, limit 2), ořez na 8 s (`VideoTrimView`), Upravit nově s vlastní galerií, Přidat fotky na kartě, spot z videa s polohou.
- [x] Veřejnost: filtr 4 snímků (`PhotoGate.analyzeVideo`), sporné do moderace, rozmazaná veřejná kopie, moderace (video hraje na kartě), nahlášení "Tohle video", body jako za fotku, návrh k cizímu spotu a schválení s limitem 2.
- [x] Zásady soukromí (`docs/privacy.md` na větvi `v1.1`), překlady do češtiny, Debug argumenty v `CLAUDE.md`.
- [x] Simulátor (iPhone 17, iOS 27.2): galerie s videem, ořez, spot z videa s GPS (pin na místě z videa), karta s videem, prohlížeč, zveřejněný spot s rozmazanou kopií. Screenshoty a záznam v `SPOTR/backups/videa-1.1/`.
- [x] **Schéma do Production (Krystof, 2026-12-08)** před prvním TestFlight buildem 1.1, postup v [app-store.md](app-store.md#verze-11-schéma-videa).
- [ ] Test na telefonu (Krystof, build 39): video z galerie natočené na výšku a na šířku, zpomalené video, video z iCloudu (stahuje se), ořez, karta (hraje potichu, nezastaví hudbu), crew na druhém telefonu, zveřejnění a rozmazané obličeje (Vision jen na telefonu), návrh videa k cizímu spotu a schválení, nahlášení videa, moderace.
- [ ] Při vydání 1.1: merge `v1.1` do `main`, tím se na webu aktualizují zásady soukromí (Privacy Policy URL ukazuje na `main`).
- [ ] Nápad: videa i v systémovém výběru (bez přístupu ke galerii) a při doladění pinu (Přidat další fotky), s oknem ořezu.

## Verze 1.0.1 (2026-12-08, z inboxu, build 38)
- V buildu 38 (nahraný do TestFlightu 2026-12-08 kolem 13:32, přes API klíč, z 2e24968, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-38-verze-101). Schéma beze změny.
- Tag `v1.0` (691d096, build 37) pro případnou opravu 1.0 z App Review. `main` je 1.0.1. Schéma beze změny.
- [x] FIX úprava street knowledge v Upravit (zápis jde otevřít, upravit, smazat, i veřejný), tužka u mých zápisů na kartě.
- [x] Vybraný spot na mapě: pin otevřené karty 1,3x větší a navrch, bez přepočtu pinů.
- [x] Import: typ vrstvy podle jména, jinak "Podle jména".
- [x] Přidání spotů z fotek: vlastní galerie, "Pokračovat, kde jsi skončil?", bez přístupu systémový výběr.
- [x] Přidat fotky na kartě: nahoře fotky z místa spotu, kontrola fotek jako v Upravit.
- [x] TestFlight build 1.0.1: build 38.
- [x] Verze 1.0.1 v App Store Connect (2026-12-08): build 38, What's New en-GB, en-US a cs, ruční vydání, texty, screenshoty a Header převzaté z 1.0. Nic neodesláno.
- [ ] Krystof: Add for Review, Submit a Release, checklist [Vydání 1.0.1: Krystof klikne](app-store.md#vydání-101-krystof-klikne).
- [ ] Test na telefonu (Krystof, build 38): úprava a smazání ABD (i u veřejného spotu), vybraný pin při ťuknutí, import Krystofovy mapy (sedí typy vrstev?), galerie s 5000+ fotkami (rychlost scrollu, posun na poslední fotku, otázka na přístup), Přidat fotky u spotu (fotky z místa nahoře).
- [ ] Nápad: stejný vlastní výběr fotek i v Upravit a při doladění pinu (teď systémový).

## Výkon mapy a bubliny po startu (2026-12-07, FIX, build 36)
- V buildu 36 (nahraný do TestFlightu 2026-12-08 kolem 00:11, přes API klíč, z c62aedf, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-36). Schéma beze změny.
- [x] Změřeno na 5000 vymyšlených spotech (`-demoManySpots`, `-perfLog`): nejvíc brzdilo kreslení bublin shluků a přepočet všech pinů při každém překreslení hlavní obrazovky. Náš kód na hlavním vlákně asi 4x méně, čísla v [decisions.md](decisions.md).
- [x] Bubliny s čísly po startu: piny a výřez až se skutečnou velikostí mapy, stažení komunity se po chybě samo zopakuje. V simulátoru se chyba neukázala, ověřit na telefonu.
- [ ] Na telefonu (Krystof, tester, build 36): s tisíci spotů se mapa při posouvání a zoomu nesekne tolik? Po novém spuštění jsou bubliny vidět bez posunutí mapy?
- [ ] Nápad: kdyby se mapa pořád sekala, vlastní shlukování z dálky místo MapKitu (velká změna, viz decisions.md).

## Žebříček po hromadném nahrání (2026-12-07, FIX z inboxu, build 35)
- V buildu 35 (nahraný do TestFlightu 2026-12-07 kolem 16:10, přes API klíč, z c0fa1c6, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-35). Schéma beze změny.
- [x] Body, level, profil a pořadí se po nahraných spotech přepočítají samy (8 s klidu, při dlouhém nahrávání nejdýl po 45 s, po konci kola znovu). Otevřený žebříček se obnoví sám bez skákání, nahoře "Nahrává se, zbývá N spotů". Schéma beze změny. Viz decisions.md.
- Ověřeno: unit testy zeleně (nové `ContributionRefreshTests`), v simulátoru s `-demoUpload` česky žebříček sám přibývá a řádek Nahrává se zmizí po konci. Skutečné nahrávání do iCloudu jen na telefonu.
- [ ] **Na telefonu vyzkoušet (build 35):** zveřejnit hodně spotů najednou (nabídka po importu), otevřít žebříček a nechat ho otevřený. Body a pořadí přibývají samy, nahoře Nahrává se, zbývá N.

## Oslava moderátora (2026-12-06, FEATURE z inboxu, build 31)
- V buildu 31 (nahraný do TestFlightu 2026-12-06 kolem 19:07, přes API klíč, z 8306e5f, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-31). Schéma beze změny.
- Oprava a nová ikonka v buildu 34 (nahraný do TestFlightu 2026-12-07 kolem 13:14, přes API klíč, z dba572e, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-34). Schéma beze změny.
- [x] Okno s animovaným podáním rukou (vlastní ikonka, confetti), "Gratulky, stal ses moderátorem!", co teď může, upozornění na spoty ke schválení a tlačítko Otevřít moderaci rovnou do menu na Moderaci. Jednou na účet a telefon, při LVL 21 místo oznámení levelu. Schéma beze změny.
- Ověřeno: 387 unit testů zeleně (nové `ModeratorWelcomeTests`), v simulátoru česky (LVL 21, sama po `-demoModerator`, bez oznámení levelu) i anglicky (role s nahlášeními), video animace, Otevřít moderaci otevře menu na Moderaci a iPhone se zeptá na upozornění.
- [ ] **Na telefonu vyzkoušet (Krystof, build 31):** máš roli Moderátor, takže po instalaci buildu 31 uvidíš oslavu jednou sám. Líbí se animace? Ťukni na Otevřít moderaci.
- [x] FIX (2026-12-07, z buildu 33): okno nešlo odkliknout, ťuknutí propadala do mapy (okno pro proužky pouští ťuky dál, od iOS 18 všechny). Teď vlastní okno, které ťuknutí chytá. V buildu 34, viz decisions.md.
- [x] Nová ikonka (2026-12-07): Microsoft Fluent Emoji Handshake (flat, MIT, Krystof vybral návrh G), bez kruhu. Vyskočí, potřese se, bliknou čárky, confetti. Licence v `THIRD_PARTY_NOTICES.md` a O appce > Licence open source. V buildu 34.
- [ ] **Na telefonu vyzkoušet (build 34):** oslava jde zavřít Otevřít moderaci i Později, líbí se nová ikonka? Kdo už oslavu viděl, ten ji znovu neuvidí (jednou na účet a telefon).

## Moderace od LVL 21 a nová upozornění (2026-12-06, CHANGE z inboxu, build 30)
- V buildu 30 (nahraný do TestFlightu 2026-12-06 kolem 17:57, přes API klíč, z 2ccd051, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-30).
- [x] Level a body jen z veřejné databáze (`PublicActivity`, `PublicPoints`, podle tvůrce záznamu), v celé appce. Odznaky dál z telefonu, bez bodů.
- [x] Moderace sama od LVL 21: swipe = hlas `ReviewVote`, po 48 h rozhodnou ověřené hlasy (aspoň 1 ano a žádné ne, jinak převaha, remíza na roli). Bez hlasů spot čeká a každých 48 h znovu vyjede moderátorům (upozornění nahoře, lokální připomínka). Role Moderator dál rozhoduje hned a řeší nahlášení.
- [x] Upozornění: nová tučně s modrou tečkou, zobrazená normálně a šedší (zobrazené po zavření seznamu nebo ťuknutím).
- Ověřeno: 375 unit testů zeleně (nové `PublicLevelTests`, hlasy a 48 h v `ReviewQueueTests`, ťuknutí v `AlertTests`), v simulátoru česky i anglicky upozornění s připomínkou, balíček Tvůj hlas s hlasy, menu s Moderací od LVL 21, Moderace pro hlasujícího i pro roli, Úspěchy a žebříček. Ťukání neověřeno (simulátor bez ťukání), logika přečtení je v testech.
- [x] **Krystof: Deploy Schema Changes** (nový typ ReviewVote, index u PublicRating.authorID), hotovo 2026-12-06, ověřeno `cktool export-schema`. Kroky v [app-store.md](app-store.md#moderace-od-lvl-21-schéma).
- [ ] **Na telefonu vyzkoušet:** Úspěchy (level po aktualizaci, Za co jsou body), upozornění (otevři, zavři, tučná zmizí, ťukni na jedno). Moderace od LVL 21 půjde vyzkoušet, až někdo LVL 21 bude mít (nebo role Moderator).
- [ ] Nápad: push autorovi, když hlasy rozhodnou (teď se dozví až po otevření appky).

## Fotky v Upravit: filtr a pořadí (2026-12-06, FIX a FEATURE z inboxu, build 30)
- V buildu 30 (nahraný do TestFlightu 2026-12-06 kolem 17:57, přes API klíč, z 2ccd051, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-30).
- [x] FIX: fotka přidaná v Upravit prochází filtrem fotek, otázka Odebrat fotku / Přidat jen pro mě (`EditorPhotoRule`, `NotSpotContent`). Fotka jen pro mě do `privatePhotoIDs`, se zámečkem. Nový důvod kresba a malba (`PhotoBlockReason.drawing`), ověřeno na 485 fotkách spotů na Macu. Ověřeno v simulátoru česky i anglicky (`-editAddPhotos`, `-editNotSpot`, `-notSpotPrivate`).
- [x] FEATURE: pořadí fotek podržením prstu v Upravit i při přidání spotu (`PhotoOrder`, `ReorderableRow`), štítek Titulní. Pořadí do iCloudu (po konfliktu vyhrává moje) a do komunity. Ověřeno dočasným UI testem v simulátoru: přeřazení v Upravit i při přidání, posouvání řady, křížek, ťuknutí na zvětšení, uložené pořadí na kartě. Testy `PhotoOrderTests`, `EditorPhotoTests`, celkem 353 testů zeleně. Rozhodnutí v [decisions.md](decisions.md). Schéma beze změny.
- [ ] **Na telefonu vyzkoušet:** podržet fotku v Upravit a posunout (haptika, posouvání řady prstem), přidat v Upravit screenshot nebo kresbu (otázka), u zveřejněného spotu změnit titulní fotku a podívat se z druhého telefonu.
- [ ] Nápad na později: při tažení na kraj řady samo posunout řadu (teď daleký přesun na dvakrát).

## Pozvánka do crew přímo do appky (2026-12-06, CHANGE z inboxu, build 30)
- V buildu 30 (nahraný do TestFlightu 2026-12-06 kolem 17:57, přes API klíč, z 2ccd051, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-30).
- [x] Pozvánka posílá `https://krechkry.github.io/spotr/crew#<kód>` (stránka `web/crew.html`, nasazená přes `.github/workflows/pages.yml`). Tlačítko Otevřít ve Spotru = `spotr://crew?share=<kód>`, appka pozvánku přijme sama (`CrewInvite`, `CloudSync.acceptInvite`). Okno "Jsi členem crew NÁZEV, juchů!" (`CrewWelcome`), filtr crew se sám nezapíná. Text zprávy "Pozvánka do crew ve Spotru". Testy `CrewInviteTests`, celkem 341 testů zeleně. Rozhodnutí v [decisions.md](decisions.md). Schéma beze změny.
- [ ] **Na telefonu vyzkoušet:** poslat pozvánku přes Messenger a Instagram, otevřít na druhém telefonu, Otevřít ve Spotru, okno po vstupu. Starý iCloud odkaz ze Zpráv dál funguje.
- [x] Odkaz na stažení na stránce (2026-12-12): tlačítko App Store na `web/crew.html` i `web/index.html`, zmínka o betě pryč.
- [x] FIX (2026-12-12): tlačítko Otevřít ve Spotru v prohlížeči uvnitř appky nic neudělalo. Stránka teď ukáže, co dál (Otevřít v Safari, Zkopírovat odkaz, návod, v Safari App Store). Rozhodnutí v [decisions.md](decisions.md).
- [ ] **Na telefonu vyzkoušet (Krystof):** pozvánku poslat přes Instagram a Messenger a ťuknout na Otevřít ve Spotru, pak Otevřít v Safari a Zkopírovat odkaz. V simulátoru tyhle appky nejsou, takže to jinde ověřit nejde.

## Pád na žebříčku (2026-12-06, FIX z buildu 28, z inboxu, build 29)
- V buildu 29 (nahraný do TestFlightu 2026-12-06 kolem 13:58, přes API klíč, z 712866e, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-29). Schéma beze změny.
- [x] Build 28 spadl při otevření žebříčku. Příčina: synchronizace zveřejněných spotů četla spot, který se mezitím smazal. Opraveno v `Community` a dalších místech, kde se po čekání sahá na spot (`ModelContext.liveSpot`). Testy `LiveSpotTests`, celkem 337 testů zeleně. V simulátoru žebříček a smazání importu se zveřejněním bez pádu (skutečné nahrávání do iCloudu v simulátoru neběží). Rozhodnutí v [decisions.md](decisions.md). Schéma beze změny.
- [ ] **Na telefonu vyzkoušet (build 29):** zveřejnit hotové spoty z importu, během nahrávání smazat jiný zveřejněný spot nebo import, otevřít žebříček. Appka nespadne.

## Zveřejnit hotové spoty z importu (2026-12-06, FIX/CHANGE z buildu 27, z inboxu, build 28)
- V buildu 28 (nahraný do TestFlightu 2026-12-06 kolem 11:56, přes API klíč, z d5b8e9f, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-28). Schéma beze změny.
- [x] Po importu jednou "Zveřejnit N hotových spotů pro komunitu?", jednou i pro staré importy (při spuštění), kdykoli v Moje importy > import. Ano zveřejní hotové spoty stejnou cestou jako vlastní (filtr fotek, rozmazání, anonymně podle Účtu), spoty s fotkou na cestě po stažení. Uložit bez změny nic nezveřejní. Ověřeno v simulátoru česky i anglicky. Rozhodnutí v [decisions.md](decisions.md). Schéma beze změny. Do dalšího buildu.
- [ ] **Na telefonu vyzkoušet (build 28):** při spuštění otázka pro tvou Prague mapu, Zveřejnit, pak na kartě spotu Veřejné. Nový import: otázka po zavření importu. Moje importy > import: tlačítko s počtem.

## Fotky z importu jako fotka spotu (2026-12-05, FIX z buildu 26, z inboxu, build 27)
- V buildu 27 (nahraný do TestFlightu 2026-12-05 kolem 22:14, přes API klíč, z 61c9c2d, odeslaný do Spotr Beta k beta review). Co testovat v [app-store.md](app-store.md#co-testovat-build-27). Schéma beze změny.
- [x] Spot z importu s fotkami z mapy je hotový: ukazatel bez Chybí: fotka, Zveřejnit v Upravit zelené. Zveřejnění nahraje i fotky z mapy přes filtr fotek a rozmazání obličejů. Spoty z importu se samy nezveřejní nikdy, jen tlačítkem. Párování s galerií dál nabízí skutečnou fotku. Rozhodnutí v [decisions.md](decisions.md). Schéma beze změny.
- [ ] **Na telefonu vyzkoušet (build 27):** spot "ledge + 5 stairs" > Upravit: ukazatel plný, Zveřejnit zelené, po zveřejnění fotky v komunitě (obličeje rozmazané). Nezveřejnilo se nic samo z Moje importy?
- [x] Nápad: v Moje importy "Zveřejnit hotové spoty z importu" jedním tlačítkem s potvrzením (hotovo 2026-12-06).

## Skateparky a pumptracky (2026-12-05, z inboxu, build 26)
- V buildu 26 (nahraný do TestFlightu 2026-12-05 kolem 20:20, přes API klíč, z dbdcfed). Co testovat v [app-store.md](app-store.md#co-testovat-build-26).
- [x] Hlavní kategorie Skateparky, Pumptracky (asfalt, dirt, bikepark), Street spoty: model `SpotGroup`, ikonky, barvy a legenda, filtr po kategoriích, výběr typu po skupinách, karta s údaji o parku (krytý, zdarma, otevírací doba, web, adresa), bez vyhazování a ABD u parků.
- [x] Je to …? z Apple Map a OpenStreetMap (`ParkLookup`), import parků podle názvu, duplicity 150 m, menší body. Pravidla v [decisions.md](decisions.md).
- Ověřeno: 325 unit testů zeleně po sloučení s opravou pinu (18 nových `ParkTests`), v simulátoru česky filtr, mapa, karta skateparku a nabídka Je to …? (s `-demoParks -demoParkSuggestion`).
- [x] Bikepark patří ke skateparkům jako Skate/bikepark (Krystof 2026-12-12, verze 1.1).
- [ ] **Krystof potvrdí:** body za parky?
- [x] **Před buildem 26: Deploy Schema Changes** (nové pole `parkInfo` u Spot a PublicSpot): Krystof nasadil do Production 2026-12-05, Development a Production shodné.
- [ ] **Na telefonu vyzkoušet:** pin u skutečného skateparku a pumptracku. Najde ho Apple nebo OSM? Sedí název, adresa, otevírací doba? Ikonky parků na mapě a v legendě: jsou čitelné?
- Nápad na později: tlačítko Najít v mapových datech i v úpravě spotu (teď jen při přidání).

## Posunout pin v úpravě (2026-12-05, FIX z buildu 25, z inboxu, build 26)
- V buildu 26 (nahraný do TestFlightu 2026-12-05 kolem 20:20, přes API klíč, z dbdcfed). Co testovat v [app-store.md](app-store.md#co-testovat-build-26).
- [x] FIX: u spotu z importované mapy nešla v Upravit změnit poloha. Úprava ve skutečnosti polohu neměla u žádného spotu. Nová sekce Poloha s mapkou a Posunout pin (`SpotLocationSection`, `PinMover` v `Spotr/Spot/SpotLocationEditor.swift`), pravidlo `PinMoveRule` s testy `SpotLocationTests`. Cizí veřejné spoty ne. Zveřejněný spot se propíše do veřejné databáze přes otisk (`syncPublished`). Schéma beze změny. Pravidla v [decisions.md](decisions.md).
- Ověřeno: 307 unit testů zeleně (5 nových). V simulátoru import `mymaps.kml`, spot Mramorová bedna, Upravit, Posunout pin o 40 m, Použít tohle místo, Uložit: v databázi poloha posunutá o 40 m.
- [ ] **Na telefonu vyzkoušet (build 26):** spot z importu > Upravit > Poloha > Posunout pin, posuň, Použít tohle místo, Uložit. Pin na mapě je na novém místě? U zveřejněného spotu: vidí ho kamarád na novém místě?

## Ikona appky: nohy zábradlí (2026-12-04, z inboxu)
- [x] FIX: nohy zábradlí v ikoně appky a v ikonce spotu Uprail / downrail mají rovný konec a stojí přesně na schodech. Ikona 1024 × 1024 bez průhlednosti. V buildu 26, pak nahrát v App Store Connect s verzí 1.0.

## Hledání na mapě (2026-12-04, build 25, z inboxu)
- V buildu 25 (nahraný do TestFlightu 2026-12-04 kolem 19:40, přes API klíč, z b2ba6a4). Co testovat v [app-store.md](app-store.md#co-testovat-build-25). Schéma beze změny. Pravidla v [decisions.md](decisions.md).
- [x] Lupa nahoře na mapě vlevo od zvonku (`SearchButton`), ťuk otevře pole s návrhy při psaní (`MapSearchPanel` v `Spotr/Map/MapSearch.swift`). Jen adresy, ulice, města, obce a čtvrti, firmy pryč (Apple `.address` a filtr `PlaceSearchRules.looksLikeBusiness`). Návrhy podle okolí výřezu.
- [x] Výběr posune mapu se zoomem podle druhu místa (`PlaceKind`, `PlaceSearchRules.meters`), krátké zvýraznění (`SearchHighlight`), žádný pin. Hledání sdílené s přidáním spotu (`AddressSearch` s rozsahem `.places` / `.addresses`).
- Ověřeno: 302 unit testů zeleně (9 nových `PlaceSearchTests`). V simulátoru česky (Letná, Vinohradská, Vinohradská 12, pizza) i anglicky (Brno, Starbucks): žádné firmy, Brno celé, ulice a adresa zblízka.
- [ ] **Na telefonu vyzkoušet:** lupa > napiš ulici nebo čtvrť, kde jezdíš. Jsou nahoře návrhy z okolí? Nevyskočí obchod nebo restaurace? Sedí přiblížení po výběru?

## Výšková mapa a 3D (2026-12-04, build 24, z inboxu)
- V buildu 24 (nahraný do TestFlightu 2026-12-04 kolem 09:08, přes API klíč, z 1f7693d). Co testovat v [app-store.md](app-store.md#co-testovat-build-24). Schéma beze změny.
- [x] Krystof kvůli přístupnosti: vidět na mapě kopce, ať jde volit cestu ke spotu. Jen mapa, bez profilu cesty a výšky na kartě. Nabídka mapy vpravo nahoře: Mapa, Satelit, Výšky a 3D pohled. Schéma beze změny. Pravidla v [decisions.md](decisions.md).
- [x] 3D: reliéf a budovy od Applu na mapě i satelitu, sklopení dvěma prsty nahoru nebo 3D pohled v nabídce, kompas vpravo dole (sklopená nebo otočená mapa, ťuk vrátí plochou mapu). Zoom spotů a komunita počítají se středem obrazovky, jako by mapa byla plochá.
- [x] Výšky: barevná vrstva z AWS Terrain Tiles přebarvená v telefonu, stupnice podle výřezu s legendou v metrech, overzoom nad zoom 15, mezipaměť v telefonu, atribuce v O appce a pod stupnicí, [privacy.md](privacy.md) doplněné.
- Ověřeno: build pro simulátor, Release build pro iphoneos bez podpisu a 288 unit testů zeleně (14 nových `ElevationTests`). V simulátoru česky nad Prahou: Výšky z dálky (180 až 354 m, Vltava modře, kopce na západě a severu červeně), zblízka v ulici (204 až 217 m, plynule i nad zoomem 15), 3D na mapě (domy) i satelitu (letecky), kompas s 3D, spoty v 3D jako naplocho. Nabídku mapy (Menu) nešlo v simulátoru otevřít ťukem, ověřit na telefonu.
- [ ] **Na telefonu vyzkoušet:** tlačítko mapy > Výšky: jsou vidět kopce kolem tebe a čtou se ulice? Posuň mapu a přibliž: přepočítá se stupnice? Pak Mapa > 3D pohled, dva prsty nahoru a dolů, otočení, ťuk na kompas. Neplete se sklopení se zoomem? Neseká se mapa?
- [x] FIX z buildu 24 (2026-12-04): výšková mapa při pohybu blikala, pomalu se načítala a občas zůstal bílý čtverec. Oprava: vlastní kreslení vrstvy (stará dlaždice zůstává, dokud není nová), přebarvení až po zastavení a jen při výrazné změně výšek, naráz z paměti, rychlejší fronta dlaždic, přednačtení okolí, opakování nestažených dlaždic. Pravidla v [decisions.md](decisions.md). Ověřeno v simulátoru videem před a po (`-demoMapMove`), 3D beze změny. V buildu 25, schéma beze změny.
- [x] CHANGE z buildu 24 (2026-12-04): 3D pryč z nabídky mapy, jen gestem. Sklon pod 12 stupňů se po puštění sám dosklopí na plochou mapu. Ověřeno v simulátoru (`-mapPitch`), nabídku ťukem v simulátoru ověřit nešlo. V buildu 25.
- [ ] **Na telefonu vyzkoušet (3D gestem):** nabídka mapy má jen Mapa, Satelit, Výšky? Dva prsty nahoru do 3D, dolů zpět: když pustíš skoro rovně, dosklopí se mapa sama a nepřekáží to?
- [ ] **Na telefonu vyzkoušet (oprava):** Výšky, posouvej a zoomuj rychle po Praze i na mobilních datech. Bliká to ještě? Zůstane někde čtverec bez barvy?
- Nápady na později: výšková mapa i v 3D (barvy na reliéfu), stínování svahů.

## Jazyk v menu (2026-12-04, build 23, z inboxu)
- V buildu 23 (nahraný do TestFlightu 2026-12-04 kolem 08:12, přes API klíč, z f4b6db7). Co testovat v [app-store.md](app-store.md#co-testovat-build-23). Schéma beze změny.
- [x] Krystof na buildu 22: menu > Jazyk ho hodil do polohy u fotek. Příčina: chyba iOS, Nastavení ignoruje odkaz na stránku appky a ukáže poslední otevřenou stránku (u Krystofa Fotoaparát z návodu Poloha u fotek). Oprava: stránka Jazyk přímo ve Spotru (Podle telefonu / Čeština / English), projeví se po novém spuštění, dole záložní tlačítko do Nastavení iPhonu. Ladění v menu `-menuPage language`. Schéma beze změny. Do dalšího buildu.
- [ ] Na telefonu ověřit: menu > Jazyk > English, zavřít a otevřít Spotr, appka anglicky. Pak zpět Podle telefonu.

## Překlad spotů (2026-12-04, build 23, z inboxu)
- V buildu 23 (nahraný do TestFlightu 2026-12-04 kolem 08:12, přes API klíč, z f4b6db7). Co testovat v [app-store.md](app-store.md#co-testovat-build-23). Schéma beze změny.
- [x] Automatický překlad cizích spotů do jazyka čtenáře přes Apple Translation v telefonu: název, popis, nejlepší doba a street knowledge, štítek s přepínačem Originál / Přeloženo, tlačítko Přeložit, když jazyk není stažený, iOS 17.4 systémové okno. Ukládá se jen originál, schéma beze změny. Pravidla v [decisions.md](decisions.md).
- Ověřeno: build pro simulátor, Release build pro iphoneos bez podpisu a 269 unit testů zeleně (7 nových `TranslationTests`). V simulátoru anglicky: rozpoznání jazyka funguje (španělský spot Stalin ledges i zápis street knowledge poznal jako španělštinu), skutečný Apple překlad ale simulátor neumí (každý jazyk hlásí nepodporovaný). Vzhled ověřený se zkušebním překladem (`-fakeTranslation`): tlačítko Translate from Spanish, po ťuknutí přeložený název, popis i ABD se štítkem a přepínačem, česky Přeloženo (němčina). Letná s českým popisem v angličtině nic neukáže (čeština nepodporovaná). Skutečný překlad, stažení jazyka a iOS 17.4 okno jen na telefonu.
- [x] Apple zatím neumí češtinu: Krystof vybral "Google na ťuknutí". U nepodporovaných jazyků tlačítko Přeložit, které otevře Google Překladač v prohlížeči s veřejným textem spotu (ověřeno v simulátoru: Letná česky v angličtině ukáže Translate from Czech, ťuknutí otevře Safari s Googlem). Zapsané i v [privacy.md](privacy.md).
- [ ] **Na telefonu vyzkoušet:** tvoje vlastní texty se nepřekládají, takže popros kamaráda s telefonem v angličtině, ať otevře tvůj zveřejněný spot s českým popisem: ukáže se Translate from Czech a otevře Google Překladač? Pak přepni svůj telefon do angličtiny nebo němčiny a otevři cizí spot se španělským nebo německým popisem (nebo s jiným jazykem, který Apple umí). Ukáže se Přeložit, zeptá se iPhone na stažení a pak se další karty přeloží samy? Funguje přepínač Originál / Přeloženo?
- Nápady na později: překlad i v moderaci (karty Tinder) a v upozorněních.

## Filtr matně zaškrtnutý (2026-12-04, build 23, z inboxu)
- V buildu 23 (nahraný do TestFlightu 2026-12-04 kolem 08:12, přes API klíč, z f4b6db7). Co testovat v [app-store.md](app-store.md#co-testovat-build-23). Schéma beze změny.
- [x] Typy spotů a Zdroj ve filtru: když není nic vybrané, mají všechna políčka matně šedou fajfku (vidíš všechno). Vybrané mají modrou fajfku, ostatní prázdné kolečko. Logika se nemění (nic vybrané = všechno). Nápověda pod sekcemi upravená, VoiceOver říká "Všechny, nic nevybráno" a "Nezobrazené". Zrušit filtr vrátí matné fajfky, Moje importy > Schovat z mapy vybere ostatní zdroje (modře) a schovaný má prázdné kolečko. Seznam nahoře zůstal jako dřív (jeden výběr). Schéma beze změny. Do dalšího buildu.
- [ ] **Na telefonu vyzkoušet:** otevři filtr: typy i Zdroj mají šedé fajfky? Ťukni na jeden typ: modrá fajfka jen u něj, ostatní prázdné? Zrušit filtr vrátí šedé?

## Smazat import úplně (2026-12-03, build 22, z inboxu)
- V buildu 22 (nahraný do TestFlightu 2026-12-03 kolem 18:56, přes API klíč, z f70bb98). Co testovat v [app-store.md](app-store.md#co-testovat-build-22). Schéma beze změny.
- [x] Smazat import v menu > Moje importy smaže všechny jeho spoty i s fotkami, i ty v seznamech a v crew (v crew zmizí i ostatním, potvrzení řekne kolik). Seznam, ve kterém byly jen tyhle spoty, se smaže taky. Zůstanou jen zveřejněné spoty, ale bez příslušnosti k importu. Import zmizí z Moje importy i ze Zdroje ve filtru a jde nahrát znovu načisto. Spoty od jiných členů crew už nejsou v mých importech. Smazání čekající na odeslání do iCloudu nepřepíše starší verze ze serveru. Pravidla v [decisions.md](decisions.md), nahrazují pravidlo z 2026-12-02. Schéma beze změny.
- Ověřeno: build a 262 unit testů zeleně (nové v `ImportLibraryTests`), v simulátoru česky: potvrzení s crew a zveřejněným spotem (`-sampleSpots -demoLists -demoImports -menuPage import -importDelete`), smazání (`-importDeleteYes`: 4 smazané, zveřejněný zůstal), import zmizel z Moje importy, import `SpotrTests/Fixtures/spots.gpx`, smazání a nový import stejného souboru bez duplicit. Skutečný iCloud (smazání na druhém zařízení a u člena crew) jsem neověřil, simulátor bez iCloudu.
- [ ] **Na telefonu vyzkoušet:** menu > Moje importy > tvůj Google seznam se 2 zbylými spoty > Smazat import. Import zmizí? Pak stejný seznam naimportuj znovu: všechny spoty jako nové, žádné duplicity (kromě spotů, které jsou zveřejněné)? Když máš iCloud na druhém zařízení, zmizí tam taky?

## Zveřejnit pro komunitu v Upravit (2026-12-03, build 22, z inboxu)
- V buildu 22 (nahraný do TestFlightu 2026-12-03 kolem 18:56, přes API klíč, z f70bb98). Co testovat v [app-store.md](app-store.md#co-testovat-build-22). Schéma beze změny.
- [x] Tlačítko Zveřejnit pro komunitu přesunuté z karty spotu dolů do Upravit: šedé s "Chybí: ..." dokud spot není hotový, pak zelené, ťuknutí uloží a otevře okno Zveřejnit (pravidla, přezdívka nebo anonymně). Uložit nahoře beze změny, zveřejněný spot beze změny, na kartě jen stav a nápověda. Pravidla v [decisions.md](decisions.md). Schéma beze změny.
- Ověřeno: build a unit testy zeleně, v simulátoru česky: šedé (ukázkový spot bez fotky, Chybí: fotka), zelené (spot s fotkou), ťuknutí s pravidly i bez nich otevře okno Zveřejnit, zveřejněný spot bez tlačítka, karta s nápovědou. Ťukání prstem (Souhlasím v pravidlech a Sdílet) jsem neověřil, simulátor bez přístupu a bez iCloudu.
- [ ] **Na telefonu vyzkoušet:** otevři rozpracovaný spot > Upravit, sjeď dolů: tlačítko je šedé a píše, co chybí. Doplň fotku nebo název: rozsvítí se zeleně? Ťukni: otevře se okno Zveřejnit a po Sdílet se úprava zavře a spot je veřejný? Zkus i Zrušit v okně Zveřejnit (úpravy zůstanou uložené).

## Párování s fotkami z galerie (2026-12-03, build 21, z inboxu)
- V buildu 21 (nahraný do TestFlightu 2026-12-03 kolem 08:53, přes API klíč, z 2a473b1). Popis přístupu ke galerii je v buildu česky i anglicky (ověřeno v archivu). Co testovat v [app-store.md](app-store.md#co-testovat-build-21). Schéma beze změny.
- [x] Po importu okno Spárovat spoty s obrázky z galerie podle polohy? (Teď ne jedním ťuknutím). Stejně v menu > Moje importy > import. Fotky do 40 m od spotů bez vlastní fotky, filtr fotek jako při zveřejnění, jezdec vybírá po spotech, přidané fotky jsou vlastní (spot se pak sám zveřejní). Přístup ke galerii až po ťuknutí, omezený přístup i odmítnutí ošetřené. Pravidla v [decisions.md](decisions.md). Schéma beze změny.
- Ověřeno: build a 260 unit testů zeleně (14 nových `GalleryPairingTests`), v simulátoru česky i anglicky s vymyšlenými fotkami s GPS (`simctl addmedia`): nabídka po importu GPX souboru (`-importAutoSave`), nabídka v Moje importy (`-pairPhotos`), výsledky (2 fotky u railu, dávka vyřazená, vzdálená fotka ne), přidání (`-pairAdd`) a fotka na kartě spotu jako vlastní (spot už není rozpracovaný), odmítnutý přístup. Vision v simulátoru nefunguje, filtr ověřený jen testy logiky. Ťukání prstem jsem neověřil (simulátor bez přístupu).
- [ ] **Na telefonu vyzkoušet:** importuj svoji mapu, v dalším kroku ťukni na Spárovat a povol přístup. Jak dlouho trvá průchod galerie a kontrola? Sedí fotky ke spotům? Nenabídne selfie, lidi nebo screenshoty? Přidej pár fotek a podívej se, jestli se spoty zveřejní. Zkus i přístup jen k vybraným fotkám a Moje importy > import > Spárovat.

## Legenda a zelený Random jib (2026-12-02, build 20, z inboxu)
- V buildu 20 (nahraný do TestFlightu 2026-12-02 kolem 22:58, přes API klíč, z a6de121). Co testovat v [app-store.md](app-store.md#co-testovat-build-20). Schéma beze změny.
- [x] Legenda se ťuknutím přepíná dokola: základní (barvy, Nové a Top) > všechny typy s ikonkami ve dvou sloupcích > malé tlačítko > základní. Plynulá animace, podoba se pamatuje.
- [x] Random jib světle zelený (#4ADE80) s tmavě zeleným symbolem místo šedé. Ikonka, legenda, tečky, shluky, filtr. Pravidla v [decisions.md](decisions.md).
- Ověřeno: build a 246 unit testů zeleně (3 nové `MapLegendTests`), v simulátoru česky všechny tři podoby legendy (`map.legendMode`), zelený pin a tečky v parku na Letné a ve Stromovce na standardní mapě i satelitu, filtr (`-openFilter -cardLarge`), přehled ikonek (`-iconSheet`). Ťukání prstem a animaci jsem neověřil (simulátor bez přístupu k ťukání).
- [ ] **Na telefonu vyzkoušet:** ťukni na legendu třikrát: rozbalí se na všechny typy, pak se zmenší na tečky, pak zpátky. Zavři a otevři appku: legenda zůstane, jak jsi ji nechal. Random jib spot v parku a na satelitu: je dobře vidět?

## Filtr a Moje importy (2026-12-02, build 20, z inboxu)
- V buildu 20 (nahraný do TestFlightu 2026-12-02 kolem 22:58, přes API klíč, z a6de121). Co testovat v [app-store.md](app-store.md#co-testovat-build-20). Schéma beze změny.
- [x] Filtr: typy spotů v kompaktních řádcích ve dvou sloupcích. Komunita: Veřejné a Soukromé místo Jen moje, Nové a Top (obě výchozí zapnuté, poslední nejde vypnout). Odkud česky Zdroj. Starý uložený filtr se načte.
- [x] Moje importy v menu (pod Importovat mapu): seznam importů s počtem a datem, u importu Přejmenovat, Přidat všechny do seznamu, Schovat z mapy, Smazat spoty importu (zveřejněné, crew a v seznamech zůstanou, od 2026-12-03 zůstanou jen zveřejněné, viz Smazat import úplně). Pravidla v [decisions.md](decisions.md).
- Ověřeno: build a 243 unit testů zeleně po spojení s main (nové `ImportLibraryTests`, filtr ve `FilterTests`), v simulátoru česky filtr (`-openFilter -cardLarge`), Moje importy a stránka importu (`-demoImports -menuPage imports|import`), potvrzení a smazání (`-importDelete`, `-importDeleteYes`: z 5 spotů 3 smazané, zveřejněný a ten v seznamu zůstaly). Ťukání prstem jsem neověřil (simulátor bez přístupu), Přejmenovat a Přidat do seznamu jen buildem a testy logiky.
- [ ] **Na telefonu vyzkoušet:** ve filtru vypni Soukromé (zůstanou jen veřejné spoty), pak zkus vypnout i Veřejné (nejde). V menu > Moje importy otevři import, přejmenuj ho, přidej do seznamu, schovej z mapy a zase ukaž. Smazání zkus na importu, který už nepotřebuješ: spoty zmizí z mapy i na druhém zařízení s iCloudem.

## Rozmazané obličeje i u mého zveřejněného spotu (2026-12-02, build 20, z inboxu)
- V buildu 20 (nahraný do TestFlightu 2026-12-02 kolem 22:58, přes API klíč, z a6de121). Co testovat v [app-store.md](app-store.md#co-testovat-build-20). Schéma beze změny.
- [x] U mého zveřejněného spotu se fotky ukazují rozmazané, přesně jako ve veřejné databázi (karta, přes celou obrazovku, úprava, titulní fotka u Není to tenhle spot?). Originál zůstává v telefonu, iCloudu a crew, po zrušení zveřejnění se ukazuje zase on. Pravidla v [decisions.md](decisions.md).
- [x] Fotky zveřejněné před buildem 18 (i moje fotky k cizím spotům) se po aktualizaci jednou přenahrají rozmazaně. Schéma CloudKitu beze změny.
- Ověřeno: unit testy (`PublicCopyTests`), na Macu stejným `FaceBlur` na Krystofově fotce ze schodů (hlavy všech tří lidí rozmazané), v simulátoru `-sampleSpots -demoCommunity -demoPublicCopy`. Neověřeno: přenahrání proti skutečné veřejné databázi (simulátor bez iCloudu).
- [ ] **Na telefonu vyzkoušet:** otevři svůj zveřejněný spot s lidmi na fotce: obličeje rozmazané (karta i přes celou obrazovku). Po prvním spuštění chvilku počkej a otevři ho z druhého účtu nebo telefonu: i staré fotky mají být rozmazané. Zruš zveřejnění: zase originál.

## Opravy po testu buildu 18 (2026-12-02, build 19, z inboxu)
- V buildu 19 (nahraný do TestFlightu 2026-12-02 kolem 20:58, přes API klíč, z 783e0f5). Co testovat v [app-store.md](app-store.md#co-testovat-build-19). Schéma beze změny.
- [x] Filtr fotek: uložený obrázek ze Spotify Wrapped prošel. Teď rozměry displeje bez fotoaparátu = screenshot i u JPEG / HEIC, bez EXIF fotoaparátu = sporné, hodně textu bez znaku spotu = blok (od 18 %) nebo sporné (od 12 %). Na Macu 484 spotů beze změny, Spotify blok. Pravidla v [decisions.md](decisions.md).
- [x] Víc fotek najednou: druhá kontrola duplicit (po otiscích fotek) přepisovala Ano / Ne a schovala vyplněný název a podrobnosti. Teď volba jezdce zůstane. 5 nových testů `BatchSpotTests`.
- Ověřeno: build a 227 unit testů zeleně, Spotify a fotka spotu v simulátoru přes `-photoFilterTest`, EXIF fotek ze skutečného výběru fotek dočasným UI testem. CI zelené na 8244629.
- [ ] **Na telefonu vyzkoušet:** zkus znovu uložený obrázek ze Spotify (nebo jiný obrázek z appky): má se ukázat Tohle nevypadá jako spot. Běžná fotka spotu z fotoaparátu musí projít bez otázky. U víc fotek najednou odpověz u spotu Ne, nový spot a vyplň název: po chvíli se nesmí nic přepnout.
- Pozor kvůli moderátorům: fotka bez EXIF (stažená, z WhatsAppu) je teď sporná, takže takový spot čeká na schválení. Dokud nejsou moderátoři, nikdo ho neschválí (viz bod moderátoři níže).

## Moderace nových spotů jako Tinder (2026-12-02, build 18, z inboxu)
- V buildu 18 (nahraný do TestFlightu 2026-12-02 kolem 17:43, přes API klíč, z 5ed07a1). Co testovat v [app-store.md](app-store.md#co-testovat-build-18).
- [x] Fronta ke schválení: nový veřejný spot může čekat na moderátora (pole `review` u PublicSpot). Ostatní ho do schválení nevidí, autor ano se štítkem Čeká na schválení. Odmítnutý spot zůstane autorovi jako soukromý, přijde mu upozornění s důvodem, může ho opravit a poslat znovu (jde znovu ke schválení).
- [x] Režim fronty ve veřejné databázi (záznam `ModConfig`, mění moderátor v menu > Moderace nebo Krystof v CloudKit Console): jen sporné (výchozí) nebo všechny nové spoty. Bez nového buildu.
- [x] Upozornění a push moderátorům "Nový spot ke schválení", autorovi "Tvůj spot neprošel schválením" (push, s důvodem) a "Tvůj spot je veřejný".
- [x] Obrazovka jako Tinder (`ModerationDeck.swift`): fotka přes celou obrazovku, velký název, typ a popis, další fotky ťukem. Swipe doprava schválí / Nechat, doleva odmítne / Odstranit s důvodem, pozadí zelené nebo červené podle tahu, razítko SCHVÁLIT / ODMÍTNOUT, tlačítka a Zpět. Stejná pro nahlášený obsah (3+ nahlášení).
- Ověřeno: build a 209 unit testů zeleně (po spojení s mapou, CI zelené na 9ca986b; 10 nových `ReviewQueueTests`: režim, kdy spot čeká, fronta moderátora, výsledek pro autora, balíček karet se Zpět), v simulátoru ("Spotr moderace", iPhone 17, česky) `-sampleSpots -demoCommunity -openReview -demoSwipe`: tah doprava (zelené pozadí, SCHVÁLIT), schválení, tah doleva (červené, ODMÍTNOUT), panel Proč ne? s důvody, Zpět vrátil kartu. `-menuPage moderation` (Projet swipem, Nové spoty 3 · Nahlášení 1, volba Čeká na schválení), `-demoWaiting` štítek na kartě autora. Swipe prstem jsem neověřil (simulátor bez přístupu k ťukání), jen přehráním stejných akcí.
- **Sporné fotky zapojené (2026-12-02):** `ReviewPhotos.unsure` volá `PhotoGate.unsure` z filtru fotek. Sporné je těsně pod prahy bloku, interiér na 60 % prahů a postava od 12 % obrázku. Na 484 skutečných spotech je sporný 1, takže v režimu Jen sporné na schválení čeká málokterý spot. Ověřit na telefonu (Vision v simulátoru nefunguje).
- **Schéma:** v Development i Production (pole `review` u PublicSpot, `reason` u Moderation, nový typ `ModConfig`), shodné, ověřeno 2026-12-02 před buildem 18 (postup v [app-store.md](app-store.md#build-18-schéma-moderace-nových-spotů)).
- [x] (2026-12-06: moderace sama od LVL 21, hlasy, viz výš.) **Před vydáním vyřešit: moderátoři.** Zatím žádní nejsou (Krystof jím být nechce, vybere je později). Spoty ve frontě do té doby nikdo neschválí: v režimu Jen sporné to postihne jen sporné spoty, v režimu Všechny všechny nové. Možnosti: vybrat moderátory, nechat Jen sporné, nebo přidat třetí režim Vypnuto (nic nečeká).
- Nové ladicí argumenty (jen Debug): `-openReview` rovnou obrazovka moderace, `-demoSwipe` sama přehraje swipy (na nahrávání), `-demoWaiting` můj zveřejněný spot čeká na schválení, `-demoRejected` můj soukromý spot neschválený s důvodem. S `-demoCommunity` jsou 3 nové spoty ke schválení.
- **Na telefonu vyzkoušet (až bude moderátor):** přepni v Moderaci na Všechny nové spoty, kámoš zveřejní spot: vidí štítek Čeká na schválení, ty ho nevidíš na mapě, ale přijde ti push. Swipni doprava: spot se ukáže všem. Zkus doleva s důvodem: kámošovi přijde upozornění s důvodem.

## Oslava nového levelu (2026-12-02, build 18, z inboxu)
- V buildu 18 (nahraný do TestFlightu 2026-12-02 kolem 17:43, přes API klíč, z 5ed07a1). Co testovat v [app-store.md](app-store.md#co-testovat-build-18).
- [x] Oznámení nového levelu s kolečkem postupu: doplní se do plna, naskočí nový level, doplní se na aktuální body, k tomu jemné confetti v barvách z mapy. Proužek levelu v menu, Úspěchách a žebříčku se doplní od naposled viděných bodů. Oznámení počká, až skončí přidávání spotu. S Omezit pohyb bez animace. Pravidla v [decisions.md](decisions.md). Commit 8c6c4e4.
- Ověřeno: build a 196 unit testů zeleně, v simulátoru (vlastní "Spotr level", iPhone 17, česky) nahrávkou `-celebrate level 3` a `level 4` (kolečko 2 > plné > 3 > doplnění, confetti zpoza oznámení), `-openMenu` po `-demoTravel` (proužek LVL 1 > plný > LVL 3, 40 bodů, druhé otevření už bez animace), `-celebrate level 4 -addSpot` (při otevřeném přidání se oznámení neukázalo). Neověřeno ťukáním: oznámení po zavření přidání (bez přístupu k ťukání) a Omezit pohyb na telefonu.
- **Na telefonu vyzkoušet:** je confetti dost jemné? Ladí rychlost kolečka? Nevadí doplnění proužku v menu po každém novém bodu?

## Filtr fotek: interiér, lidi, kontrola hned (2026-12-02, build 18, z testu buildu 17)
- V buildu 18 (nahraný do TestFlightu 2026-12-02 kolem 17:43, přes API klíč, z 5ed07a1). Co testovat v [app-store.md](app-store.md#co-testovat-build-18).
- [x] Byt a kancelář zevnitř a lidi jako hlavní obsah se nezveřejní, nový třetí stav sporné pro moderaci. Na Macu na 484 fotkách spotů: 483 OK, 1 sporná, 0 bloků. Stěna i kancelář z Krystofových screenshotů se zablokují.
- [x] Kontrola hned po výběru fotky, společně s duplicitami, před otevřením přidání: Tohle nevypadá jako spot, Vybrat jinou fotku / Přidat jen pro mě. I u víc fotek a u fotek přidaných později.
- [x] Obličeje se ve veřejné verzi fotky rozmažou (ne v telefonu, iCloudu ani crew). Ověřeno na Macu na kanceláři a jezdcích.
- [x] Ověřeno na místě jen z fotek, které filtrem prošly.
- [ ] Ověřit na telefonu v buildu 18 (rozpoznávání je ověřené jen na Macu, Vision v simulátoru nefunguje): stěna, kancelář, selfie, fotka spotu s jezdcem, rozmazání ve zveřejněné fotce.
- [ ] Lepší filtr hotovým modelem (Krystof: "Začni s implementací toho modelu co je."). MobileCLIP má výzkumnou licenci Apple (AMLR), v appce asi nepoužitelný. Kandidáti: OpenAI CLIP ViT-B/32 (MIT, obrazová část Core ML asi 40 až 90 MB), nebo bez stahování Apple `VNGenerateImageFeaturePrintRequest` s referenčními vektory (vlastní vymyšlené fotky, ne Krystofova data). Potřebuje stažení modelu a převod (coremltools), vlastní session.
- Krystofův testovací spot "Test" z kanceláře už je veřejný (zveřejnil se v buildu 17): smaže ho Krystof v kartě, nebo moderace.

## Duplicity bez okna přes okno (2026-12-02, build 18, z testu buildu 17)
- V buildu 18 (nahraný do TestFlightu 2026-12-02 kolem 17:43, přes API klíč, z 5ed07a1). Co testovat v [app-store.md](app-store.md#co-testovat-build-18).
- [x] Krystof: otázka "Není to tenhle spot?" vypadala jako okno přes přidávací okno. Teď se při přidání z fotky (i Sdílet > Spotr a Jeden spot ze všech fotek) napřed zkontroluje shoda: při shodě je jen otázka nad mapou, přidávací okno vyjede až po Ne, po Ano vůbec. Bez fotky (plusko) se appka zeptá až při Uložit, přímo v panelu místo formuláře. Víc fotek najednou má otázku v řádku u každé skupiny, okno přes okno tam nebylo. Commit eca5571.
- Ověřeno: 196 unit testů zeleně, v simulátoru ("Spotr duplicity", iPhone 17) česky: stejná fotka podruhé = jen otázka nad mapou bez přidávacího okna, Ne (`-duplicateNo`) = vyjede přidávací okno, uloží se bez další otázky a vznikne nový spot, Ano (`-duplicateYes`) = přidávací okno se neotevře, fotka přibyla k existujícímu spotu (1/2) a otevřela se karta, plusko na Letná handrail (`-focusSpotNamed Letná 200 -addSpot -addType rail-flat -autoSave`) = otázka při Uložit v panelu.
- **Na telefonu vyzkoušet:** přidej spot ze stejné fotky jako existující spot: ukáže se jen otázka, bez formuláře pod ní. Zkus Ne i Ano.

## Duplicitní spoty a Nesdílet veřejně na konci (2026-12-02, build 17, z inboxu)
- [x] Nesdílet veřejně pryč z připnutého panelu přidání: v panelu jen ukazatel vyplnění a uložení, přepínač (i s volbou Jen pro mě / crew) je poslední sekce formuláře Sdílení, u víc fotek najednou na konci seznamu. Commit e2ff5b1.
- [x] Duplicitní spoty při přidání: "Není to tenhle spot?" / "Není to jeden z těchto spotů?" u spotů do 40 m od pinu a u spotů se stejnou fotkou (i dál). Ano = nový spot nevznikne, fotky k mému spotu (k cizímu ke schválení) a otevře se jeho karta. Ne = pokračuje přidání, znovu se neptá. U víc fotek najednou otázka u každé skupiny. Pravidla v [decisions.md](decisions.md). Commit 47e2941.
- Ověřeno: 196 unit testů zeleně po spojení s mapou (9 nových `DuplicateCheckTests`: okruh, stejná fotka i 500 m daleko, plochá fotka se nepočítá, odmítnuté spoty, otisk vydrží zmenšení a JPEG), v simulátoru (vlastní "Spotr duplicity", iPhone 17) česky: spot z fotky uložený, stejná fotka znovu o 445 m dál = nabídka se dvěma spoty (Stejná fotka, 445 m odsud a Upledge 38 m odsud), jiná fotka 17 m od mého spotu = Přidat tvoje fotky ke spotu, fotka přibyla (1/2) a otevřela se karta, fotka u veřejného Letná handrail = Poslat fotky autorovi? (v simulátoru bez iCloudu správně hláška Přihlas se k iCloudu), víc fotek najednou s označením u každé skupiny. Odpověď Ne jsem neproklikal (bez přístupu k ťukání), jen kód.
- V buildu 17 (nahraný do TestFlightu 2026-12-02 kolem 15:05, přes API klíč, z c492850). Co testovat v [app-store.md](app-store.md#co-testovat-build-17).
- Nové ladicí argumenty (jen Debug): `-addType <typ>` předvybraný typ v přidání (s `-autoSave` uloží sám), `-duplicateYes` sám odpoví Ano a přidá fotky, `-batch` s `-addPhotos` rovnou víc spotů.
- **Na telefonu vyzkoušet:** přidej spot ze stejné fotky jako existující spot: nabídne ho. Ano otevře jeho kartu a nový nevznikne. Přidej spot pár metrů od jiného: zeptá se, Ne pokračuje a víc se neptá. Nesdílet veřejně najdeš na konci formuláře.

## Zoom na mapě (2026-12-02, build 18, z inboxu po testu buildu 17)
- V buildu 18 (nahraný do TestFlightu 2026-12-02 kolem 17:43, přes API klíč, z 5ed07a1). Co testovat v [app-store.md](app-store.md#co-testovat-build-18).
- [x] Shluky s číslem jen z dálky, blíž žádné. Spot je ikonka, když se na obrazovce nepřekrývá se sousedem (nebo jen do 10 %), jinak tečka. Nové a Top vždy ikonka, úplně zblízka všechno ikonky. Rezerva mezi prahy, posouvání nic nepřepíná. Ťuk na spoty na stejném místě ukáže seznam.
- Ověřeno v simulátoru (`-sampleSpots -demoCommunity -focusSpotNamed Letná` 4500, 2400, 1000, 400 m a Stalin 700 m): shluky jen na 4500, pak tečky a ikonky podle místa. Testy `MapZoomTests` (12).
- Na telefonu vyzkoušet (Krystof): místa ze screenshotů zoom-1 až zoom-4 (Vokovice, Veleslavín, Petřiny). Mizí shluky? Nepřekrývají se ikonky s tužkou? Ťuk na dva spoty na stejném místě ukáže seznam?

## Mapa v polozoomu (2026-12-02, build 17, z inboxu)
- [x] V polozoomu (tečky) jsou Nové a Top spoty ikonkou typu se štítkem (jiskra / hvězda), navrchu nad tečkami.
- [x] Do 25 spotů ve výřezu rovnou ikonky místo teček, tečky až nad 35 (rezerva proti blikání), přepnutí po dojetí mapy. Legenda s řádky Nové a Top.
- Ověřeno v simulátoru (`-sampleSpots -demoCommunity`, Letná a Karlín, s `-midIconsUpTo 5` tečky se zvýrazněnými Top spoty). 8 nových testů (`MapZoomTests`).
- V buildu 17 (nahraný do TestFlightu 2026-12-02 kolem 15:05, přes API klíč, z c492850). Co testovat v [app-store.md](app-store.md#co-testovat-build-17).
- Práh 25 / 35 po testu nahrazený pravidlem podle místa na obrazovce, viz Zoom na mapě výše.
- Nápady: plamínek pro "Hot" podle aktivity (nová hodnocení a fotky za poslední dny) místo jen Top podle průměru, zvýraznit i spoty z mojí crew.

## Pořadí polí a povinné údaje (2026-12-02, build 16, z inboxu)
- [x] Pořadí v přidání i úpravě: fotka, název, typ (a další typy), popis, vyhazování, nejlepší doba, street knowledge. Povinná jen vlastní fotka, název a typ, popis je bonus. Vyhazování Nevím stačí (z ukazatele zmizelo), nejlepší doba je u nového spotu předvyplněná Přes den. Street knowledge jde přidat už při přidání spotu. Na kartě je street knowledge před hodnocením. Odznak Dialed a +5 bodů za 5 z 5. Rozhodnutí v [decisions.md](decisions.md).
- Ověřeno: 179 unit testů zeleně (upravené `DefaultPublicTests` a `SpotDetailsTests`), v simulátoru (vlastní "Spotr 16 poradi", iPhone 17) česky: přidání spotu z fotky (Fotky, Název, Typ, Vyplněno 2 z 3, Ještě doplň: typ; konec formuláře s `-addFormBottom`: Nejlepší doba s Přes den, Street knowledge nepovinné), úprava spotu (Fotky, Název, Typ, Popis nepovinné, Vyhazování), karta (street knowledge před hodnocením). Uložení spotu se zápisem street knowledge a víc fotek najednou jsem v simulátoru neproklikal (bez přístupu k ťukání), jen build a testy.
- V buildu 16 (nahraný do TestFlightu 2026-12-02 kolem 11:16, přes API klíč, z c71d00c).
- **Na telefonu vyzkoušet:** přidej spot z fotky jen s názvem a typem: jde uložit a zveřejní se. Přidej při tom ABD: po uložení je na kartě. Starší spot, kterému chyběl jen popis, se po aktualizaci sám zveřejní (pokud není v crew ani s Nesdílet veřejně).

## Klávesnice a limity textu (2026-12-02, build 16, z inboxu)
- [x] Tlačítko na schování klávesnice nad klávesnicí ve všech formulářích, Enter nedělá nový řádek, limity znaků ve všech polích s počítadlem u delších textů, ořezání importu a textů z veřejné databáze. Limity v [decisions.md](decisions.md). Commit 4f475c0.
- Ověřeno: 177 unit testů zeleně (nové `TextLimitsTests`), v simulátoru (iPhone 17) česky: úprava spotu (Enter v popisu jen schová klávesnici, popis se zastaví na 500/500 s červeným počítadlem, tlačítko schová klávesnici), přidání spotu (`-addSpot`: název se zastaví na 60, tlačítko nad klávesnicí). Street knowledge, nahlášení a import mají stejný modifikátor, v simulátoru jsem je neproklikal.
- V buildu 16 (nahraný do TestFlightu 2026-12-02 kolem 11:16, přes API klíč, z c71d00c).
- **Na telefonu vyzkoušet:** v popisu spotu zmáčkni Enter (schová klávesnici, žádný nový řádek), vlož dlouhý text odjinud (ořízne se, počítadlo), šipka dolů nad klávesnicí ji schová. S českou klávesnicí zkontrolovat, že Enter nepřepíše poslední opravené slovo.

## Blokování neovlivní žebříček (2026-12-01, build 16, z inboxu)
- [x] Žebříček a moje pořadí počítají všechny jezdce, i zablokované. Zablokovat jde jen v okně nahlášení (přepínač) a při odmítnutí fotky ke schválení, schová jen spoty, fotky a street knowledge. Zůstává kvůli Apple pravidlu 1.2. Commit c03db80.
- Ověřeno: 166 unit testů zeleně, v simulátoru (vlastní iPhone 17e) česky a anglicky: karta cizího spotu má jen Nahlásit, okno nahlášení spotu i fotky s přepínačem Zároveň zablokovat jezdce, `-menuPage leaderboard` a `-menuPage blocked` fungují. Odeslání s blokováním a Odmítnout a zablokovat jezdce jsem v simulátoru neproklikal (neměl jsem přístup k ťukání), jen build.
- V buildu 16 (nahraný do TestFlightu 2026-12-02 kolem 11:16, přes API klíč, z c71d00c).
- **Na telefonu vyzkoušet:** nahlas cizí spot a zapni Zároveň zablokovat jezdce: jeho spoty zmizí, v žebříčku zůstane. Odblokuj v menu > Zablokovaní jezdci.

## Tip Zapni polohu u fotek jednodušeji (2026-12-01, build 16, z inboxu)
- [x] Tip se ukazuje, jen dokud appka neviděla moji fotku s polohou, a to při každém přidání spotu, i přes plus bez fotky (vlastní text). Commit 818523b.
- Ověřeno: 166 unit testů zeleně, v simulátoru (vlastní "Spotr tip poloha", iPhone 17) česky a anglicky: tip bez fotky, tip u fotky bez polohy, po fotce s polohou se neukáže ani bez fotky, ani u fotky bez polohy. Onboarding beze změny.
- V buildu 16 (nahraný do TestFlightu 2026-12-02 kolem 11:16, přes API klíč, z c71d00c).
- **Na telefonu vyzkoušet:** na čistě nainstalované appce přidej spot přes plus bez fotky: tip nahoře. Pak přidej spot z fotky s polohou. Další přidání (i fotka bez polohy) už tip nemá.

## Moderace a street knowledge veřejně (2026-12-01, do buildu 15, z inboxu)
- [x] Nahlašování a moderace: povinný důvod (nově Není to spot, Špatná poloha, Duplicitní spot, Jiné s textem), nic se samo nesmaže, push moderátorům až od 3 nahlášení (záznam `ModQueue`), Moderace s Nechat / Odstranit, důvody s počty a texty, autor dostane upozornění o odstranění, moje iCloud id s Kopírovat v Účtu. Commit 43f17d8.
- [x] Street knowledge veřejně: ABD a video party u zveřejněných spotů vidí a přidává každý (i k cizímu spotu, i anonymně), upravit a smazat jen svoje, autor spotu cizí zápis odstraní, nahlásit jde i zápis, upozornění o novém ABD nebo videu u mého spotu. Commit b7193bf.
- Ověřeno: 161 unit testů zeleně (7 nových), v simulátoru (iPhone Air, iOS 27.2) česky s `-demoCommunity`: Moderace (čeká na rozhodnutí se 3 důvody a textem Jiné, méně než 3 nahlášení), karta cizího spotu se street knowledge od ostatních (anonymní video bez jména) a tlačítkem Přidat, upozornění Nové ABD nebo video part a Tvůj spot byl odstraněn. Zápis do veřejné databáze (zveřejnění zápisů, ModQueue, push) jde ověřit až na telefonech s iCloudem.
- [x] Deploy Schema Changes (PublicKnowledge, ModQueue, pole u Report a Moderation): Krystof nasadil 2026-12-01, ověřeno `cktool export-schema` (produkce = Development).
- **Krystof: role moderátora** sobě a dalším moderátorům, postup v [app-store.md](app-store.md#role-moderátora).
- **Na telefonu vyzkoušet (dva iCloud účty):** A přidá ABD k veřejnému spotu B, B dostane upozornění a zápis vidí, podrží ho a Odstraní. A nahlásí zápis nebo spot s důvodem Jiné. Tři různé účty nahlásí jeden spot: skryje se všem, moderátorovi přijde jedno upozornění, v Moderaci Nechat / Odstranit, autor dostane upozornění o odstranění.
- Omezení: moderátorský pohled se dál zapíná 7 ťuknutími na verzi (appka neumí zjistit roli sama). Anonymní zápisy u cizích spotů se na jiném telefonu objeví až po otevření karty. Spot odstraněný moderátorem zůstává ve veřejné databázi skrytý (nic se nemaže), autor ho může jen zrušit zveřejnit.

## Spoty veřejně, povinné údaje, rozpracované spoty (2026-12-01, build 15, z inboxu)
- [x] Nový spot je veřejný jako výchozí, na konci přidání Nesdílet veřejně (Jen pro mě / crew), crew spoty se samy nezveřejní nikdy, anonymně jako nastavení v Účtu, pravidla jednou.
- [x] Povinné typ, název, vlastní fotka a popis (vyhazování a nejlepší doba bonus), rozpracované spoty (tužka na pinu a v seznamu, karta ukáže co doplnit), po doplnění samo zveřejnění.
- [x] Import vyplní všechno kromě fotek, fotky z cizí mapy se nikdy nezveřejní ani nepočítají.
- Ověřeno: 160 unit testů zeleně (6 nových v `DefaultPublicTests`), v simulátoru česky: přidání spotu (Ještě doplň: typ, popis, Nesdílet veřejně, Doplň zbytek a ulož), karta rozpracovaného spotu, tužka na pinu. Samo zveřejnění do veřejné databáze jde ověřit jen na telefonu s iCloudem.
- **Na telefonu vyzkoušet:** přidej spot z fotky s popisem: po uložení Spot je teď veřejný (kámoš ho vidí). Zapni Nesdílet veřejně > crew: spot je v crew, ne veřejně. Naimportuj mapu: spoty mají tužku, nic se nezveřejní. U jednoho přidej fotku z galerie (a popis): sám se zveřejní, fotky z mapy ne. Menu > Účet > anonymně.
- Schéma se nemění (příznak `autoPublish` je jen v telefonu).

## Filtr fotek a poloha u fotek (2026-12-01, build 14, z inboxu)
- [x] Filtr fotek pro komunitu: screenshoty a jasné ne-spoty (jídlo, zvíře, selfie, dokument, obrazovka, pokoj, květina) se nezveřejní, rozpoznání Apple Vision v telefonu, jen zveřejnění a fotky k cizím spotům. Ověřeno na místě (fotka s polohou do 250 m od pinu, značka na kartě, +2 body), fotka přes 1 km od pinu = otázka Sedí pin? Commit e18e8ee.
- [x] Poloha u fotek: obrazovka v onboardingu (i jednou po aktualizaci), řádek v menu, tip u fotky bez polohy. Commit 2d4caa5.
- Ověřeno: 154 unit testů zeleně (14 nových v `PhotoCheckTests`), filtr stejným kódem na Macu na 484 skutečných fotkách spotů (všechny projdou) a na ne-spotech (jídlo, zvíře, květina, faktura, screenshot neprojdou). V simulátoru (vlastní "Spotr filtr", iPhone 17) česky: onboarding Poloha u fotek, tip u fotky bez polohy, otázka Fotka je odjinud, značka Ověřeno na místě, okno Zveřejnit se screenshotem. Vision v simulátoru nefunguje, rozpoznání obrázku jde vidět až na telefonu.
- Build 14 nahraný do TestFlightu (2026-12-01 kolem 14:02, přes API klíč).
- [x] Pole `verifiedOnSite` u `PublicSpot` je v produkci (Krystof nasadil, ověřeno `cktool export-schema` 2026-12-01).
- Build 15 nahraný do TestFlightu (2026-12-01 kolem 14:20) se spoty veřejně jako výchozí, povinnými údaji a rozpracovanými spoty.
- **Na telefonu vyzkoušet:** seznam "Co testovat (build 14)" v [app-store.md](app-store.md#co-testovat-build-14). Hlavně: neblokuje to normální spoty? Kdyby ano, napiš do inboxu, která fotka (prahy se dají snadno posunout).
- Nápady: značka Ověřeno na místě i na pinu na mapě nebo ve filtru, ověření cizího spotu mojí fotkou s polohou (teď jen u mých spotů).

## Upozornění a žebříček (2026-12-01, build 13, z inboxu po buildu 12)
- [x] Centrum upozornění: zvonek na mapě s červenou tečkou, seznam (hodnocení mého spotu, fotka ke schválení, moje schválená fotka, nový člen crew, nahlášení pro moderátora), ťuk vede na spot, fotky ke schválení nebo crew. Menu > Upozornění: hlavní vypínač a každý druh zvlášť. Push přes odběry iCloudu, crew lokálně. Commit d126ff2 (+ pojistka eb4b21f).
- [x] Level na kartě profilu vede na žebříček, karta ukazuje moje místo ("12. místo v žebříčku"). Commit 8419c48.
- [x] Menu: Žebříček velký řádek, Import mapy malý řádek dole u nastavení. Commit 13278d3.
- Ověřeno v simulátoru (vlastní simulátor "Spotr upozorneni", iPhone 17) česky: zvonek s tečkou, seznam upozornění, nastavení, menu s místem v žebříčku. 140 unit testů zeleně po sloučení s obrázkem crew (13 nových v `AlertTests`).
- Build 13 nahraný do TestFlightu (2026-12-01 kolem 13:06, přes API klíč), obsahuje i kontinenty a obrázek crew.
- [x] Schéma buildu 13 (`spotOwnerID` u `PublicRating`, `image` a `imageDate` u Crew) je v produkci (ověřeno `cktool export-schema` 2026-12-01).
- **Na telefonu vyzkoušet (jen se dvěma iCloud účty):** kámoš ohodnotí tvůj zveřejněný spot (přijde push a tečka?), přidá k němu fotku (push, ťuk vede na Fotky ke schválení), schválíš jeho fotku (u něj Tvoje fotka je schválená), přidá se do tvé crew odkazem (Nový člen crew). Vypni v menu > Upozornění třeba hodnocení a zkus znovu: push ani tečka nesmí přijít.
- Nápad (zapsáno, nestaví se): návrh úpravy cizího spotu (cizí jezdec navrhne opravu názvu, typu, popisu, autor ji schválí jako fotku). Teď jde u cizích spotů jen přidat fotku a nahlásit stav.

## Kontinenty (2026-12-01, do buildu 13)
- [x] Cestovatel česky "kontinent" místo "světadíl", šest kontinentů bez Antarktidy, tabulka zemí zkontrolovaná (hraniční země podle hlavního města), u odznaku Kontinenty přehled, kde už spot mám.
- Ověřeno testy a v simulátoru. TestFlight zvlášť neposíláno, přibalí se k buildu 13. Schéma se nemění.

## Ikonky sportů a jezdci ve vzduchu (2026-12-01, build 12)
- [x] Ikonky sportů podle Krystofa: BMX řídítka, skate kolečka u konců, scoot s menšími kolečky v úrovni desky, MTB = les. Inline beze změny.
- [x] Jezdci na profilovce ve vzduchu: BMX tabletop, skate ollie, scoot grind, inline grind s kolečky, MTB whip.
- Ověřeno v simulátoru (iPhone 17) česky: onboarding, menu s profilovkou (natočené kolo u MTB whip), Účet. 125 unit testů zeleně.
- Druhé kolo po Krystofově náhledu: scoot zpátky ve starém tvaru s menšími kolečky v úrovni desky, jezdec scoot grind, bruslař s kolečky pod botami. Krystof schválil ("Je to good! Jedem").
- Build 12 nahraný do TestFlightu (2026-12-01 kolem 10:13, přes API klíč). Schéma se nemění, Deploy Schema Changes netřeba (kromě pole `avatar` z buildu 11, pokud ještě není).
- **Na telefonu vyzkoušet (Krystof):** sedí řídítka a scoot? Je les u MTB jasný? Čtou se jezdci ve vzduchu i v malém kolečku?

## Level, Úspěchy a profilovka (2026-12-01, build 11, z inboxu po buildu 10)
- [x] Level a body zpátky jako hlavní věc: karta profilu v menu (profilovka, přezdívka, LVL, body, postup), skilltree do stránky Úspěchy, bez barevných kruhů. Level = body za celou dobu, import max 50 bodů. Odznaky s úrovněmi, přejmenované kategorie (Komunita, Cestovatel, Údržbář), Cestovatel podle měst, zemí a světadílů, Zakladatel a Oblíbenec, delší Údržbář, Street knowledge a Sdílení. Žebříček podle nových bodů. Commit fd2de96.
- [x] Profilovka: jezdec na hlavním sportu (5 nových siluet), nebo vlastní fotka z galerie oříznutá do kruhu, jen v mém iCloudu. Commit 6ca3cef.
- [x] Menu: položky jako řádky přes celou šířku místo dlaždic. Seznam má vždy záložku ve vlastní barvě (pevná podle id), crew zůstává oranžová.
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) česky i anglicky: menu s kartou profilu, Úspěchy se všemi kategoriemi (s `-demoTravel` 4 města, 2 země navíc, 2 světadíly), oznámení odznaku a levelu, Účet s výběrem fotky, ořez do kruhu, profilovka v menu. 124 unit testů zeleně (nové: body a levely, strop importu, Cestovatel podle zemí a světadílů, tabulka světadílů, profil s fotkou).
- Build 11 nahraný do TestFlightu (2026-12-01 kolem 08:57, přes API klíč s právy Admin).
- [x] Pole `avatar` u Profile je v produkci (ověřeno `cktool export-schema` 2026-12-01). Původně: **Krystof: Deploy Schema Changes** v kontejneru `iCloud.cz.krechler.spotr` (pozor, ne Bombocut): nové pole `avatar` u typu Profile. Bez toho se v TestFlightu vlastní profilovka neuloží do iCloudu (profil bez fotky funguje). Postup v [app-store.md](app-store.md#inbox-z-buildu-10-schéma).
- Nápady: (obrázek crew hotový 2026-12-01), ikonka jezdce u ostatních v žebříčku (sport do veřejného profilu), město a země u spotu ukázat i na kartě.

## Úspěchy bez retention a legenda (2026-12-01, build 10)
- [x] Legenda barev vlevo dole na mapě, sbalitelná. Commit db78d6c.
- [x] (Opraveno v buildu 11.) Odznaky jako skilltree: 5 větví (Crew, Výjezdy, Údržba, Street knowledge, Sdílení) + Profil, 22 odznaků s vlastními ikonkami, level po větvích, nic neklesá, bez streaků a bez žebříčku za týdny. Koncept a důvody v [decisions.md](decisions.md). Commit d78ca71.
- Ověřeno v simulátoru česky i anglicky: karta profilu se skilltree, stránka Odznaky, úvod po onboardingu, proužek nového odznaku, legenda rozbalená i sbalená. 112 unit testů zeleně (nové: větve, cestování z domova, čerstvá fotka).
- Build 10 nahraný do TestFlightu a zpracovaný u Applu (stav VALID, 2026-12-01 kolem 02:30). Nahrával se přes API klíč, Xcode na Macu teď nemá platné přihlášení k účtu Apple (Xcode > Settings > Accounts, přihlásit znovu, jinak `scripts/testflight.sh` skončí na exportu; s `SPOTR_API_KEY=1` jde nahrát i bez toho).
- **Krystof ráno:** projít koncept v decisions.md (názvy, podmínky), na telefonu menu > Odznaky. Deploy Schema Changes netřeba, schéma se nemění.
- Nápady: odznaky Session a Celá banda ověřit na víc telefonech s crew (počet lidí v crew se bere z iCloudu), "Daleko od baráku" možná podle země místo vzdálenosti.

## Inbox z buildu 7 a 8 (2026-12-01)
- [x] Vlastní ikonky sportů (BMX, skate, scoot, inline, MTB) v onboardingu, Účtu, street knowledge a profilu, onboarding bez Přeskočit. Commit 50ffb31.
- [x] Menu hravě ve stylu mapy: karta profilu (přezdívka, sport, level s postupem, týdny v řadě, místo v žebříčku, odznaky, další odznak), barevné dlaždice v pinech, nastavení nenápadně dole. Commit 480d0e4.
- [x] Jen světlý vzhled (appka, mapa, Sdílet > Spotr). Commit f569e56.
- [x] (Nahrazeno skilltree v buildu 10.) Level podle pravidelnosti: body s týdenním stropem 100 za posledních 52 týdnů, týdny v řadě, žebříček Poslední 4 týdny a Celkem. Pole ve veřejném profilu (xp, recentXP, level, streak) jsou ve vývojovém i produkčním schématu (ověřeno `cktool export-schema`). Commit 6d1a98e.
- [x] (Nahrazeno skilltree v buildu 10.) 18 odznaků jako cesta od snadných (Profil hotový, Sběratel, Bedna za street knowledge, Crew, Porotce, týdny v řadě...), úvod po prvním spuštění, oslava s animací a haptikou. Commit 7bed716.
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) česky i anglicky: onboarding (bez přezdívky a sportu nejde dál), úvod do odznaků po onboardingu, oslava odznaku Bedna, menu s profilem (ukázková data `-demoCommunity`), žebříček s levelem a mřížkou odznaků, světlý vzhled při tmavém režimu telefonu. 114 unit testů zeleně (nové: výpočet levelu, cesta odznaků).
- Build 9 nahraný do TestFlightu (2026-12-01). Schéma (nová pole veřejného profilu) je už v produkci, Deploy Schema Changes netřeba.
- **Na telefonu vyzkoušet (Krystof):** líbí se ikonky sportů (hlavně MTB a skate)? Je karta profilu v menu dost hravá? Dávají smysl jména odznaků a levelů (Nováček, Místňák, Průzkumník, Veterán, OG)?
- Nápady na později: úvod do odznaků s tlačítkem, které rovnou otevře první úkol (třeba výběr spotů do seznamu), odznaky ostatních jezdců v žebříčku (teď jen level), oslava i pro level up.

## Inbox z buildu 5 (2026-12-01)
- [x] Hromadně do seznamu: tlačítko Vybrat spoty nahoře na mapě (ve výřezu / všechny podle filtru), "Do seznamu" u zapnutého filtru, Přidat spoty v detailu seznamu, seznam z importu Google seznamu a My Maps. Commit 06081b3.
- [x] První spuštění: přezdívka a Na čem jezdíš (hlavní a vedlejší sport), v menu > Účet, sporty v profilu v iCloudu. Commit 02ced97.
- [x] Nejlepší doba jako bublinky + vlastní text, převod starého textu při úpravě. Commit 4daba3f.
- [x] Street knowledge: ABD a video party (YouTube a Vimeo s časem), podle sportu, synchronizace s crew. Commit 5ff7889.
- Ověřeno v simulátoru (iPhone 18 Pro Max, iOS 27.2) česky i anglicky, světlý i tmavý režim: výběr 52 spotů na mapě do Praha street (48 přidáno, 4 už tam byly), import tvého seznamu streetovinek se seznamem (47 spotů), onboarding a Účet, převod "večer, víkend, pozor na hlídače po 19:00" na Večer + Víkend + text, karta se street knowledge (Scoot první), odmítnutý Instagram, YouTube s časem z odkazu. 100 unit testů zeleně (24 nových).
- Build 7 nahraný do TestFlightu (2026-12-01, z bc14522, bez crew skupin, ty přijdou v buildu 8 od faze2-crew).
- [x] Deploy Schema Changes (Knowledge, Crew, pole sports a bestTimeTags): Krystof nasadil 2026-12-01 po buildu 8, ověřeno `cktool export-schema --environment production`.
- **Na telefonu vyzkoušet (Krystof):** stačí na Na čem jezdíš pět sportů, nebo chybí nějaký? Sedí bublinky nejlepší doby (chybí třeba "v dešti pod střechou")? Je tlačítko Vybrat spoty nahoře dost jasné? Otevře se video z karty v appce YouTube na správném čase?
- Nápady na později: street knowledge u cizích veřejných spotů (veřejný typ záznamu, fáze 3), sporty ve veřejném profilu a žebříček podle sportu, filtr spotů podle sportu (podle ABD a videí), výběr spotů ťukáním přímo na mapě.

## Vize
Mapa spotů pro BMX, skate, scoot a další street sporty. Spot vznikne z fotky na pár ťuků, má barvu podle typu, po ťuknutí ukáže fotku a popis, jde sdílet jako seznam a appka umí importovat Google mapy. Zdarma, jednoduše, komunitně, bez komerčního záměru. Podrobně v [navrh.md](navrh.md).

## Plán
- **Fáze 0, příprava:** schválení směru, testovací data (Krystofova My Maps mapa, hotovo), ověření limitů CloudKitu.
- **Fáze 1, "Moje mapa":** mapa s barevnými kategoriemi a ikonkami podle přiblížení, vzhled směr Waze (ztlumené Apple Maps + vlastní ikonky a animace), detail s fotkou, spot z fotky (v appce i Sdílet z Galerie), dolaďování pinu na satelitu, import (My Maps KML/KMZ, Google seznam, GPX/GeoJSON/CSV), filtry, navigace. Data jen v telefonu. První TestFlight.
- **Fáze 2, "Crew":** iCloud synchronizace, seznamy, sdílení seznamu odkazem, "Doplň fotky" z galerie k pinům.
- **Fáze 3, "Komunita" (kroky 3.1 až 3.6 hotové 2026-12-01, čeká nasazení a test):** veřejná databáze, hodnocení, zvýraznění Nové a Top, přezdívky, anonymní přidání, body, žebříčky přispěvatelů a odznaky, updaty stavu (stojí / zmetalovaný / zbouraný), nahlašování a moderace, App Store. Vlastnictví spotů (Krystof 2026-11-30): "Upravit" jen u vlastních spotů, u cizích jen "Přidat fotky", autor dostane v appce upozornění a fotku schválí nebo odmítne.
- **Fáze 4, "Otevřená data":** export GeoJSON (ODbL), web pro sdílené seznamy, případně Android.

## Víc fotek najednou (2026-11-30, z inboxu)
- [x] Sdílet > Spotr i + > Z fotek berou až 100 fotek. Otázka "Jeden spot, nebo víc spotů?", u víc spotů seskupení podle polohy do 30 m, kontrola (typ, název, vynechat, rozdělit), přidání fotek k uloženému spotu do 25 m, fotky bez polohy jedna po druhé na ruční umístění. Testy seskupení (8 nových, celkem 33).
- Ověřeno v simulátoru (iPhone 17, iOS 27.2): 8 fotek přes testovací argument `-addPhotos <složka>` (5 spotů podle polohy, 2 druhé úhly, 1 bez polohy, rozdělení skupiny), 4 fotky přes Fotky > výběr > Sdílet > Spotr (2 se přidaly k uloženým spotům, 2 jsou nový spot), 3 fotky jako jeden spot.
- **Na telefonu vyzkoušet (Krystof):** album se spoty > Vybrat > všechny > Sdílet > Spotr. Sedí počet spotů? Spojila appka něco, co nemá, nebo naopak? Kolik fotek najednou ještě projde bez zaseknutí (extension má na telefonu málo paměti, fotky ale jen kopíruje)?
- Nápady na později: doladit pin u už uloženého spotu (teď u víc spotů leží ve středu fotek, tedy kde jsi stál při focení), typ pro všechny spoty v seznamu jedním ťukem, malá mapka u každého spotu v kontrole.

## Přidání spotu: zoom fotky (2026-11-30, z inboxu)
- [x] Velká fotka nahoře v panelu přidání spotu, menší mapa, ťuk na fotku = přes celou obrazovku se zoomem (i v seznamu u víc spotů). Ověřeno v simulátoru v tmavém režimu: přiblížení dvěma prsty, dvojitý ťuk, posouvání přiblížené fotky, zavření tahem dolů, zmenšení fotky při psaní.
- [x] Stejný prohlížeč na kartě spotu (2026-11-30, Krystof z telefonu): ťuk na fotku = přes celou obrazovku, u víc fotek počítadlo "2 / 3". Ověřeno v simulátoru.

## Inbox, druhá dávka (2026-11-30)
- [x] Nový typ Manual pad s ikonkou podle skici.
- [x] Ostatní přejmenované na Random jib, nová ikonka (pneumatika a kámen).
- [x] Seznam z Google Map: typ, název a popis z poznámky, vyhazování z popisu u všech importů.
- [x] Karta spotu: "Vyplněno X z 6", co chybí, tlačítko "Přidat víc informací".
- Ověřeno v simulátoru (iPhone 17): výběr typu se 6 sloupci, import tvého seznamu streetovinek (typ u 27 ze 47), ukazatel na kartě a otevření úpravy. 34 unit testů zeleně.
- **Na telefonu vyzkoušet (Krystof):** přidej spot, karta se otevře s ukazatelem nahoře. Je "Přidat víc informací" dost vidět? Sedí ikonky Manual pad a Random jib?
- Nápad na později: v ukazateli rovnou ťuk na chybějící věc (třeba jen vyhazování) místo celé úpravy. Povrch, krytý a osvětlený do ukazatele, až budou.

## Letecká mapa a pohled z ulice (2026-11-30, z inboxu)
- [x] Tlačítko Mapa / Letecká nad + na hlavní mapě (satelit se jmény ulic), volba se pamatuje.
- [x] Karta spotu: náhled Apple Look Around (jen kde je pokrytí) a tlačítko "Otevřít ve Street View" (Google). Test odkazu (2 nové, celkem 36).
- Ověřeno v simulátoru (iPhone 17): letecká mapa ve světlém i tmavém režimu (shluky, tečky i ikonky čitelné), přepnutí zpět a zapamatování po restartu, karta spotu na Pankráci s Look Around (náhled i přes celou obrazovku), Street View otevřel Google na webu s panoramatem, spot v lese na Boubíně bez náhledu, jen s tlačítkem Street View.
- V simulátoru se náhled Look Around poprvé jednou ukázal černý a vykreslil se až po otevření přes celou obrazovku. U druhého spotu (Modrava) naskočil hned. **Na telefonu vyzkoušet (Krystof):** ukáže se náhled v kartě hned? Otevře tlačítko Street View appku Google Maps?

## Anglická verze (2026-11-30, z inboxu)
- [x] Celá appka i Sdílet > Spotr anglicky, čeština zůstává. Telefon v češtině = česky, jinak anglicky (Spotr je celoevropský). Texty jsou v `Shared/Localizable.xcstrings`, hláška k poloze a typy souborů v `Spotr/InfoPlist.xcstrings`. Počty se skloňují v obou jazycích (1 photo / 2 photos, 1 fotka / 2 fotky / 5 fotek).
- [x] Import: typ a vyhazování z poznámky dál česky, přibyla anglická slova. Testy na češtinu i angličtinu (7 nových, celkem 40).
- [x] Anglické texty pro TestFlight a obchod v [app-store.md](app-store.md) (popis bety, co testovat, subtitle, popis, klíčová slova).
- Ověřeno v simulátoru (iPhone 17) anglicky i česky: mapa a filtr, přidání spotu, víc fotek najednou (otázka, kontrola, tlačítko s počtem), karta spotu a úprava, import a kontrola importu, Sdílet > Spotr z appky Fotky (i s telefonem přepnutým do češtiny).
- **Na telefonu vyzkoušet (Krystof):** Nastavení > Spotr > Jazyk (iOS umí přepnout jazyk jen pro jednu appku) > English. Zní ti anglické názvy typů dobře (Ledge, Hubba, Handrail, Bust)?
- Co appka sama pojmenuje (návrh názvu spotu, ukázkové spoty, zdroj importu), zůstane v jazyce, ve kterém to vzniklo. Přepnutím jazyka se to nepřeloží.
- Zbývá: zásady soukromí (`docs/privacy.md`) jsou jen česky, pro App Store v angličtině budou potřeba anglicky (stačí před externí betou).

## Inbox z prvního TestFlightu (2026-11-30)
- [x] Lišta nahoře bez posouvání: menu vlevo, letecká mapa a filtr (trychtýř s počtem) vpravo, všechny typy jako malé ikonky v jednom řádku. "Zobrazeno X z Y, Zrušit filtr" zůstává.
- [x] Celý filtr bez kategorií: mřížka všech typů s ikonkou a počtem, Jen moje, zdroje. Testy filtru přepsané.
- [x] Burger menu: Import mapy, O appce, Zásady soukromí. Místo pro Účet a Crew (fáze 2 je přidá jako první sekci, v `Spotr/App/AppMenu.swift`).
- [x] Přepínač mapa / letecká nahoře vedle filtru.
- [x] Přidání spotu bez polohy: hledání místa s návrhy při psaní, po výběru přiblížení. Panel se ťukem nebo posunem mapy zmenší, ťukem zvětší.
- [x] Podrobnosti rovnou při přidávání (i u víc fotek), ukazatel vyplnění pořád vidět, nikde "nepovinné".
- [x] Nové typy Curved wallride a Drop (ikonky, model, filtr, odhad z názvu, oba jazyky). Testy (celkem 44).
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) anglicky i česky, světlý i tmavý režim: lišta a filtr (Rail 47 z 467), celý filtr, menu a O appce, import z menu, letecká mapa z horního tlačítka, přidání z fotky s polohou (typ, popis, vyhazování, uložení, karta), fotka bez polohy (hledání "Letenska plan", návrhy, přiblížení, zmenšení a zvětšení panelu), víc fotek (3 fotky = 2 spoty, rozbalené podrobnosti).
- **Na telefonu vyzkoušet (Krystof):** vejdou se ikonky typů v liště a dají se trefit prstem? Je trychtýř jasný? Je formulář přidání spotu přehledný, nebo je ho moc? Zmenšuje se panel při posunu mapy tak, jak chceš?
- Nápady na později: v ukazateli vyplnění ťuk na chybějící věc rovnou skočí na pole. Typ pro všechny spoty v seznamu víc fotek jedním ťukem.

## Inbox z buildu 3 (2026-11-30)
- [x] Řádek malých ikonek typů pod lištou pryč, typy jen v trychtýři.
- [x] Ukázkové spoty pryč: nová instalace je nemá, stará je při spuštění smaže (vlastní a importované zůstávají, ukázkový spot s přidanými fotkami se stane vlastním). "Jen moje" ve filtru schované, bez ukázkových spotů nic neskrývalo. V simulátoru jdou vrátit `-sampleSpots`. Test mazání (celkem 45).
- [x] Burger menu vyjede zleva přes celou obrazovku, zavírá se křížkem nebo tahem doleva. Import, O appce a Zásady soukromí fungují dál.
- [x] Přepínač mapy: složená mapa ve stejné barvě jako trychtýř, při letecké mapě plná ikonka, žádná modrá.
- [x] Menu: Jazyk (ukazuje aktuální jazyk) otevře Spotr v Nastavení iPhonu, popisek kde volba je.
- [x] Build 4 v TestFlightu (zpracovaný, VALID).
- Ověřeno v simulátoru (iPhone 17, iOS 27.2) česky i anglicky, světlý i tmavý režim: mapa bez řádku ikonek, menu (otevření, O appce a zpět, zavření křížkem i tahem, import z menu), přepínač mapy v obou stavech, Jazyk otevře Nastavení. Mazání ukázkových spotů u staré instalace na druhém simulátoru (60 ukázkových, po spuštění 0). Čistá instalace a import tvé mapy a seznamu streetovinek bez nabídky mazání ukázkových spotů.
- Simulátor po ťuku na Jazyk otevře jen hlavní stránku Nastavení, ne rovnou Spotr (zkoušeno i s vlastní stránkou appky v Nastavení, beze změny). **Na telefonu vyzkoušet (Krystof):** menu > Jazyk. Otevře se rovnou Spotr s volbou Jazyk? Když jen hlavní Nastavení, napiš do inboxu.
- **Na telefonu vyzkoušet (Krystof):** zmizely ukázkové spoty a zůstaly tvoje? Jde menu zavřít tahem doleva pohodlně?

## Odpovědi od Krystofa (2026-11-30)
- "Jen moje" = spoty, které jsem přidal já jakýmkoli způsobem (v appce i importem). Tak to už funguje, popisek upřesněný.
- Filtr si appka pamatuje i po zavření: hotovo.
- Pracovní ikona zatím dobrá. Karta na půl obrazovky s fotkou nahoře je dobrá.
- [x] Skateparky při importu ignorovat (2026-11-30): poznají se podle názvu, popisu a vrstvy, ve výchozím stavu se neimportují, skupina skoro celá ze skateparků má výchozí Neimportovat.
- [ ] **Duplicity mezi lidmi:** když spot přidává víc lidí, appka podle polohy nabídne okolní už přidané spoty s otázkou "Není to jeden z těchhle?" a možností přidat fotku k existujícímu spotu. Nápad, zatím nestavět. Hodí se už při přidávání ve fázi 1 (Pin na mapě, Z fotky, Sdílet > Spotr) a hlavně ve fázi 3 s komunitou.

## Otevřené otázky
- Krok 1.4: hodí se ti, že appka typ pozná z názvu spotu (rail, ledge, stairs...)? Na tvé mapě to vyšlo u 400 ze 430.
- Krok 1.3: stačí "Pin na mapě" a "Z fotky" pod jedním tlačítkem +, nebo chceš "Z fotky" na jeden ťuk (a pin bez fotky schovat jinam)?
- Krok 1.3: když nevybereš typ, spot se uloží jako "Random jib" (dřív Ostatní). Chceš radši, aby výběr typu byl povinný?
- Krok 1.2: stačí jako "štítky" typy spotu, nebo chceš i vlastní štítky (třeba "krytý", "osvětlený", "hladký povrch")? Zatím jsou jen typy, povrch, krytý a osvětlený jsou v backlogu.
- Licence dat o spotech: návrh ODbL (jako OpenStreetMap)
- Jméno do App Storu: přesně "Spotr" je obsazené (ověřeno 2026-11-30), návrhy v `docs/app-store.md`.

## Backlog nápadů
- Úplně vlastní vzhled mapy (MapLibre + OpenFreeMap, zdarma), pokud ztlumené Apple Maps nebudou stačit
- "Hot" spoty (hodně aktivity za týden)
- "Doplň fotky" k pinům bez fotky (fáze 2)
- Import cizí mapy s fotkami (BCN apod.), u cizích fotek upozornit na autorská práva
- Detail spotu: povrch, krytý, osvětlený (vyhazování a nejlepší doba jsou hotové v 1.2)
- Přeřazení fotek u spotu
- Inspirace: CityLegends (pěkně udělané, ale paywall), Vienna Spotmap (My Maps s legendou barev)
