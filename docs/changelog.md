# Changelog

Co uvidí uživatelé. Nejnovější nahoře. Bez emoji, odrážky "-".

## Spotr 1.2.1 (větev `v1.2`, build 50, 2026-12-24)
Verze 1.2 vychází v App Storu s buildem 45 (vycentrování, swipe mezi spoty, přebití filtru fotek, oprava mazání fotek). Všechno, co přibylo v buildu 46, vychází jako 1.2.1, od 2026-12-24 s buildem 50: kód buildu 46 (build 47 byl stejný, jen číslo verze), z buildu 48 spoty komunity i z oddálené mapy a skateparky a pumptracky v Cestovateli, v buildu 49 opravy z auditu, v buildu 50 opravy z jejich kontroly. Podrobně níž.

What's New 1.2.1 (v App Store Connect):
- CZ: NOVĚ: Tlačítko Moje poloha ukáže, kde jsi a kam se díváš. Vidíš u spotu chybu? Navrhni úpravu: autor ji jedním ťuknutím přijme, a když 7 dní nereaguje, rozhodne moderace. Přijatý návrh ti dá body. LÉPE: Spoty komunity se načtou i při oddálené mapě a vidíš, když se stahují. Rychlejší a plynulejší mapa, menší mezipaměť komunity a tlačítko na její vyčištění v Účtu. Opravy: fotky u spotů komunity, spolehlivější zveřejňování spotů.
- EN: NEW: The My Location button shows where you are and which way you're facing. Spotted a mistake on a spot? Suggest an edit: the author accepts it with one tap, and if they don't answer in 7 days, the moderators decide. Accepted edits earn you points. IMPROVED: Community spots now load when you zoom out, and you can see when they're loading. Faster, smoother map, a smaller community cache and a button to clear it in Account. Fixes: photos on community spots, more reliable spot sharing.

## Spotr 1.2.1: opravy z kontroly auditu, crew a zveřejňování (2026-12-24, build 50)
OPRAVENO
- Spot kamaráda z crew už nikdo jiný nezveřejní ani mu nezruší zveřejnění. Dřív mohl zakladatel crew v Upravit zveřejnit kamarádův spot a tlačítko Stop u zveřejnění viděl každý člen crew. Teď to jde jen u spotů, které jsi přidal ty.
- Zveřejněný spot, o kterém telefon neví, že je nový (třeba ho zveřejnil jiný telefon), jde ke kontrole moderátorovi, když ještě není ve veřejné databázi. Dřív mohl jít ven bez kontroly.
- Každá fotka, která se kvůli slabému signálu nestáhla, se zkusí znovu sama. Dřív jen ta první, ostatní až po návratu do appky.
- Nový spot s fotkou nebo videem, které nejde připravit pro komunitu (poškozený nebo chybějící soubor), už nečeká na nahrání navždy. Po třech neúspěšných pokusech se fotka vynechá a zůstane jen u tebe, karta řekne kolik. Když nezbude žádná fotka, spot nejde ven a karta napíše proč: přidej jinou fotku a zveřejni ho znovu.
- Přebitá fotka (Je to spot, poslat ke schválení), která se nenahrála, se zkusí znovu sama.
- Vnitřní chyba serveru při zveřejnění už nepošle nový spot ven bez kontroly moderátora.

## Spotr 1.2.1: opravy z auditu, fotky komunity, zveřejňování a moderace (2026-12-23, build 49)
OPRAVENO
- Fotky u cizího spotu už nezůstanou šedé, když kartu otevřeš hned po spuštění Spotru, než se stáhnou spoty komunity.
- Fotka nebo video, které se kvůli slabému signálu nestáhly, se zkusí znovu samy po chvíli a hned po návratu do appky. Dřív zůstaly šedé až do zavření appky.
- Zveřejněný spot a street knowledge se po neúspěšném nahrání (slabý signál) nahrají samy, po chvíli a po návratu do appky. Dřív až po další úpravě nebo novém spuštění. Dokud spot ve veřejné databázi není, karta píše Čeká na nahrání.
- Veřejný spot kamaráda z crew už tvůj telefon nebere jako svůj: nezkouší ho nahrát, nepočítá ho v Účtu mezi nenahranými a nikdy ho ve veřejné databázi nepřepíše ani nesmaže. Nahrává ho jen telefon toho, kdo ho přidal.
- Nový spot jde ke kontrole moderátorovi správně i tehdy, když se nějaká fotka napoprvé nenahraje. Dřív mohl jít ven bez kontroly.
- Výpadek sítě při zveřejnění už nepošle spot bez kontroly moderátora.

## Spotr 1.2.1: opravy z auditu, import, Upravit a víc spotů najednou (2026-12-23, build 49)
OPRAVENO
- Import mapy už nesloučí tvoje místo do cizího veřejného spotu, který je do 25 m. Dřív byla výchozí volba Sloučit, tvůj popis a fotky se pak při dalším stažení spotů komunity přepsaly a místo chybělo v Moje importy. Teď se z něj stane tvůj vlastní nový spot. Slučování s tvými spoty funguje dál.
- Uložení v Upravit už nesmaže fotky, které ke spotu přibyly, zatímco byla úprava otevřená (třeba se dostahovaly fotky z importu, přišly od crew nebo z tvého druhého telefonu). Dřív zmizely i v iCloudu a u celé crew. Smažou se jen fotky, které v úpravě odebereš.
- Přidání víc spotů najednou už nepíše, že spoty bez popisu zůstanou rozpracované jen u tebe. Popis není povinný, takže se spoty zveřejní jako každý jiný hotový spot (když nezapneš Nesdílet veřejně).

## Spotr 1.2.1: spoty komunity i z oddálené mapy (build 48, 2026-12-22)
OPRAVENO
- Spoty komunity se načtou i při oddálené mapě. Dřív se stahovaly jen zblízka (výřez asi 35 km), takže kdo projížděl mapu z dálky, třeba z Prahy do Brna nebo do Maroka, nové spoty od ostatních vůbec neviděl. Teď se stáhne celý výřez: celá republika, Evropa i svět, z dálky jako bubliny, napřed to, co je uprostřed obrazovky.
- Když se spoty komunity stahují, ukáže se nahoře pod lištou malý štítek Načítám spoty komunity… Když se stažení nepovede, štítek řekne Spoty komunity se nenačetly a ťuknutím to jde zkusit znovu (a appka to zkouší i sama). Hláška Přibliž mapu pro komunitní spoty je pryč.
- Co je na mapě zrovna vidět, se z mezipaměti komunity nemaže.

## Spotr 1.2.1: skateparky a pumptracky v Cestovateli (2026-12-22, build 48)
ZMĚNA
- Skateparky a pumptracky, které přidáš v appce s vlastní fotkou, se teď počítají do odznaků Cestovatel (Z galerie, Tour, Za hranicemi, Kontinenty). Park v jiné zemi nebo na jiném kontinentu ti dá Za hranicemi a nový kontinent stejně jako street spot. Parky z importu dál ne. Odznaky se po aktualizaci přepočítají samy a nová úroveň se ukáže hned po spuštění.
- Ostatní odznaky (5 z 5, Na mapě, Top spot) a body za parky zůstávají beze změny.

## Spotr 1.2.1: oprava sekání a mezipaměti (build 46, 2026-12-19)
OPRAVENO
- Spotr se už neseká u jezdců s hodně veřejnými spoty. Po každém uložení (i po stažení spotů komunity na mapě) appka kontrolovala všechny tvoje veřejné spoty a u každého načítala celou databázi, se stovkami spotů to zaseklo telefon na dlouhé desítky vteřin a víc. Teď kontrola projde jen spoty, které se opravdu změnily, a stažení spotů komunity nic dalšího nespouští.
- Stažení spotů komunity na mapě už nepřepisuje spoty, které se nezměnily, a nenačítá kvůli tomu celou databázi.
- Spotr zabírá v telefonu méně místa. Cizí veřejné spoty a jejich fotky se dřív ukládaly navždy. Teď Spotr sám smaže oblasti, které jsi 30 dní neviděl (a nad 40 naposled viděných), a stáhne je znovu, až se tam podíváš. Poprvé po aktualizaci smaže starou mezipaměť. Tvoje spoty, fotky, seznamy, crew a hodnocení zůstávají, cizí spot v tvém seznamu nebo s tvým hodnocením, street knowledge nebo fotkou taky.
- Menu > Účet: nová sekce Místo v tomto iPhonu (tvoje fotky a videa, mezipaměť komunity, databáze spotů, mezipaměť systému, celkem) a tlačítko Vyčistit mezipaměť komunity.

What's New (návrh):
- CZ: Rychlejší appka s hodně spoty a méně místa v telefonu: staré spoty a fotky od ostatních se mažou samy.
- EN: Faster with lots of spots and lighter on storage: old spots and photos from other riders are cleared automatically.

## Spotr 1.2.1: Navrhnout úpravu a Moje poloha (build 46, 2026-12-18)
- Navrhnout úpravu cizího spotu. Na kartě cizího veřejného spotu je nad Nahlásit nový řádek Navrhnout úpravu. Otevře se formulář s dnešními údaji spotu: opravíš název, typ a další typy, popis, nejlepší dobu, vyhazování, údaje o parku nebo posuneš pin (nejvýš o 150 m), můžeš připsat krátké proč a pošleš. Jde jen to, co se změnilo, vždy pod tvou přezdívkou. Na kartě pak vidíš Tvůj návrh čeká na autora a návrh jde stáhnout.
- Autor spotu dostane upozornění Návrh úpravy a na kartě svého spotu řádek Návrh úpravy od … Náhled ukáže starou hodnotu přeškrtnutou a novou zeleně, u polohy mapku se dvěma piny a o kolik se pin posouvá. Přijmout změní spot všem, jako by ho upravil sám. Odmítnout nechá spot, jak je, a jde k tomu rovnou zablokovat jezdce. Co autor mezitím změnil sám, zůstane jeho.
- Když autor 7 dní nereaguje, návrh přijde do Moderace jako karta Návrh úpravy. Role Moderator ho hned schválí (změna se zapíše do spotu všem, i na webu) nebo zamítne. Jezdci s LVL 21+ hlasují jako u nových spotů: po 48 hodinách rozhodne většina, remíza čeká na moderátora. Návrh schválený hlasy zapíše appka autora, nebo moderátor jedním ťuknutím (karta Schváleno hlasy). Počet návrhů je vidět na kartě Moderace a moderátorům přijde upozornění Návrh úpravy ke kontrole.
- Navrhovatel dostane upozornění Tvůj návrh úpravy prošel nebo neprošel (i když rozhodla moderace) a autor spotu Komunita upravila tvůj spot, když změnu schválila moderace.
- Body: přijatý návrh úpravy = 2 body, celkem nejvýš 100 bodů. Za odmítnuté, nerozhodnuté a zastaralé návrhy body nejsou. Pravidlo je v Úspěších pod Za co jsou body.

What's New (návrh):
- CZ: Vidíš u spotu chybu? Navrhni úpravu: autor ji jedním ťuknutím přijme, a když 7 dní nereaguje, rozhodne moderace. Přijatý návrh ti dá body.
- EN: Spotted a mistake on a spot? Suggest an edit: the author accepts it with one tap, and if they don't answer in 7 days, the moderators decide. Accepted edits earn you points.
- Nové tlačítko Moje poloha vpravo dole nad +. První ťuknutí ukáže na mapě modrou tečku tam, kde stojíš, a mapa jede za tebou. Druhé ťuknutí přidá směr pohledu: mapa se otáčí podle toho, kam se díváš, a u tečky je kužel směru. Třetí ťuknutí vrátí sever nahoru. Když mapou posuneš prstem, otevřeš spot nebo něco hledáš, mapa za tebou přestane jet a tečka zůstane.
- Poloha se jen ukáže na mapě, nikam se neukládá ani neposílá. Když ji Spotr nemá povolenou, tlačítko je přeškrtnuté a po ťuknutí vysvětlí, jak ji zapnout, s tlačítkem Otevřít Nastavení.

