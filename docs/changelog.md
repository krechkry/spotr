# Changelog

Co uvidí uživatelé. Nejnovější nahoře. Bez emoji, odrážky "-".

## 0.1 (rozpracováno, simulátor a build z Xcode na vlastní iPhone)
- Appka se jmenuje Spotr.
- Mapa spotů na ztlumené Apple mapě bez obchodů a restaurací, ať vyniknou spoty.
- Z dálky se spoty slučují do koleček s počtem. Kolečko je rozdělené barvami podle toho, kolik je v něm railů, beden, schodů a transitionů.
- Při přiblížení na čtvrť je každý spot barevná tečka, na ulici ikonka typu (rail, downrail, bedna, schody, gap, bank a další).
- Ťuknutí na kolečko přiblíží mapu na jeho spoty. Ťuknutí na spot otevře kartu s typem a popisem.
- Piny při objevení lehce doskočí na mapu.
- Pár ukázkových spotů v Praze a Brně, ať je na mapě co vidět.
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
- Fotka bez polohy (screenshot, fotka z Instagramu) nebo spot bez fotky: najdeš místo na mapě, vyhledáš adresu, nebo ťukneš na Moje poloha. Tvoje poloha se nikam neukládá.
- Na mapě při přidávání vidíš i spoty, které už existují, ať nevznikají dvojice.
- Po uložení se mapa posune na nový spot a otevře jeho kartu.
- Import map: tlačítko + > Import mapy. Vložíš odkaz na Google My Maps (i krátký odkaz maps.app.goo.gl) a appka si mapu sama stáhne, včetně fotek.
- Import souborů KML, KMZ, GPX, GeoJSON a CSV (i z českého Excelu se středníkem). Soubor jde otevřít ve Spotr i rovnou z appky Soubory.
- Před uložením kontrola: vrstvy a barvy pinů z původní mapy převedeš na typy spotů (třeba "červená = rail"), nebo je vůbec neimportuješ (třeba skateparky). Appka umí poznat typ i z názvu spotu (rail, schody, ledge, gap, hubba...).
- Spoty do 25 m od spotu, který už máš, appka nabídne sloučit, nebo přeskočit. Opakovaný import stejné mapy nic nezdvojí.
- Fotky z mapy se stahují na pozadí, spoty jsou na mapě hned. U spotu je vidět, odkud a kdy byl naimportovaný.
- Filtr nahoře na mapě: ťukni na kategorii (Rail, Bedna, Schody a gap, Transition, Ostatní) a uvidíš jen ji, další ťuky přidávají další kategorie. Pod lištou je vidět, kolik spotů se zobrazuje, a jde filtr jedním ťukem zrušit.
- Tlačítko filtru vlevo otevře celý filtr: jednotlivé typy (třeba jen downraily), počet spotů u každého typu, "Jen moje" a odkud spoty jsou (přidané v appce, konkrétní importovaná mapa).
- Appka si filtr pamatuje i po zavření.
- Filtr počítá i s dalšími typy spotu: "Schody" ukážou i rail, který má schody jako další typ.
- Spotr má ikonu (zatím pracovní): bílý pin s railem na modrém pozadí.
- Seznam uložených míst z Google Map přes sdílecí odkaz (experimentální, Google to může kdykoli zavřít).
- Skateparky a haly se při importu ve výchozím stavu neimportují (Spotr je jen street). Appka je pozná podle názvu, popisu nebo vrstvy a jednotlivý park jde přesto importovat.
- U seznamu z Google Map dostanou připnuté špendlíky bez jména název z poznámky (třeba "Steep bank gap") a typ se pozná i z poznámky.
- Při importu jdou smazat ukázkové spoty.
- Zblízka se ikonky, které by se překrývaly, spojí do kolečka. Ťuk na kolečko se spoty na jednom místě nabídne jejich seznam.