What's New (EN, návrh):
- New My Location button: see where you are on the map, and with a second tap which way you are facing.

## Spotr 1.2 (větev `v1.2`, build 45, v App Storu jako 1.2, 2026-12-17)
- Filtr fotek jde přebít: když Spotr řekne, že fotka nevypadá jako spot, a ty víš, že je (třeba spot uvnitř, který vypadá jako byt nebo kancelář), ťukni na Je to spot, poslat ke schválení. Fotka zůstane u spotu a než bude veřejná, podívá se na ni moderátor. Platí při přidání spotu, při víc spotech najednou, v Upravit, u Přidat fotky na kartě i u fotky ke spotu od někoho jiného (tam ji zkontroluje autor spotu a moderátor). Screenshot přebít nejde.
- Nový spot s přebitou fotkou čeká na schválení jako spot se spornou fotkou. Fotka přidaná k tvému už schválenému spotu se ostatním ukáže až po schválení moderátorem, spot mezitím zůstává vidět se starými fotkami. Když ji moderátor zamítne, zůstane jen u tebe a přijde upozornění.
- Moderátoři (role Moderator) mají v Moderaci novou kartu Fotka ke kontrole: co si myslel filtr a že jezdec říká, že je to spot. Fajfka fotku pustí, křížek zamítne s důvodem.
- Mazání fotek v Upravit: fotka smazaná křížkem a uložená se už nevrátí, ani když se spot zrovna synchronizuje s iCloudem. U zveřejněného spotu zmizí i z komunity. Křížek v rohu fotky má větší plochu na ťuknutí a nikdy se nepere s podržením pro pořadí. Přidat fotky v Upravit funguje dál (tlačítko Přidat za fotkami).

What's New (EN, návrh):
- Photo filter got it wrong? Tap "It's a spot, send for review" and a moderator checks the photo.
- Deleting photos in Edit is reliable: a deleted photo no longer comes back from iCloud.

## Spotr 1.2 (větev `v1.2`, build 44, 2026-12-13)
- Po ťuknutí na spot se mapa posune tak, aby byl pin uprostřed volné mapy nad kartou, ne bokem nebo pod lištou nahoře. Přiblížení se nemění. Platí i pro spot ze seznamu spotů na jednom místě, z upozornění, z odkazu a po uložení nového spotu. Po vytažení karty nahoru a zpět se pin vycentruje znovu.
- Swipe mezi spoty: na otevřené kartě posuneš prstem doleva a přijede další spot z okolí, doprava se vrátíš. Mapa se na každý spot posune sama. Pořadí je od spotu, na který jsi ťukl: nejbližší, druhý nejbližší a dál (nejvýš 50 spotů). Bere jen spoty, které jsou podle filtru vidět na mapě, i seznam nebo crew na mapě.
- Swipe po fotce u spotu s víc fotkami dál listuje fotky. Jinde na kartě přepne spot. Spot s jednou fotkou přepne i swipe po fotce.
- Když poprvé otevřeš spot a v okolí jsou další, karta po vteřině krátce vyjede do strany a ukáže kraj další karty, ať je jasné, že jde posunout. Jen jednou.

What's New (EN, návrh):
- Tap a spot and the map centers it above the card.
- Swipe the spot card left or right to jump to the nearest spots around.

## Web Spotru: satelit, výšky a 3D (2026-12-14)
- Přepínač podkladu vpravo dole nad plus a mínus: Mapa, Satelit a Výšky, jako v appce. Prohlížeč si volbu pamatuje.
- Satelit se jmény ulic a míst. V Česku a Rakousku ostré letecké snímky, jinde ve světě méně ostré snímky ze satelitu Sentinel-2.
- Výšky: barevná výšková mapa od nejnižšího (modrá) po nejvyšší místo ve výřezu (červená), vlevo dole legenda s metry.
- 3D pro Mapu i Satelit: na počítači drž kolečko myši (nebo pravé tlačítko) a táhni, do stran mapa otáčí, nahoru a dolů sklápí. Na mobilu dvěma prsty. Ve 3D jsou vidět kopce a u Mapy i budovy. Kompas vrátí mapu na sever a naplocho, skoro plochá mapa se po puštění sama dosklopí.

## Web Spotru: mapa spotů, hledání (2026-12-13)
- Hledání vlevo nahoře: spoty podle jména a místa (adresy, ulice, města, parky, bez obchodů a firem). Napřed místa poblíž mapy.
- Hledání a Filtr jsou vlevo nahoře nad oknem filtru a kartou spotu.
- Okno filtru: křížek je rovně a uprostřed kolečka, tlačítka Zrušit filtr a Hotovo jsou vždy dole, i když se seznam typů scrolluje.
- Skate/bikepark jako v appce 1.1: skateparky i bikeparky jsou jeden typ, ve filtru Skate/bikeparky.
- Fotka na celou obrazovku je vždy celá, i svislá (dřív se ořízla). Mezi fotkami jde listovat šipkami na obrazovce, šipkami na klávesnici a na mobilu přejetím prstem, dole je počítadlo 2 / 3.

## Web Spotru: mapa spotů (Web 1.0, 2026-12-13)
- Nová mapa spotů v prohlížeči na krechkry.github.io/spotr/map, na mobilu i na počítači. Jen prohlížení, přidávat spoty, fotky, hodnocení a stav jde v appce Spotr.
- Z dálky shluky s barvami typů jako v appce, blíž tečky a ikonky typů. Ťuknutí na shluk mapu přiblíží.
- Filtr: Skateparky, Pumptracky, Street spoty a jednotlivé typy, jako v appce. Prohlížeč si výběr pamatuje.
- Karta spotu: fotky (veřejné verze s rozmazanými obličeji), název, typy, stav, hodnocení, popis, nejlepší doba, vyhazování, u parků krytý, zdarma, otevírací doba, web a adresa. Kdo spot zveřejnil, jen když nebyl anonymní. Navigace v Apple a Google Mapách, Sdílet odkazem na spot, Otevřít ve Spotru.
- Výrazné tlačítko Přidávej spoty v appce Spotr na App Store. Na úvodní stránce nové tlačítko Mapa spotů v prohlížeči.
- Česky nebo anglicky podle prohlížeče, i názvy na mapě. Žádné přihlášení, žádné cookies ani sledování.

## Web Spotru (2026-12-12, hned živě, bez nového buildu)
- Pozvánka do crew: když se po ťuknutí na Otevřít ve Spotru nic nestane (prohlížeč uvnitř Instagramu, Messengeru a dalších appek), stránka ukáže, co dál: Otevřít v Safari, Zkopírovat odkaz a návod. V Safari bez Spotru nabídne App Store.
- Tlačítko Stáhnout z App Storu na pozvánce i na hlavní stránce. Zmínka o betě je pryč.
- Odkaz bez kódu pozvánky jasně řekne, co udělat, a už nevypadá jako červené tlačítko.
- Náhled odkazu na spot a pozvánky do crew už nemá napevno adresu bez spotu nebo kódu. Když se i tak otevře neúplný odkaz, stránka poradí ťuknout na samotný odkaz ve zprávě, ne na náhled pod ním.
- Stránka spotu umí nový krátký odkaz na veřejný spot (posílá ho Spotr 1.1). Dřívější dlouhé odkazy fungují dál.

## Spotr 1.1 (větev `v1.1`, build 43, 2026-12-13)
- Krátká videa ze spotu: ke spotu jdou přidat nejvýš 2 videa po 8 sekundách, v 720p a bez zvuku. Video je mezi fotkami: na kartě spotu hraje samo potichu dokola, ťuknutí ho otevře přes celou obrazovku. Pořadí fotek a videí jde měnit podržením prstu, video může být i titulní.
- Videa se vybírají ve stejné galerii jako fotky: při přidání spotu, na kartě (Přidat fotky) a nově i v Upravit. U karty spotu jsou nahoře fotky a videa natočená přímo tam. U videa v galerii je vidět jeho délka.
- Delší video si zkrátíš: rámeček 8 sekund posuneš po pásu snímků a nahoře se vybraný úsek přehrává dokola.
- Spot jde založit i z videa s polohou, stejně jako z fotky.
- Videa jdou stejnou cestou jako fotky: do tvého iCloudu, do crew i do komunity (k tvému veřejnému spotu, nebo jako návrh autorovi cizího spotu). Ve veřejné verzi jsou rozmazané obličeje v každém snímku, filtr zkontroluje pár snímků z videa a sporné video uvidí moderátor. Video jde nahlásit stejně jako fotku.
- Ve videu nikdy není zvuk ani poloha, ukládá se jen nová kopie vybraného úseku.
- Odkaz na jedno místo z Google Map nebo Apple Map (ne seznam) udělá nový spot: v + > Import mapy ho vlož, nebo v mapách ťukni na Sdílet > Spotr. Otevře se přidání spotu s pinem přímo na místě, satelit přiblížený a název předvyplněný jménem místa. Doplníš fotku, typ a uložíš jako obvykle. Když tam už spot je, Spotr se napřed zeptá Není to tenhle spot?
- Funguje i se zkráceným odkazem (maps.app.goo.gl), s odkazem jen se jménem nebo adresou, s pinem bez jména, s geo: odkazem a se souřadnicemi v textu (třeba 50.0875, 14.4213 nebo 50°05'15"N 14°25'17"E).
- Sdílet > Spotr s odkazem na My Maps nebo na seznam z Google Map otevře import. Z odkazu, ve kterém není poloha, ukáže Spotr hlášku, co sdílet.
- Sdílet u spotu posílá odkaz do Spotru, ne do map. Kdo má Spotr, tomu se spot otevře rovnou v appce. Kdo ho nemá, uvidí stránku s tlačítkem do App Storu, u soukromého spotu i s názvem, typem a malým odkazem do Apple Map a Google Map.
- Odkaz na veřejný spot je krátký (od buildu 43): místo dlouhé adresy s názvem a polohou jen krátký kód. Dřív poslané dlouhé odkazy fungují dál.
- Když se otevře odkaz bez spotu nebo bez kódu pozvánky (třeba náhled pod odkazem v Messengeru), Spotr poradí ťuknout na samotný odkaz ve zprávě (od buildu 43).
- Veřejný spot z odkazu otevře svoji kartu a mapa se na něj posune, i když ho v telefonu ještě nemáš. Smazaný, skrytý nebo neschválený spot se neukáže, jen hláška proč.
- Soukromý spot a spot z crew pošle jen název, typ a místo: žádné fotky, jméno ani crew. Kamarádovi se otevře přidání spotu s vyplněným místem, názvem a typem a zapnutým Nesdílet veřejně. Uložit si ho může i bez fotky. Když tam spot už má, Spotr se napřed zeptá Není to tenhle spot?
- Pozvánka do crew se otevře rovnou ve Spotru, bez zastávky na stránce v prohlížeči.
- Moderace: když není co schvalovat nebo je hotovo, zmizí dole křížek i fajfka a zůstane jen zpráva uprostřed. Poslední rozhodnutí jde po dokončení ještě vrátit malým Zpět pod zprávou.
- Moderace (od buildu 42): swipe doleva a doprava jen listuje fotkami a videi, nic neschválí ani nezamítne. Rozhoduje se jen tlačítky dole.
- Moderace po fotkách (od buildu 42): u nového spotu se napřed rozhodne o každé fotce a videu zvlášť (nahoře Fotka 2 ze 3, po rozhodnutí sama další), pak o celém spotu. Je vidět, která fotka projde a která ne, Zpět vrací i rozhodnutí o fotce. Spot s jednou fotkou má jen jeden krok.
- Zamítnutá fotka se nezveřejní, spot může projít s ostatními. Když neprojde žádná, neprojde ani spot. U hlasů od LVL 21 rozhoduje i u fotek většina po 48 hodinách.
- Autorovi zamítnutá fotka zůstane v telefonu se štítkem Vidíš ji jen ty a přijde mu upozornění. Sama se už nikdy nezveřejní.
- Skate/bikepark (od buildu 42): skateparky a bikeparky jsou jedna kategorie a jeden typ. Bikepark už není pod Pumptracky. Dřív uložené bikeparky se přesunou samy, nic není potřeba dělat. Dirt jumpy z importu a z nabídky Je to …? jsou pod Pumptracky > Hlína.

What's New (EN):
- Spot videos: add up to 2 short videos to a spot, 8 seconds each, 720p, no sound.
- Videos play silently on the spot card, tap for full screen.
- Pick videos in the same gallery as photos, also in Edit, and trim longer ones to 8 seconds.
- Start a new spot from a video with location, just like from a photo.
- Videos go to your crew and the community too, with faces blurred.
- Share a single place from Google Maps or Apple Maps to Spotr, or paste the link in Import map, and it opens a new spot right there.
- Share a spot and your friends open it right in Spotr, not in a maps app.
- Friends without Spotr see a simple page with a link to the App Store.
- Private and crew spots share only the name, type and place. Your friend can save the spot to their own map, even without a photo.
- Crew invites open right in Spotr.
- New spots are checked photo by photo. One bad photo no longer holds back the whole spot.
- Skateparks and bikeparks are now one category: Skate/bikepark.

Co je nového (CZ):
- Videa ze spotu: ke spotu přidáš až 2 krátká videa, každé 8 sekund, 720p, bez zvuku.
- Video na kartě spotu hraje samo potichu, ťuknutím ho zvětšíš.
- Videa vybereš ve stejné galerii jako fotky, i v Upravit, a delší zkrátíš na 8 sekund.
- Spot založíš i z videa s polohou, stejně jako z fotky.
- Videa jdou i do crew a do komunity, s rozmazanými obličeji.
- Místo z Google Map nebo Apple Map pošli přes Sdílet > Spotr, nebo vlož odkaz v Import mapy, a otevře se nový spot přímo na něm.
- Nasdílej spot a kamarádům se otevře rovnou ve Spotru, ne v mapách.
- Kdo Spotr nemá, uvidí jednoduchou stránku s odkazem do App Storu.
- Soukromý spot a spot z crew pošle jen název, typ a místo. Kamarád si ho uloží na svoji mapu, i bez fotky.
- Pozvánka do crew se otevře rovnou ve Spotru.
- Nové spoty se kontrolují fotku po fotce. Jedna špatná fotka už nezdrží celý spot.
- Skateparky a bikeparky jsou jedna kategorie: Skate/bikepark.

## Spotr 1.0.1 (build 38, 2026-12-08)
- Street knowledge v Upravit jde zase upravit: ťuknutí na zápis ABD nebo video partu (i na Přidat ABD nebo video part) otevře úpravu, dřív jen zavřelo celou úpravu spotu. V úpravě zápisu je nově Smazat ABD / Smazat video part. U veřejného spotu se tvůj zápis upraví nebo smaže i pro ostatní.
- Na kartě spotu mají tvoje zápisy street knowledge tužku, upravit a smazat je jde i bez podržení prstu.
- Vybraný spot na mapě: když je otevřená karta, pin spotu se lehce zvětší a je navrch, ať je jasné, který spot to je. Po zavření karty se vrátí. Platí i pro tečku a pro spot vybraný ze seznamu "spoty na stejném místě".
- Import mapy: vrstvy dostanou typ podle svého jména (Rails = rail, Ledges = ledge, Transitions = transition). Vrstva bez jasného jména ukáže "Podle jména": každý spot dostane typ podle svého jména. Dřív všechny vrstvy začínaly na Random jib.
- Přidání spotů z fotek si pamatuje, kde jsi skončil: galerie se zeptá "Pokračovat, kde jsi skončil?" a posune se k poslední přidané fotce (i tlačítkem nahoře). Datum se pamatuje jen v telefonu. Spotr k tomu poprvé vysvětlí a požádá o přístup k fotkám, kdo ho nedá, má systémový výběr jako dřív.
- Přidat fotky na kartě spotu ukáže nahoře fotky vyfocené kousek od spotu, pod nimi celou galerii. Fotky přidané z karty k tvému spotu projdou stejnou kontrolou jako v Upravit (Tohle nevypadá jako spot: Odebrat, nebo Přidat jen pro mě).

What's New (EN):
- Fixed: editing street knowledge. Tap an ABD or video part to edit or delete it, also at community spots.
- The spot you opened is bigger on the map, so you always know which one it is.
- Map import: each layer gets a type from its name (Rails = rail), or "By name" for every spot.
- Adding spots from photos picks up where you left off in your gallery.
- Add photos on a spot shows photos taken right there first.

Co je nového (CZ):
- Oprava: úprava street knowledge. Ťukni na ABD nebo video part a uprav ho nebo smaž, i u komunitních spotů.
- Otevřený spot je na mapě větší, ať víš, který to je.
- Import mapy: každá vrstva dostane typ podle jména (Raily = rail), nebo "Podle jména" pro každý spot.
- Přidání spotů z fotek pokračuje v galerii tam, kde jsi skončil.
- Přidat fotky u spotu ukáže napřed fotky vyfocené přímo tam.

## Spotr 1.0 pro App Store (build 37, 2026-12-08)
- Verze 1.0, první, která půjde do App Storu. Obsahem stejná jako build 36.
- Zásady ochrany soukromí v angličtině odpovídají appce (spoty veřejně jako výchozí, import, kontrola fotek, rozmazané obličeje) a nově popisují, jak smazat svoje data.
- Stránka Spotru (krechkry.github.io/spotr) je stránka podpory: kontakt, zásady soukromí, už bez "v betě".

## Rychlejší mapa a bubliny hned po startu (build 36, 2026-12-08)
- Mapa s tisíci spotů se míň seká. Bubliny s čísly se už nekreslí pořád znovu, ťuknutí na spot nebo otevření karty nepřepočítává všechny spoty a velké dávky pinů (start, přepnutí z bublin na tečky, stažené spoty komunity) se objeví bez skákací animace.
- Po spuštění se spoty a bubliny s čísly ukážou samy, bez posunutí mapy. Když se spoty komunity napoprvé nestáhnou (třeba se po startu ještě probouzí síť), appka to za chvíli zkusí sama znovu.

## Žebříček se obnoví sám (build 35, 2026-12-07)
- Když nahráváš hodně spotů najednou (třeba stovky z importu), body, level a tvoje místo v žebříčku přibývají samy, i během nahrávání. Dřív naskočily, až když jsi žebříček stáhl dolů.
- Otevřený žebříček se sám obnoví, jakmile ti přibudou body. Seznam neskáče ani nebliká, jen se posune pořadí.
- Dokud se nahrává, žebříček nahoře ukazuje "Nahrává se, zbývá N spotů. Body ještě přibydou."

## Oslava moderátora: jde odkliknout a nová ikonka (build 34, 2026-12-07)
- Okno "Gratulky, stal ses moderátorem!" jde zase zavřít. Dřív na telefonu nereagovalo ani Otevřít moderaci, ani Později, ťuknutí propadla do mapy pod oknem (mapa se hýbala) a pomohlo jen zavřít a znovu otevřít appku.
- Nová ikonka podání rukou bez modrofialového kruhu: emoji Handshake z Microsoft Fluent Emoji. Vyskočí, potřese se, nahoře bliknou tři čárky a padají papírky.
- O appce má novou stránku Licence open source (licence MIT ikonky podání rukou).

## Spoty z importu hned veřejné (build 33, 2026-12-07)
- Zveřejněné spoty, které se ještě nenahrály do komunity, jdou při nahrávání napřed. Menu > Účet ukazuje, kolik jich ještě zbývá ("Nahrává se do komunity, zbývá spotů: N"). Když Spotr zavřeš, nahrávání ještě chvíli doběhne.
- Komunitní spoty na mapě se spolehlivěji stáhnou, i když mapou během načítání hýbeš. Dřív mohla část mapy zůstat prázdná, dokud ses neposunul znovu.
- Menu > Účet ukazuje poslední stažení komunitních spotů: kolik jich přišlo, kolik je vidět a proč se některé neukázaly. Pomůže to najít chybu, když ti na mapě něco chybí.
- Spoty z importu (třeba z Google My Maps) po zveřejnění hned vidí všichni. Dřív každý takový spot čekal na schválení moderátorem, protože fotky z map nemají údaje o fotoaparátu a filtr fotek je bral jako sporné. Tvoje spoty z importu, které takhle čekaly, appka po aktualizaci pustí sama, nic dělat nemusíš.

## Veřejné spoty po hromadném zveřejnění (build 32, 2026-12-06)
- Zveřejnění hodně spotů najednou (třeba přes 150 z importu) se už nepřeruší. Dřív každé uložení v telefonu (stažená fotka z importu, posun mapy) zastavilo rozběhnuté nahrávání a začalo znovu od začátku, takže se veliká dávka nahrávala dlouho nebo napůl.
- Po Zveřejnit u víc spotů appka píše "Zveřejňuje se: N spotů. Nahrání chvíli trvá, nech Spotr otevřený." Dřív hned hlásila, že jsou veřejné, i když se teprve nahrávaly.
- Při každém spuštění si appka sama zkontroluje tvoje veřejné spoty v komunitě. Spot, který tam chybí, leží ve špatném místě mapy nebo nemá fotky, nahraje znovu. Nic nemusíš dělat, stačí nový build.

## Oslava moderátora (build 31, 2026-12-06)
- Když poprvé získáš Moderaci (LVL 21, nebo role Moderátor), vyskočí okno s animovaným podáním rukou a confetti: "Gratulky, stal ses moderátorem!". Pod tím, co teď můžeš: schvalovat nové a sporné spoty swipem a že ti přijdou upozornění na spoty ke schválení. S rolí Moderátor navíc nahlášené spoty a fotky.
- Tlačítko Otevřít moderaci tě vezme rovnou do menu na stránku Moderace. Později okno jen zavře.
- Při LVL 21 okno nahradí běžné oznámení nového levelu, ať nejdou dvě za sebou. Ukáže se jen jednou.
- Po zavření okna se iPhone zeptá na upozornění, pokud ses ještě nerozhodl. Kdo má upozornění na spoty ke schválení vypnutá, uvidí v okně, kde je zapne.

## Moderace od LVL 21 a nová upozornění (build 30, 2026-12-06)
- Level a body se počítají jen z toho, co je veřejně v komunitě: zveřejněné spoty, tvoje schválené fotky u cizích spotů, ABD a video party, hodnocení a hlášení stavu. Soukromé spoty, crew a importy dál dávají odznaky, ale ne body. Anonymně zveřejněné věci se nepočítají. Tvůj level se proto může po aktualizaci změnit. Za co přesně jsou body, najdeš v Úspěších.
- Od LVL 21 se ti sama odemkne Moderace v menu. Nové spoty, u kterých si filtr fotek není jistý, projedeš swipem jako dřív: doprava ano, doleva ne s důvodem. Tvůj swipe je hlas, na kartě vidíš, kolik je hlasů pro a proti a kdy rozhodnou.
- Po 48 hodinách: aspoň jedno ano a žádné ne = spot je veřejný. Když někdo hlasoval ne, rozhodne většina (autorovi přijde upozornění s nejčastějším důvodem), při remíze rozhodne moderátor.
- Když o spotu za 48 hodin nikdo nehlasoval, spot se sám nezveřejní. Znovu vyjede všem moderátorům nahoře v upozorněních jako "Spot pořád čeká" (a pak každých 48 hodin znovu, dokud nikdo nerozhodne).
- Moderátor s rolí z CloudKit Console má Moderaci v menu sám po spuštění appky (bez ťukání na verzi), bez ohledu na level, a jeho rozhodnutí platí hned.
- Upozornění: nová jsou tučně s modrou tečkou, už zobrazená normálním písmem a šedší. Zobrazené je to, které jsi viděl v seznamu (po zavření seznamu) nebo na které jsi ťukl. Červená tečka na zvonku a číslo na ikoně appky ukazují jen nová.

## Fotky v Upravit: filtr a pořadí (build 30, 2026-12-06)
- Fotka přidaná v Upravit prochází stejným filtrem jako při přidání spotu. Když nevypadá jako spot (screenshot, jídlo, interiér, lidi, kresba...), appka se hned zeptá: Odebrat fotku, nebo Přidat jen pro mě. Fotka jen pro mě zůstane u spotu, ale do komunity nepůjde, ani u zveřejněného spotu (u fotky je zámeček).
- Filtr nově pozná i kresbu nebo malbu (třeba kresbu tužkou). Graffiti a malby na zdech spotů dál projdou.
- Pořadí fotek: podrž fotku a posuň ji doleva nebo doprava, ostatní uhnou. Jde to v Upravit i při přidání spotu. První fotka je titulní (má štítek Titulní) a je první i na kartě, v crew a u zveřejněného spotu v komunitě.
- Řada fotek jde dál normálně posouvat prstem, křížek na smazání funguje jako dřív, ťuknutí na fotku při přidání ji zvětší.

## Pozvánka do crew rovnou do appky (build 30, 2026-12-06)
- Pozvánka do crew je teď odkaz na malou stránku Spotru s velkým tlačítkem Otevřít ve Spotru. Funguje i z Messengeru a Instagramu, kde se dřív otevřel web iCloudu a muselo se ťukat na Otevřít v prohlížeči.
- Text zprávy je "Pozvánka do crew ve Spotru" a pod ním odkaz.
- Kdo Spotr ještě nemá, uvidí na stránce, že je Spotr zatím v betě. Záložní odkaz Otevřít přes iCloud zůstává.
- Po vstupu do crew se ukáže okno "Jsi členem crew NÁZEV, juchů!" s tím, kde najdeš seznamy crew (menu > Crew) a jak si spoty crew ukážeš na mapě. Mapa se už sama nepřepne jen na spoty crew.
- Neplatná nebo prošlá pozvánka, chybějící iCloud nebo crew, ve které už jsi: appka to řekne jednou větou.
- Staré iCloud odkazy na pozvánku fungují dál.

## Oprava pádu na žebříčku (build 29, 2026-12-06)
- Appka už nespadne, když během zveřejňování spotů (nahrávání fotek do komunity) zmizí spot: smazaný na kartě, se smazaným importem nebo z iCloudu. V buildu 28 to shodilo appku třeba při otevření žebříčku.
- Stejná pojistka i u street knowledge, fotek k cizím spotům, schvalování fotek, hodnocení, nahlášení, párování s galerií a přidání fotek k existujícímu spotu.

## Zveřejnit hotové spoty z importu (build 28, 2026-12-06)
- Po importu mapy se appka jednou zeptá "Zveřejnit N hotových spotů pro komunitu?". Hotový spot má fotku, název a typ. Zveřejnit pošle hotové spoty z tohoto importu do komunity, Teď ne je nechá jen pro tebe.
- Zveřejnění jde stejnou cestou jako tvoje spoty: pravidla komunity, kontrola fotek, rozmazané obličeje, anonymně nebo pod přezdívkou podle nastavení v Účtu. Spot, kterému se fotka z mapy ještě stahuje, se zveřejní, až fotka dorazí.
- Jednou se stejná otázka objeví i pro mapy, které už v telefonu máš (při spuštění appky, všechny najednou).
- Menu > Moje importy > import: nové tlačítko "Zveřejnit N hotových spotů pro komunitu", kdykoli později.
- Rozpracované spoty a spoty v crew se nenabízí, zůstávají jen pro tebe a tvoji crew.
- Upravit a Uložit bez jakékoli změny jen zavře úpravu, nic nezveřejní.

## Fotky z importu se počítají (build 27, 2026-12-05)
- Spot z importované mapy (My Maps a další) s fotkami z mapy je hotový: ukazatel vyplnění už nepíše Chybí: fotka a Zveřejnit pro komunitu v Upravit je zelené.
- Zveřejnění vezme i fotky z mapy. Projdou stejným filtrem fotek jako tvoje fotky a obličeje se ve veřejné verzi rozmažou.
- Spoty z importu se samy nezveřejní, ani když jsou hotové. Do komunity jdou jen tlačítkem Zveřejnit v Upravit, takže se celá mapa nezveřejní naráz.
- Párování s fotkami z galerie dál nabízí skutečnou fotku i ke spotům, které mají jen fotku z mapy. Okno párování říká, že spoty z importu se samy nezveřejní.

## Skateparky a pumptracky (build 26, 2026-12-05)
- Spoty mají tři hlavní kategorie: Skateparky, Pumptracky a Street spoty. Najdeš tak skatepark nebo pumptrack na rozjetí kousek od street spotů.
- Pumptracky jsou asfaltové, hliněné (dirt) a bikeparky. Každý typ má vlastní ikonku: skatepark šedý jako beton, pumptracky hnědé jako hlína. V legendě mapy jsou obě nové barvy.
- Filtr: nahoře Skateparky, Pumptracky a Street spoty, pod každou kategorií její typy. Ťuk na kategorii vybere nebo zruší celou skupinu, ťuk na typ jen ten typ. Šedé fajfky dál znamenají, že vidíš všechno.
- Přidání a úprava spotu: typ vybereš po skupinách. U skateparku a pumptracku není vyhazování ani ABD a video party. Místo toho jde vyplnit krytý nebo venku, zdarma nebo placený, otevírací dobu, web a adresu (všechno nepovinné).
- Je to …?: když dáš pin ke skateparku, pumptracku nebo bikeparku, appka ho najde v Apple Mapách a v OpenStreetMap a zeptá se Je to Skatepark …? Po ťuknutí na Ano doplní název, typ, adresu, web a co ví (krytý, zdarma, otevírací doba). Odesílá se jen poloha pinu.
- Karta spotu ukáže kategorii a údaje o parku. Web jde otevřít ťuknutím.
- Import: skateparky, haly, pumptracky a bikeparky se poznají podle názvu a naimportují se jako vlastní typ (dřív se přeskakovaly). Kdo je nechce, vypne je jedním přepínačem.
- Duplicity: u dvou parků se hlídá okruh 150 m (park je velký), u street spotů dál 40 m.
- Body: skatepark nebo pumptrack s vlastní fotkou 3 body, bez fotky 1, zveřejněný 2 (street spot 10, 3 a 5). Do street odznaků (první fotka, Cestovatel, 5 z 5, Na mapě, Top) se parky nepočítají.
- Pravidla komunity: sdílet jde street, skateparky i pumptracky.

## Posunout pin v úpravě spotu (build 26, 2026-12-05)
- V Upravit je nová sekce Poloha: malá satelitní mapka se spotem a tlačítko Posunout pin. Funguje u každého tvého spotu, i u spotu z importované mapy.
- Posunout pin otevře satelit přes celou obrazovku s pinem uprostřed, stejně jako při přidání spotu. Posuň mapu, ať pin sedí přesně na překážce, a ťukni na Použít tohle místo. Šipka zpět vrátí mapu na původní místo, Moje poloha ji posune k tobě.
- Nová poloha se uloží až s Uložit. Do té doby jde vrátit přes Zpět na původní místo nebo Zrušit.
- Když je spot veřejný, nová poloha se propíše i na mapu komunity. Cizí veřejné spoty dál měnit nejdou.
- Velký posun (přes 100 m) zruší značku Ověřeno na místě, protože fotka už nemusí být z nového místa. Nová fotka s polohou ji vrátí.

## Ikona appky (build 26, 2026-12-04)
- Ikona appky je čistší: nohy zábradlí mají rovný konec a stojí přesně na schodech. Stejně opravená je ikonka spotu Uprail / downrail na mapě.

## Hledání na mapě (build 25, 2026-12-04)
- Nahoře na mapě je nová lupa, vlevo od zvonku. Ťukni a piš: už při psaní nabízí místa.
- Hledá jen adresy, ulice, města, obce a městské části. Žádné firmy, obchody ani restaurace, ať se v návrzích neztratíš.
- Návrhy dávají přednost okolí toho, co máš zrovna na mapě. Napíšeš Vinohradská a nahoře jsou pražské Vinohradské, ne ta v jiném městě.
- Výběr posune mapu na místo: město uvidíš celé, čtvrť zblízka, ulici a adresu úplně zblízka. Místo na chvilku zabliká modrým kroužkem s názvem, žádný pin nezůstane.
- Hledání nikam neukládá tvoji polohu ani to, co hledáš.

## 3D jen gestem (build 25, 2026-12-04)
- Nabídka mapy je jednodušší: jen Mapa, Satelit a Výšky. 3D pohled a nápověda z ní zmizely.
- Do 3D se jde dál dvěma prsty nahoru, zpět dvěma prsty dolů nebo ťukem na kompas.
- Když mapu při návratu pustíš skoro rovně, sama se dosklopí na úplně plochou. Nezůstane omylem trochu nakloněná.

## Výšková mapa bez blikání (build 25, 2026-12-04)
- Výšková mapa při posouvání a zoomu už nebliká. Barvy zůstávají vidět, i když se mapa přebarvuje: nové barvy se nejdřív připraví a pak se vymění naráz.
- Barvy se přepočítají až po zastavení mapy a jen když se výšky ve výřezu opravdu změní (třeba přejedeš z roviny ke kopcům nebo hodně přiblížíš). Při běžném posunu po městě zůstanou stejné, takže se dají porovnávat.
- Dlaždice se načítají rychleji: nejdřív to, na co se právě díváš, okolí výřezu se přednačte, a než je dlaždice hotová, ukáže se zvětšený kousek té hrubší. Už stažené výšky se znovu nestahují.
- Bílý čtverec bez barev nezůstane: dlaždice, která se nestáhla (slabý signál), se sama zkusí znovu.

## Výšková mapa a 3D (build 24, 2026-12-04)
- Tlačítko mapy vpravo nahoře teď nabídne Mapa, Satelit a Výšky, a k tomu 3D pohled. Appka si volbu pamatuje.
- Výšky: barevná vrstva přes mapu ukáže, kde jsou kopce. Modrá je nízko, pak tyrkysová, zelená, žlutá, oranžová a červená vysoko. Ulice a názvy jsou dál vidět. Hodí se, když hledáš cestu ke spotu bez zbytečného kopce.
- Barvy se přizpůsobí výřezu: ukazují nejnižší a nejvyšší místo na obrazovce, takže je vidět i malý kopec v ulici. Po posunu nebo přiblížení se samy přepočítají. Vlevo dole je malá stupnice s metry.
- Výšky se stahují jen při zapnuté výškové mapě a zůstávají v telefonu, podruhé se už nestahují. Zdroj dat (Terrain Tiles od Mapzenu na AWS) je pod stupnicí a v menu > O appce.
- 3D: na mapě i satelitu jde mapu sklopit dvěma prsty nahoru (nebo 3D pohled v nabídce mapy). Jsou vidět kopce a domy, na satelitu jako z letadla. Zpět dvěma prsty dolů nebo ťukem na kompas, který se ukáže vpravo dole, když je mapa sklopená nebo otočená.
- Spoty, tečky a shluky se v 3D chovají stejně jako na ploché mapě.

## Jazyk přímo ve Spotru (build 23, 2026-12-04)
- Menu > Jazyk teď otevře malou stránku ve Spotru: Podle telefonu, Čeština nebo English. Dřív posílal do Nastavení iPhonu, které se ale často otevřelo na úplně jiné stránce (třeba u polohy fotek).
- Jazyk se přepne, až Spotr zavřeš a znovu otevřeš. Stránka to po výběru napíše i s návodem, jak appku zavřít.
- Dole zůstalo tlačítko Otevřít Nastavení iPhonu s radou, co dělat, když se Nastavení otevře na jiné stránce.

## Překlad spotů (build 23, 2026-12-04)
- Cizí spoty se ti samy přeloží do jazyka telefonu: název, popis, nejlepší doba a zápisy street knowledge (ABD a video party). Překládá Apple přímo v telefonu, nic se nikam neposílá a ukládá se jen originál.
- Pod názvem spotu je štítek Přeloženo (třeba španělština) s přepínačem Originál / Přeloženo. Appka si pamatuje, co jsi naposledy vybral.
- Když jazyk ještě nemáš v telefonu stažený, ukáže se tlačítko Přeložit. Až po ťuknutí se iPhone zeptá na stažení, pak už se karty v tom jazyce překládají samy.
- Překládají se jen texty v jiném jazyce, než čteš, a jen když si je Spotr jazykem jistý. Krátké názvy jako Kicker nebo Schody zůstanou, jak jsou. Tvoje vlastní texty se nepřekládají nikdy.
- Jazyky, které Apple v telefonu neumí (třeba čeština), mají tlačítko Přeložit se šipkou: ťuknutí otevře Google Překladač v prohlížeči s textem spotu. Jen po ťuknutí, Google dostane jen veřejný text spotu. Až Apple češtinu přidá, české spoty se začnou překládat samy přímo v kartě.
- Funguje od iOS 18. Na iOS 17.4 až 17.x je tlačítko Přeložit se systémovým oknem překladu, na starším iOS jen Google Překladač.

## Filtr: všechno zaškrtnuté matně (build 23, 2026-12-04)
- Typy spotů a Zdroj ve filtru už nevypadají jako nic nezaškrtnuté. Ve výchozím stavu mají všechna políčka matně šedou fajfku: vidíš všechno.
- Když ťukneš na typ nebo zdroj, dostane modrou fajfku a ostatní se odškrtnou úplně. Na mapě jsou pak jen vybrané. Zrušit filtr vrátí šedé fajfky u všech.
- Funguje to stejně jako dřív, jen je to vidět. Nápověda pod sekcemi to říká jednou větou.

## Smazat import úplně (build 22, 2026-12-03)
- Menu > Moje importy > import > Smazat import teď smaže import úplně. Zmizí ze stránky Moje importy i ze Zdroje ve filtru a stejnou mapu jde kdykoli naimportovat znovu načisto.
- Smažou se všechny jeho spoty i s fotkami, i ty, které jsi dal do seznamu nebo do crew. Ze seznamů se vyřadí, seznam, ve kterém byly jen tyhle spoty, se smaže taky. Spoty v crew zmizí i ostatním členům crew, potvrzení to řekne i s počtem.
- Zůstanou jen spoty zveřejněné v komunitě. Jsou dál na mapě u všech, jen už nepatří k importu. Při novém importu stejné mapy je Spotr ukáže jako běžné duplicity podle polohy a sám se rozhodneš, jestli je sloučit.
- Smazání se propíše do iCloudu, takže spoty zmizí i na tvém druhém zařízení.

## Zveřejnit pro komunitu v Upravit (build 22, 2026-12-03)
- Tlačítko Zveřejnit pro komunitu je teď dole v Upravit, ne na kartě spotu. Spot doplníš a zveřejníš na jednom místě, bez hledání.
- Dokud spotu chybí něco povinného (fotka, název, typ), je tlačítko šedé a pod ním je napsané, co chybí. Jakmile to doplníš, rozsvítí se zeleně.
- Ťuknutí uloží úpravy a otevře okno Zveřejnit (pod přezdívkou nebo anonymně, s fotkami nebo bez). Poprvé se ukážou pravidla komunity.
- Uložit nahoře funguje dál jako dřív, pod zeleným tlačítkem je napsané, jestli Uložit spot nechá jen pro tebe, nebo ho taky zveřejní.
- U už zveřejněného spotu se nic nemění. Na kartě zůstává stav zveřejnění a čekání na schválení, u nezveřejněného spotu je tam nápověda, že zveřejnit jde v Upravit.

## Párování spotů s fotkami z galerie (build 21, 2026-12-03)
- Po importu mapy se nabídne další krok: Spárovat spoty s obrázky z galerie podle polohy? Ťukni na Spárovat, nebo Teď ne.
- Spotr projde galerii a ke každému importovanému spotu bez tvé vlastní fotky najde fotky vyfocené do 40 m od něj. Nabídne jen fotky, na kterých je vidět spot: žádné selfie, lidi, screenshoty ani uložené obrázky. Sporné fotky jsou na konci a nejsou vybrané.
- Návrhy vidíš po spotech a sám vybereš, které přidat. Předvybraná je jen nejlepší fotka u každého spotu. Bez tvého potvrzení se nic nepřidá.
- Přidaná fotka se počítá jako tvoje vlastní, takže spot s názvem a typem se pak sám zveřejní (když u něj není Nesdílet veřejně). Obličeje se ve veřejné verzi rozmažou jako vždy.
- Totéž jde spustit kdykoli později v menu > Moje importy > import > Spárovat s fotkami z galerie.
- Spotr se na přístup ke galerii zeptá až po ťuknutí na Spárovat. Funguje i s přístupem jen k vybraným fotkám (další jde vybrat přímo v okně). Poloha fotek se porovnává jen v telefonu a nikam se neukládá ani neposílá.
- Průběh je vidět (procházení galerie, pak kontrola fotek) a jde kdykoli zastavit. Zastavení při kontrole ukáže, co se už našlo.

## Legenda se třemi podobami a zelený Random jib (build 20, 2026-12-02)
- Legenda vlevo dole se ťuknutím přepíná dokola: barvy (jako dosud) > všechny typy spotů s ikonkami ve dvou sloupcích > malé tlačítko s barevnými tečkami > zpátky barvy. Přechod je plynulý a appka si pamatuje, jak jsi ji nechal.
- Random jib má místo šedé světle zelenou barvu se zeleným symbolem. Na mapě je dobře vidět i v parku a na satelitu.
- Fajfka u typu ve filtru je na žluté a zelené tmavá, ať je čitelná.

## Přehlednější filtr a Moje importy (build 20, 2026-12-02)
- Typy spotů ve filtru jsou malé řádky ve dvou sloupcích (ikonka, název, počet, zaškrtnutí). Celý filtr jde přehlédnout bez dlouhého scrollu.
- V sekci Komunita jsou místo Jen moje, Nové a Top dvě zaškrtávací pole: Veřejné (spoty sdílené s komunitou, moje i od ostatních) a Soukromé (moje nesdílené). Obě jsou zapnutá, poslední zapnuté nejde vypnout. Nové a Top spoty jsou na mapě dál zvýrazněné ikonkou.
- Sekce Odkud se jmenuje Zdroj.
- Nová stránka v menu Moje importy: všechny importované mapy a soubory s počtem spotů a datem importu.
- U každého importu: Přejmenovat, Přidat všechny do seznamu, Schovat z mapy (nastaví filtr zdroje) a Smazat spoty importu s potvrzením. Spoty zveřejněné, v crew nebo v seznamu se nesmažou, appka řekne kolik jich zůstalo. Smazání jde i tahem doleva v seznamu importů.

## Rozmazané obličeje i u tvého zveřejněného spotu (build 20, 2026-12-02)
- U svého zveřejněného spotu teď vidíš fotky stejně jako ostatní: s rozmazanými obličeji (na kartě, přes celou obrazovku i v úpravě spotu). Je to přesně ta fotka, která je v komunitě.
- Tvoje původní fotka zůstává schovaná v telefonu, v iCloudu a v crew. Když zveřejnění zrušíš, uvidíš zase originál.
- Fotky, které jsi zveřejnil dřív, než Spotr začal obličeje rozmazávat (před buildem 18), appka po aktualizaci jednou sama nahraje znovu, už rozmazané. Platí i pro tvoje fotky přidané k cizím spotům.

## Opravy po testu buildu 18 (build 19, 2026-12-02)
- Filtr fotek pozná i obrázky uložené z jiných appek (třeba Spotify Wrapped): obrázek přesně ve velikosti displeje iPhonu bez údajů o fotoaparátu je jako screenshot, nezveřejní se.
- Obrázek, kde text zabírá velkou část (plakát, citát, grafika z appky), "vypadá jako dokument nebo text". Graffiti a cedule na spotech to neovlivní.
- Fotka bez jakýchkoli údajů o fotoaparátu (stažená, uložená z jiné appky) se může zveřejnit, ale napřed se na ni podívá moderátor. Fotky z fotoaparátu telefonu se to netýká.
- Víc fotek najednou: když u spotu odpovíš na "Není to tenhle spot?" nebo vyplníš název či podrobnosti, appka tvoji volbu už sama nepřepne na "přidat fotky k existujícímu spotu". Vyplněné údaje se uloží.

## Kontrola fotky hned při přidání, bez lidí a s rozmazanými obličeji (build 18, 2026-12-02)
- Po výběru fotky (z appky, Sdílet > Spotr i víc fotek najednou) Spotr fotku napřed zkontroluje ("Kontroluju fotku…") a teprve pak otevře přidání. Fotky, které vypadají jako spot, nic nezdrží.
- Když fotka nevypadá jako spot, hned se ukáže "Tohle nevypadá jako spot" s důvodem a volbami Vybrat jinou fotku (u víc fotek Odebrat fotku) a Přidat jen pro mě (spot se uloží s Nesdílet veřejně).
- Totéž platí pro fotky přidané později v přidávacím okně (otázka pod fotkou) a u víc fotek najednou (otázka u každého spotu, Vynechat / Odebrat fotku / Přidat jen pro mě).
- Filtr nově pozná byt nebo kancelář zevnitř (stěna, podlaha, pokoj, stůl s počítačem) a fotky, kde jsou hlavně lidi ("Na fotce jsou hlavně lidi. Vyfoť samotný spot."). Jezdec na spotu nebo lidi v pozadí fotku nezablokují.
- Obličeje (i hlavy lidí z boku a zezadu) se ve veřejné verzi fotky samy rozmažou. Tvoje fotka v telefonu, v iCloudu a v crew zůstává původní. Upozornění je u Sdílení při přidání a v okně Zveřejnit.
- Ověřeno na místě dostane spot jen podle fotek, které filtrem prošly.

## Moderace nových spotů (build 18, 2026-12-02)
- Nový veřejný spot může počkat na schválení moderátorem. Než ho moderátor schválí, vidíš ho jen ty, na kartě se štítkem Čeká na schválení. Ostatní ho uvidí až po schválení.
- Na schválení teď čekají jen sporné spoty (fotka, u které si filtr fotek není jistý). Ostatní jsou veřejné hned jako dřív.
- Když moderátor spot neschválí, zůstane ti na mapě jako soukromý a přijde ti upozornění s důvodem. Spot můžeš opravit a zveřejnit znovu. Když ho schválí, přijde ti upozornění Tvůj spot je veřejný.
- Pro moderátory: upozornění Nový spot ke schválení. Ťuk otevře obrazovku jako Tinder: fotka přes celou obrazovku, pod ní velký název, typ a popis, další fotky ťukem vlevo / vpravo. Swipe doprava schválí, doleva odmítne (s rychlým důvodem), pozadí se při tahu barví zeleně nebo červeně. K tomu tlačítka a Zpět u posledního rozhodnutí.
- Stejná obrazovka je i pro nahlášené spoty, fotky a zápisy (doprava Nechat, doleva Odstranit). V menu > Moderace je tlačítko Projet swipem a nastavení, které spoty čekají (jen sporné nebo všechny nové).

## Zoom na mapě bez shluků zblízka (build 18, 2026-12-02)
- Shluky s číslem jsou jen při oddálení na město. Po přiblížení už žádné nejsou, ani když jsou spoty blízko u sebe.
- Každý spot je ikonka, když má na obrazovce místo. Kde by se ikonky překrývaly, jsou spoty barevné tečky. Nové a Top spoty jsou ikonka se štítkem vždycky.
- Čím víc přiblížíš, tím víc teček se změní na ikonky. Úplně zblízka (pár domů) jsou už jen ikonky.
- Posouvání mapy nic nepřepíná, mění se to jen při zoomu a s rezervou, takže to nebliká.
- Ťuk na spoty skoro na stejném místě ukáže seznam, ze kterého vybereš.

## Oslava nového levelu (build 18, 2026-12-02)
- Když dosáhneš nového levelu, kolečko v oznámení se doplní do plna, naskočí nový level a kolečko se doplní na tvoje aktuální body.
- K tomu krátce padá jemné confetti v barvách z mapy. Se zapnutým Omezit pohyb (Zpřístupnění) je oznámení bez confetti a bez animace.
- Proužek levelu v menu, na stránce Úspěchy a v žebříčku se doplní od bodů, které jsi viděl naposled. Při novém levelu dojede do plna a pokračuje od začátku dalšího. Každý přírůstek se ukáže jen jednou.
- Oznámení nového odznaku nebo levelu nevyskočí uprostřed přidávání spotu. Počká, až spot uložíš nebo přidání zavřeš.

## Čistší otázka na duplicitní spot (build 18, 2026-12-02)
- Při přidání z fotky Spotr napřed zkontroluje, jestli už spot neexistuje. Když ano, ukáže jen otázku "Není to tenhle spot?" nad mapou, bez přidávacího formuláře pod ní.
- Formulář přidání vyjede až po "Ne, je to jiný spot", nebo rovnou, když žádný podobný spot není. Po "Ano, je to on" se formulář vůbec neotevře.
- Při přidání bez fotky se Spotr zeptá až při Uložit, přímo v panelu dole místo formuláře.

## Duplicitní spoty a Nesdílet veřejně na konci (build 17, 2026-12-02)
- Když přidáváš spot na místo, kde už spot je (do 40 m), nebo ze stejné fotky jako jiný spot, Spotr se zeptá "Není to tenhle spot?" (nebo "jeden z těchto spotů?") s fotkou, názvem, typem a vzdáleností.
- Ano, je to on: nový spot nevznikne. Tvoje fotky se přidají k tvému spotu, u spotu od někoho jiného jdou autorovi ke schválení. Pak se otevře karta spotu. Stejná fotka, kterou spot už má, se znovu nepřidá.
- Ne, je to jiný spot: přidání pokračuje a u stejného přidání se už neptá.
- Platí pro přidání z fotky, přes plus, Sdílet > Spotr i pro víc fotek najednou (tam je otázka u každé skupiny zvlášť, s volbou Ano / Ne, nový spot).
- Přepínač Nesdílet veřejně je při přidání úplně na konci formuláře (Sdílení). V panelu dole zůstal jen ukazatel vyplnění a tlačítko Uložit.

## Živější mapa v polozoomu (build 17, 2026-12-02)
- Když je mapa přiblížená na čtvrť a spotů je na obrazovce málo (do 25), jsou rovnou vidět ikonky typů místo teček.
- Když je spotů víc, zůstanou tečky a ikonku se štítkem dostanou jen nové spoty (modrá jiskra, zveřejněné v posledních 14 dnech) a Top spoty (oranžová hvězda, hodnocení aspoň 4,5 od aspoň 3 lidí). Jsou navrchu, nad tečkami.
- Mezi tečkami a ikonkami se mapa přepne až po dojetí, s rezervou, takže při posouvání nebliká sem a tam.
- Legenda barev ukazuje pod kategoriemi i štítky Nové a Top.

## Nové pořadí polí a jednodušší povinné údaje (build 16, 2026-12-02)
- Přidání i úprava spotu mají pole ve stejném pořadí: fotka, název, typ (a další typy), popis, vyhazování, nejlepší doba, street knowledge.
- Povinné jsou jen fotka, název a typ. Popis je nepovinný, stejně jako nejlepší doba a street knowledge (u nadpisu je šedé "nepovinné").
- Vyhazování je předvyplněné na Nevím a to stačí. Ve vyplnění za něj nic nechybí.
- Nejlepší doba je u nového spotu předvyplněná na Přes den, jde odťuknout nebo změnit. Starší a importované spoty ji nedostanou.
- Street knowledge (ABD a video party) jde přidat rovnou při přidání spotu, jako poslední část formuláře. Uloží se se spotem.
- Ukazatel vyplnění: Vyplněno 2 z 3, pak Hotovo a bonus popis a nejlepší doba. Odznak Dialed a body za úplně vyplněný spot jsou teď za 5 z 5.
- Spoty, které byly rozpracované jen kvůli chybějícímu popisu, jsou teď hotové. Pokud je nemáš v crew ani s Nesdílet veřejně, samy se zveřejní (jen s tvojí fotkou).
- Na kartě spotu je street knowledge hned pod popisem, vyhazováním a nejlepší dobou, hodnocení až za ním.

## Pohodlnější psaní a limity textu (build 16, 2026-12-02)
- Klávesnici jde všude schovat tlačítkem se šipkou dolů v liště nad klávesnicí (přidání spotu, úprava spotu, street knowledge, nahlášení, sdílení s komunitou, import, přezdívka). V delších formulářích ji schová i tah prstem dolů.
- Enter už nedělá nový řádek. V popisu, triku nebo nahlášení potvrdí a schová klávesnici, v odkazu na mapu rovnou načte mapu. Dlouhý text se dál zalomí na víc řádků.
- Vložený text s více řádky se spojí do jednoho.
- Textová pole mají limit znaků (třeba název spotu 60, popis 500, přezdívka 24). U popisu, triku a nahlášení se blízko limitu ukáže počítadlo. Delší vložený text se ořízne.
- Názvy a popisy z importovaných map a texty od ostatních jezdců se taky oříznou na stejné limity.

## Blokování neovlivní žebříček (build 16, 2026-12-01)
- Žebříček a tvoje pořadí jsou pro všechny stejné. Zablokovaný jezdec v žebříčku zůstane i s přezdívkou a počítá se do tvého pořadí.
- Zablokovat jezdce jde jen při nahlášení: v okně Nahlásit je přepínač Zároveň zablokovat jezdce (u spotu, fotky i zápisu street knowledge). Na kartě je místo Nahlásit nebo zablokovat jen Nahlásit.
- U fotek ke schválení se zablokování nabídne až při Odmítnout (Odmítnout a zablokovat jezdce). Samostatné tlačítko Zablokovat je pryč.
- Blokování dál jen schová spoty, fotky a street knowledge toho jezdce u tebe. Odblokovat jde v menu > Zablokovaní jezdci.

## Tip Zapni polohu u fotek jednodušeji (build 16, 2026-12-01)
- Tip Zapni polohu u fotek se ukazuje, jen dokud Spotr neviděl žádnou tvoji fotku s polohou. Jakmile jednou přidáš fotku s polohou, už tě neotravuje, ani u pozdější fotky bez polohy.
- Do té doby ti ho Spotr připomene při každém přidání spotu, i přes plus bez fotky ("Tip: fotka s polohou dá spot na mapu sama"). Ťuk otevře návod, křížek ho schová napořád.

## Street knowledge pro všechny a nahlašování s důvody (build 15, 2026-12-01)
- ABD a video party u zveřejněných spotů teď vidí všichni. Přidat je může kdokoli, i k cizímu spotu, s přezdívkou nebo anonymně.
- Upravit a smazat jde jen to, co jsi přidal ty. Cizí zápis u svého spotu můžeš odstranit (podrž ho), u cizího spotu ho můžeš nahlásit.
- Když zveřejníš spot, zveřejní se s ním i tvoje ABD a video party. Zápisy v crew zůstanou jen v crew, dokud spot není veřejný.
- Nové upozornění: někdo přidal ABD nebo video part k tvému spotu (jde vypnout v menu > Upozornění).
- Nahlášení má víc důvodů: Není to spot, Špatná poloha, Duplicitní spot a Jiné s krátkým textem. Bez důvodu nejde odeslat.
- Nahlášený spot se nikdy sám nesmaže. U tebe se skryje hned, ostatním po 3 nahlášeních od různých lidí, a pak rozhodne moderátor: nechat, nebo odstranit z komunity.
- Když moderátor odstraní tvůj spot, přijde ti upozornění. Spot ti zůstane na mapě, jen ho už neuvidí ostatní.
- V menu > Účet je tvoje anonymní iCloud id s tlačítkem Kopírovat (pro budoucí moderátory).

## Spoty veřejně, povinné údaje a rozpracované spoty (build 15, 2026-12-01)
- Nový spot se po uložení rovnou zveřejní pro komunitu. Kdo nechce, zapne na konci přidání Nesdílet veřejně a vybere Jen pro mě, nebo jednu ze svých crew.
- Spot v crew zůstane jen pro crew, sám se nezveřejní nikdy. Veřejné spoty jde do crew seznamů přidávat dál.
- Pravidla komunity odsouhlasíš jen jednou, při prvním uložení veřejného spotu.
- V menu > Účet jde zapnout Zveřejňovat nové spoty anonymně (bez přezdívky).
- Nový spot potřebuje typ, název, fotku a popis. Dokud něco chybí, tlačítko Uložit napíše co. Vyhazování a nejlepší doba jsou bonus.
- Ukazatel vyplnění: Vyplněno 2 z 4, pak Hotovo a bonus 1 z 2.
- Rozpracovaný spot (třeba z importu mapy, nebo z víc fotek najednou bez popisu) vidíš jen ty: na mapě má u pinu malou šedou tužku, v seznamu taky, a karta hned ukáže, co doplnit. Jakmile ho doplníš, sám se zveřejní a appka napíše Spot je teď veřejný.
- Import mapy vyplní, co jde (název, typ, popis, vyhazování). Fotky z cizí mapy se nikdy nezveřejní a za fotku spotu se nepočítají: veřejný spot potřebuje tvoji skutečnou fotku. Import proto nikdy nezveřejní stovky spotů najednou.
- Starší spoty zůstávají, jak byly. Hotový neveřejný spot jde zveřejnit tlačítkem Sdílet s komunitou na kartě, zrušit zveřejnění jde dál tlačítkem Zrušit.

## Filtr fotek a poloha u fotek (build 14, 2026-12-01)
- Do komunity jdou jen fotky, které vypadají jako spot. Screenshot, jídlo, zvíře, selfie, dokument, obrazovka, pokoj doma nebo květina zblízka se nezveřejní. Appka to pozná přímo v telefonu (nic se nikam neposílá) a když si není jistá, fotku pustí.
- Při zveřejnění spotu hned uvidíš "Tohle nevypadá jako spot" a proč. Taková fotka zůstane jen u tebe, spot se zveřejní s ostatními. Fotka k cizímu spotu, která neprojde, se neodešle.
- Soukromé spoty a crew se nehlídají, přidáš tam cokoli.
- Ověřeno na místě: když má fotka polohu a je vyfocená přímo u pinu, spot dostane malou zelenou značku (vidí ji i komunita) a 2 body navíc.
- Fotka vyfocená přes 1 km od pinu: appka se zeptá "Fotka je odjinud. Sedí pin?" a nabídne pin posunout na místo fotky, nebo nechat tak.
- Nová obrazovka Zapni polohu u fotek: proč (spot z fotky se sám umístí, Ověřeno na místě) a jak krok za krokem (Nastavení > Soukromí a zabezpečení > Polohové služby > Fotoaparát). Ukáže se při prvním spuštění a jednou po aktualizaci, pak je v menu jako Poloha u fotek.
- Když přidáš fotku bez polohy, nahoře je tip Zapni polohu u fotek (jde schovat křížkem). U screenshotů a když tvoje fotky polohu mají, se neukazuje.

## Oprava po buildu 13 (2026-12-01)
- Pozvánka do crew poslaná do Instagramu, WhatsAppu nebo jiné appky dorazí jako text s odkazem, ne jako obrázek crew. Ve Zprávách přijde odkaz s náhledem, na kterém je obrázek crew.
- Pozvánka do crew: v okně Sdílet je Kopírovat odkaz, které dá do schránky vždycky jen odkaz na crew. Dřív se místo odkazu vložil třeba obrázek nebo jen text bez odkazu.

## Upozornění a žebříček (build 13, 2026-12-01)
- Na mapě vpravo nahoře je zvonek. Červená tečka znamená, že se stalo něco nového: někdo ohodnotil tvůj zveřejněný spot, přidal k němu fotku ke schválení, schválil tvoji fotku u svého spotu, nebo se někdo přidal do tvé crew.
- Ťuk na upozornění tě vezme rovnou na spot, k fotkám ke schválení nebo do crew.
- Upozornění jdou vypnout v menu > Upozornění, všechna najednou nebo každý druh zvlášť. Spotr ti nikdy nepřipomíná, ať se vrátíš.
- Upozornění na telefonu (push) si můžeš povolit v seznamu upozornění nebo v nastavení. Appka se nezeptá hned po spuštění.
- V profilu nahoře v menu vidíš, kolikátý jsi v žebříčku. Ťuk na level otevře žebříček.
- Žebříček je v menu jako velký řádek, Import mapy je malý řádek dole u nastavení (spoty i mapy jde přidat velkým plusem na mapě).

## Kontinenty (build 13, 2026-12-01)
- Cestovatel píše kontinenty místo světadílů: Evropa, Asie, Afrika, Severní Amerika, Jižní Amerika a Austrálie a Oceánie. Všech šest je ultimátní cíl.
- U odznaku Kontinenty je vidět, na kterých kontinentech už máš spot.

## Oprava a obrázek crew po buildu 12 (2026-12-01)
- Crew má svůj obrázek: v detailu crew nahoře vyber fotku z galerie a ořízni ji do kruhu. Vidí ho všichni v crew a každý ho může změnit nebo odebrat. Ukáže se v přehledu crew, v detailu, v řádku Crew v menu a pošle se spolu s pozvánkou. Bez fotky zůstává oranžová ikonka.
- Pozvat do crew zase funguje: v detailu sdílené crew se po ťuknutí otevře Sdílet s odkazem na crew (v buildech 10 až 12 se nestalo nic).

## Nové ikonky sportů a jezdci ve vzduchu (build 12, 2026-12-01)
- BMX má jako ikonku řídítka, skate kolečka u konců desky, scoot má menší kolečka v úrovni desky jako stunt scoot a MTB je les se stromečky.
- Profilovka bez fotky ukazuje jezdce ve vzduchu: BMX tabletop, skate ollie, scoot grind na zábradlí, inline grind s kolečky pod botami, MTB whip.

## Level, Úspěchy a profilovka (build 11, 2026-12-01)
- Level a body jsou zpátky jako hlavní věc. Nahoře v menu je tvoje profilovka, přezdívka, LVL, body a kolik chybí do dalšího levelu. Nic nevyprší a nic neklesá, level roste s body za všechno, co jsi kdy udělal.
- Body za vlastní spoty s fotkou, kompletní a aktuální spoty, hlášení stavu, street knowledge, crew a sdílení. Import dá dohromady nejvýš 50 bodů. Za co přesně, je v Úspěších pod Za co jsou body.
- Nová stránka Úspěchy (místo Odznaků): pět kategorií Komunita, Cestovatel, Údržbář, Street knowledge a Sdílení. Odznaky mají víc úrovní, třeba Komplet až do 1000 spotů nebo Part do 100 video partů.
- Cestovatel: první spot z galerie, spoty v různých městech, v jiných zemích a na jiných světadílech, až po všechny světadíly. Počítají se jen tvoje spoty s vlastní fotkou, ne import.
- Nové odznaky Zakladatel (crew se 3 členy) a Oblíbenec (ve 3 crews najednou).
- Nový level se ukáže jako malý proužek nahoře.
- Profilovka: bez fotky jezdec na tvém hlavním sportu (BMX, skate, scoot, inline, MTB). V menu > Účet si můžeš dát vlastní fotku z galerie a oříznout ji do kruhu. Fotku vidíš jen ty na svých zařízeních, ostatní vidí jezdce.
- Žebříček je dole v menu a řadí podle stejných bodů, u jezdců je vidět jejich LVL.
- Menu je přehlednější: Seznamy, Crew, Fotky ke schválení, Úspěchy a Import mapy jsou řádky pod sebou přes celou šířku.
- Seznam má vždycky ikonku záložky a každý seznam svou barvu, takže se nepletou mezi sebou ani s crew.

## Odznaky ve větvích a legenda barev (build 10, 2026-12-01)
- Vlevo dole na mapě je legenda barev: Rail, Bedna, Schody a gapy, Transition, Random jib. Ťuknutím se sbalí na tečky.
- Místo levelu a žebříčku jsou odznaky v pěti větvích: Crew, Výjezdy, Údržba, Street knowledge a Sdílení. Každá větev má svůj level. Nic nevyprší a nic se neodebírá, počítá se jen to, co uděláš. Importy se do výjezdů nepočítají.
- Karta profilu v menu ukazuje všech pět větví. Celý seznam odznaků s podmínkami je v menu pod Odznaky.
- Nový odznak se ukáže jako malý proužek nahoře.
- Body a žebříček jsou dál, ale jen jako řádek Body dole v menu.

## Level, odznaky a nové menu (build 9, 2026-12-01)
- Menu je nově hravé: nahoře tvůj profil s přezdívkou, sportem, levelem, plamínkem za týdny v řadě, místem v žebříčku a odznaky. Pod tím barevné dlaždice Seznamy, Crew, Fotky ke schválení, Žebříček a Import mapy. Nastavení je dole.
- Level: roste za body z posledních 52 týdnů, z jednoho týdne se počítá nejvýš 100. Kdo přispívá pravidelně, roste nejrychleji, velký import se počítá jako jeden silný týden.
- Žebříček má dvě části: Poslední 4 týdny a Celkem. U jezdců je vidět jejich level.
- 18 odznaků, první jsou snadné: Profil hotový, Sběratel (spot v seznamu), První spot, Bedna (ABD nebo video part), Crew, Porotce a další, i za týdny v řadě. Nový odznak vyskočí s malou oslavou. Po prvním spuštění ukáže appka první odznak a co dál.
- Vlastní ikonky sportů BMX, skate, scoot, inline a MTB.
- První spuštění nejde přeskočit: stačí přezdívka a na čem jezdíš.
- Appka je vždycky světlá, i když má telefon tmavý režim.

## Crew jako skupiny (build 8, 2026-12-01)
- Nová položka v menu: Crew. Crew je tvoje parta: pozveš kámoše jednou a všechny seznamy v crew i jejich spoty pak vidí všichni a můžou je upravovat. Žádné posílání odkazu ke každému seznamu zvlášť.
- V crew můžeš založit nový seznam, nebo do ní přesunout svůj soukromý seznam.
- Spot může být ve víc seznamech stejné crew.
- Crew jde ukázat celou na mapě. Nový spot přidaný, když je crew na mapě, patří do crew.
- Dosavadní crew seznamy se samy změní na crew se stejným jménem a se stejnými lidmi, nic se neposílá znovu.

## Po buildu 8 (2026-12-01)
- Přidání víc spotů do seznamu je srozumitelnější: + > Přidat do seznamu, napřed vybereš seznam (nebo nový), pak spoty ("Přidat do seznamu Praha street", tlačítko "Přidat 5 spotů do Praha street"). Spoty, které už v seznamu jsou, se nenabízí. Kulaté tlačítko nahoře na mapě a "Přidat spoty" v detailu seznamu jsou pryč.

## Inbox z buildu 5 (build 7, 2026-12-01)
- Víc spotů najednou do seznamu: nahoře na mapě nové tlačítko se seznamem (Vybrat spoty), spoty na mapě nebo všechny podle filtru, hledání, Vybrat vše, pak do seznamu nebo do nového seznamu. Při zapnutém filtru i "Do seznamu" vedle "Zobrazeno X z Y". V detailu seznamu Přidat spoty.
- Import seznamu z Google Map nebo mapy z My Maps nabídne "Vytvořit z toho seznam" se stejným názvem, naimportované spoty jsou pak pohromadě. Stejná mapa podruhé přidá spoty do stejného seznamu.
- První spuštění: přezdívka a "Na čem jezdíš?" (BMX, skate, scoot, inline, MTB). První ťuk je hlavní sport, další jsou vedlejší. Jde přeskočit a kdykoli změnit v menu > Účet. Stávající uživatelé to uvidí jednou po aktualizaci.
- Menu > Účet: přezdívka a sporty jsou jen řádky (Přezdívka, Jezdím na), ťuk je otevře k úpravě.
- Nejlepší doba jako bublinky na ťuk, i víc najednou: ráno, přes den, večer, v noci, víkend, pracovní dny, po zavíračce, za sucha. Vlastní text jde dopsat. Starý text se při úpravě spotu sám převede na bublinky, co se nedá převést, zůstane jako text.
- Street knowledge u spotu: ABD (trik, který se tu už odjel, kdo a kdy) a video party (odkaz na YouTube nebo Vimeo s časem, ťuk otevře video na správném místě). Rozdělené podle sportu, tvůj sport první. Jiné odkazy (třeba Instagram) appka odmítne a řekne proč. Crew vidí zápisy ostatních.

## Fáze 3 "Komunita" (build 6)
- Spot jde zveřejnit pro všechny: na kartě svého spotu Zveřejnit pro komunitu, pod přezdívkou nebo anonymně. Fotky se zveřejní zmenšené a bez polohy, u spotů z importu ve výchozím stavu bez fotek. Zveřejnění jde kdykoli zrušit.
- Na mapě jsou veřejné spoty od ostatních jezdců (i bez iCloudu). Stahují se podle toho, kam se díváš, při velkém oddálení appka napíše "Přibliž mapu pro komunitní spoty".
- Cizí spot nejde upravit, jen k němu přidat fotky. Autor je dostane ke schválení (upozornění a menu > Fotky ke schválení) a schválí nebo odmítne.
- Stav spotu: Stojí, Zmetalovaný, Zbouraný, s datem a kdo to nahlásil. Zmetalovaný a zbouraný spot je na mapě vybledlý.
- Hodnocení veřejných spotů od všech. Štítky Nové (zveřejněné za 2 týdny) a Top (nejlépe hodnocené) na kartě i na mapě, ve filtru volby Nové, Top a Jen moje.
- Nahlásit spot nebo fotku (nevhodné, soukromý pozemek, nebezpečné, spam) a zablokovat jezdce. Nahlášené zmizí hned u tebe, po 3 nahlášeních všem. Před prvním příspěvkem pravidla komunity.
- Body za spoty, fotky, popisy a updaty stavu, sedm odznaků a žebříček v menu. Jen pro radost, žádné odměny.

## Opravy po buildu 5 (2026-12-01)
- Po změně přezdívky se synchronizace zasekla na "Zbývá nahrát: 1 změna". Opraveno, po aktualizaci se změna sama dorovná. Když iCloud nějakou změnu opakovaně odmítne, appka to ukáže v menu > Účet a nezasekne se.
- Sdílet s crew v buildu 5 hlásilo chybu "Cannot create new type cloudkit.share". Opraveno v iCloudu (schéma), funguje i v buildu 5 bez aktualizace. Seznam, u kterého sdílení selhalo, stačí sdílet znovu.
- Chyby iCloudu se ukazují srozumitelně (třeba "iCloud teď není dostupný"), s krátkým kódem na konci pro nás.

## Fáze 2 "Crew" (build 5, iCloud zapnutý)
- Seznamy spotů: v menu Seznamy a crew, nový seznam, přejmenování, smazání. Z karty spotu tlačítkem Seznamy dáš spot do jednoho nebo víc seznamů.
- Seznam jde ukázat na mapě: nahoře je pak kapsle s názvem seznamu a křížkem, filtr ukazuje "Zobrazeno X z Y". Seznam jde vybrat i v trychtýři.
- Když je na mapě vybraný seznam, nový spot se do něj rovnou přidá.
- Crew: seznam jde sdílet odkazem (Sdílet s crew). Kdo odkaz otevře, vidí spoty seznamu na své mapě a může přidávat spoty a fotky. Zakladatel může sdílení zrušit, člen může odejít a jeho spoty mu zůstanou.
- U spotu od někoho z crew je na kartě "Přidal" a jeho přezdívka.
- Hodnocení spotu: 1 až 5 hvězd, na kartě průměr, počet hodnocení a kdo jak hodnotil.
- Účet v menu: přezdívka pro crew (žádná registrace, účet je iCloud v telefonu) a stav zálohy do iCloudu.
- Záloha do iCloudu: spoty, fotky, seznamy a hodnocení se uloží do tvého soukromého iCloudu a objeví se na tvých dalších zařízeních. Smazáním appky o spoty nepřijdeš. Spoty, které už v telefonu máš, se nahrají samy.

## 0.1 (rozpracováno, simulátor a build z Xcode na vlastní iPhone)
- Nahoře na mapě jen tři kulatá tlačítka: vlevo menu, vpravo přepínač mapa / letecká a filtr (trychtýř s červeným číslem, kolik voleb je zapnutých). Řádek malých ikonek typů je pryč, typy se vybírají v trychtýři.
- Přepínač mapy má ikonku složené mapy ve stejné barvě jako trychtýř, bez modré. Při letecké mapě je ikonka plná.
- Burger menu vyjede zleva přes celou obrazovku. Zavírá se křížkem vlevo nahoře nebo tahem doleva.
- V menu je položka Jazyk: otevře Spotr v Nastavení iPhonu, kde jde přepnout angličtina a čeština jen pro Spotr.
- Žádné ukázkové spoty: nová instalace začíná s prázdnou mapou a ukázkové spoty z dřívějších buildů se při spuštění smažou. Tvoje vlastní a importované spoty zůstávají.
- Celý filtr je jednodušší: všechny typy v jedné mřížce s ikonkou a počtem spotů, pod tím odkud spoty jsou. Žádné kategorie.
- Burger menu vlevo nahoře: Import mapy, Jazyk, O appce (verze, zdrojový kód, nápady a chyby) a Zásady soukromí.
- Přepínač mapa / letecká je nahoře vedle filtru (dřív byl dole nad + a nebyl vidět).
- Nové typy spotů Curved wallride (zakřivená zeď) a Drop (seskok z vysoké hrany). Import je pozná i z názvu (curved wall, drop, drop off, drop in, seskok).
- Přidání spotu z fotky bez polohy: rovnou se píše, kde spot je. Hledání nabízí místa a adresy už při psaní a po výběru mapu přiblíží tak blízko, že jde spot hned uložit.
- Ťuk nebo posun mapy při přidávání zmenší panel dolů na jeden řádek, ať je vidět mapa. Ťuk na panel (nebo tah nahoru) ho zase zvětší.
- Při přidávání spotu vyplníš všechno najednou: typ, název, další typy, popis, vyhazování, nejlepší doba a další fotky. Nad tlačítkem Uložit je pořád vidět "Vyplněno X z 6" a co chybí. Uložit jde i bez vyplnění.
- Přidání víc fotek najednou: u každého spotu je ukazatel vyplnění a "Vyplnit podrobnosti" se stejnými poli.
- Úprava spotu ukazuje nahoře, kolik je vyplněno.
- Spotr mluví anglicky i česky: na telefonu v češtině česky, v jakémkoli jiném jazyce anglicky. Platí i pro Sdílet > Spotr a hlášku k poloze.
- Import pozná typ spotu a vyhazování i z víc anglických slov (manny pad, planter, wedge, kicker, banister, kicked out, guards).
- Appka se jmenuje Spotr.
- Mapa spotů na ztlumené Apple mapě bez obchodů a restaurací, ať vyniknou spoty.
- Z dálky se spoty slučují do koleček s počtem. Kolečko je rozdělené barvami podle toho, kolik je v něm railů, beden, schodů a transitionů.
- Při přiblížení na čtvrť je každý spot barevná tečka, na ulici ikonka typu (rail, downrail, bedna, schody, gap, bank a další).
- Ťuknutí na kolečko přiblíží mapu na jeho spoty. Ťuknutí na spot otevře kartu s typem a popisem.
- Piny při objevení lehce doskočí na mapu.
- Karta spotu: nahoře fotka (víc fotek se posouvá prstem), pod ní název, typy, popis, jak moc tam vyhazují a nejlepší doba. Spot bez fotky má barevnou hlavičku s ikonkou a tlačítkem Přidat fotku.
- Tlačítko Navigovat nabídne Apple Maps nebo Google Maps.
- Tlačítko Sdílet pošle název spotu a odkaz na jeho polohu v Apple Maps (funguje i bez appky).
- Úprava spotu: název, hlavní typ, další typy, fotky, popis, vyhazování (nevím / v pohodě / občas / hned) a nejlepší doba.
- Jeden spot může mít víc typů, třeba bank s bednou. Na mapě je vidět hlavní typ.
- Spot jde smazat, appka se předtím zeptá.
- Fotky zůstávají jen v telefonu, zmenšené, a appka z nich maže polohu (GPS). Přístup ke galerii appka nepotřebuje, vybíráš jen konkrétní fotky.
- Nový spot přidáš tlačítkem + vpravo dole: z fotky, nebo rovnou pinem na mapě.
- Spot z fotky: appka přečte z fotky polohu a otevře satelitní mapu přímo na tom místě. Posuneš mapu, ať pin sedí přesně na railu, vybereš typ a uložíš. Název a popis jsou nepovinné, appka sama navrhne jméno podle typu a ulice.
- Spot jde přidat i přímo z Galerie: Sdílet > Spotr.
- Víc fotek najednou: v Galerii vybereš celé album spotů (až 100 fotek) a dáš Sdílet > Spotr, nebo v appce + > Z fotek vybereš víc fotek. Appka se zeptá, jestli je to jeden spot, nebo víc spotů.
- Víc spotů: appka rozdělí fotky podle polohy, fotky do 30 m od sebe jsou jeden spot (druhý úhel stejné překážky). Ze 32 fotek, kde 7 jsou druhé úhly, tak udělá 25 spotů. Před uložením je vidíš v seznamu, vybereš typy, můžeš spot vynechat, nebo rozdělit, když appka spojila dva různé.
- Když je fotka do 25 m od spotu, který už máš, appka nabídne přidat fotky k němu místo nového spotu.
- Fotky bez polohy se po uložení otevřou jedna po druhé na mapě, ať je umístíš ručně.
- Jeden spot se všemi fotkami: otevře se doladění pinu jako u jedné fotky a ke spotu se uloží všechny fotky.
- Při přidávání spotu je fotka velká nahoře v panelu a mapa je menší. Ťuknutím se fotka otevře přes celou obrazovku, jde přiblížit dvěma prsty nebo dvojitým ťuknutím a zavřít tahem dolů. Hodí se, když z malé fotky nepoznáš, jaký je to typ. Totéž funguje v seznamu u víc spotů.
- Fotka na kartě spotu se ťuknutím otevře přes celou obrazovku se zoomem. Víc fotek se posouvá do stran, počítadlo ukazuje, kolikátá fotka to je (třeba 2 / 3).
- Letecká mapa: malé kulaté tlačítko nad + přepíná obyčejnou mapu a satelit se jmény ulic. Appka si volbu pamatuje.
- Karta spotu má pohled z ulice: náhled Apple Look Around (ťuknutím přes celou obrazovku, jde se rozhlížet a popojíždět). Kde Apple pokrytí nemá, náhled se neukáže.
- Tlačítko "Otevřít ve Street View" otevře Google Street View přímo na místě spotu (v appce Google Maps, když ji máš, jinak na webu).
- Fotka bez polohy (screenshot, fotka z Instagramu) nebo spot bez fotky: najdeš místo na mapě, vyhledáš adresu, nebo ťukneš na Moje poloha. Tvoje poloha se nikam neukládá.
- Na mapě při přidávání vidíš i spoty, které už existují, ať nevznikají dvojice.
- Po uložení se mapa posune na nový spot a otevře jeho kartu.
- Import map: tlačítko + > Import mapy. Vložíš odkaz na Google My Maps (i krátký odkaz maps.app.goo.gl) a appka si mapu sama stáhne, včetně fotek.
- Import souborů KML, KMZ, GPX, GeoJSON a CSV (i z českého Excelu se středníkem). Soubor jde otevřít ve Spotr i rovnou z appky Soubory.
- Před uložením kontrola: vrstvy a barvy pinů z původní mapy převedeš na typy spotů (třeba "červená = rail"), nebo je vůbec neimportuješ (třeba skateparky). Appka umí poznat typ i z názvu spotu (rail, schody, ledge, gap, hubba...).
- Spoty do 25 m od spotu, který už máš, appka nabídne sloučit, nebo přeskočit. Opakovaný import stejné mapy nic nezdvojí.
- Fotky z mapy se stahují na pozadí, spoty jsou na mapě hned. U spotu je vidět, odkud a kdy byl naimportovaný.
- Filtr nahoře na mapě: ťukni na kategorii (Rail, Bedna, Schody a gap, Transition, Random jib) a uvidíš jen ji, další ťuky přidávají další kategorie. Pod lištou je vidět, kolik spotů se zobrazuje, a jde filtr jedním ťukem zrušit.
- Tlačítko filtru vlevo otevře celý filtr: jednotlivé typy (třeba jen downraily), počet spotů u každého typu, "Jen moje" a odkud spoty jsou (přidané v appce, konkrétní importovaná mapa).
- Appka si filtr pamatuje i po zavření.
- Filtr počítá i s dalšími typy spotu: "Schody" ukážou i rail, který má schody jako další typ.
- Nový typ spotu Manual pad (nízká plocha se stupněm) s vlastní ikonkou.
- Typ Ostatní je teď Random jib: cokoli divného na jízdu (socha, kameny, pneumatika), s novou ikonkou.
- Karta spotu ukazuje, kolik je vyplněno (třeba "Vyplněno 3 z 6") a co chybí. Tlačítko "Přidat víc informací" otevře úpravu. U právě přidaného spotu je to hned nahoře.
- Import ze seznamu Google Map bere víc z poznámky u místa: typ, krátký název (u špendlíků a míst, která mají jen adresu) a celou poznámku jako popis.
- Import pozná z popisu i vyhazování, třeba "instant bust" = vyhazují hned.
- Spotr má ikonu (zatím pracovní): bílý pin s railem na modrém pozadí.
- Seznam uložených míst z Google Map přes sdílecí odkaz (experimentální, Google to může kdykoli zavřít).
- Skateparky a haly se při importu ve výchozím stavu neimportují (Spotr je jen street). Appka je pozná podle názvu, popisu nebo vrstvy a jednotlivý park jde přesto importovat.
- U seznamu z Google Map dostanou připnuté špendlíky bez jména název z poznámky (třeba "Steep bank gap") a typ se pozná i z poznámky.
- Při importu jdou smazat ukázkové spoty.
- Zblízka se ikonky, které by se překrývaly, spojí do kolečka. Ťuk na kolečko se spoty na jednom místě nabídne jejich seznam.
