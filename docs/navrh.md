# Návrh: research a postup (2026-11-29)

Podklad pro první rozhodnutí. Vychází ze zadání (chat s jezdci, 2026-11-29) a z researche níže. Nic z toho zatím není postavené. Co je potřeba schválit, je v sekci "Co potřebuju od Krystofa".

## Zadání shrnuté do jedné věty
Jednoduchá mapa spotů, kde spot vznikne z fotky skoro sám, dá se doladit na metr přesně, má barvu podle typu, po ťuknutí hned ukáže fotku a popis, jde sdílet jako seznam v Google Maps a umí "sníst" cizí mapu (Google seznam nebo mapu typu BCN / Vídeň) včetně fotek. Zdarma, bez paywallu, ať to není otravné.

Hlavní problém, který to řeší: "moje mapa s 800 piny je nefunkční, pokud nejede někdo se mnou". Piny bez fotky a popisu nikomu dalšímu nic neřeknou.

## Pevná podmínka: nula korun
Krystof nechce platit za hosting ani nic dalšího. Návrh je postavený tak, že **jediný náklad je Apple Developer účet (99 USD ročně)**, který už je potřeba kvůli TestFlightu a App Store tak jako tak. Všechno ostatní je zdarma a bez platební karty:

| Co | Řešení | Cena | Proč |
|---|---|---|---|
| Mapa | Apple Maps (MapKit) | 0 | V iPhone appce zdarma bez limitů a bez klíče. Google Maps SDK chce API klíč a fakturační účet s kartou. Satelitní pohled má MapKit taky. |
| Databáze spotů a fotky | Apple CloudKit (veřejná databáze) | 0 | Součást Apple Developer účtu. Bez serveru, o který by se někdo musel starat, bez karty. Limity rostou s počtem uživatelů (viz Rizika). |
| Účty | iCloud účet v telefonu | 0 | Žádná registrace ani heslo. Číst jde i bez účtu, přispívat s iCloudem. |
| Soukromé a crew seznamy | CloudKit sdílení (jako sdílené poznámky) | 0 | Data leží v iCloudu uživatelů, ne u nás. |
| Build a CI | GitHub Actions | 0 | Veřejné repo má macOS buildy zdarma. |
| Web (odkazy, později prohlížení) | GitHub Pages | 0 | Žádná vlastní doména není potřeba. |

Proč ne ostatní "free" služby: Supabase free se po týdnu bez provozu uspí a má 1 GB na fotky. Firebase od roku 2024 chce pro ukládání fotek tarif s kartou. Cloudflare R2 chce kartu. Vlastní server někdo musí platit a hlídat.

Daň za CloudKit: appka je jen pro Apple (iPhone, iPad, Mac, web přes CloudKit JS). Android by později potřeboval jiné řešení. Proto data o spotech budeme pravidelně exportovat do otevřeného souboru (GeoJSON), aby komunitě patřila a šla kdykoli přenést jinam.

## Jak to bude fungovat (z pohledu jezdce)

### 1. Spot z fotky (hlavní věc)
- **Ze sdílení:** v Galerii vybereš fotku, dáš "Sdílet", vybereš Spotr. Appka přečte GPS z fotky, otevře satelitní mapu přiblíženou na to místo, ty posuneš pin přesně na rail (GPS bývá mimo i 15 m), vybereš typ, případně napíšeš pár slov, uložíš. Cíl: do 10 vteřin.
- **Hromadně:** v appce vybereš 30 fotek najednou. Fotky do cca 30 m od sebe se spojí do jednoho spotu. Vznikne seznam "rozpracovaných" spotů, které jen projedeš a potvrdíš.
- **Doplň fotky k pinům:** pro importované piny bez fotky appka (jen v telefonu, nic se neposílá) najde v galerii fotky pořízené do 50 m od pinu a nabídne je. Tohle řeší těch 800 pinů bez ručního nahrávání každé fotky zvlášť.
- **Bez GPS ve fotce** (screenshot, fotka z Instagramu, vypnutá poloha): pin dáš ručně na mapě nebo vyhledáš adresu.
- **Soukromí:** z fotky se před nahráním vždy smaže GPS a ostatní metadata. Veřejná je jen poloha spotu, kterou jsi sám potvrdil. Tvoje poloha se nikdy neukládá.

### 2. Mapa a typy spotů
Čistě street spoty. Skateparky a DIY v appce nejsou (rozhodnuto 2026-11-29).

Čtyři barevné kategorie, uvnitř každé konkrétní typy v odstínech té barvy (aktualizace podle Krystofa 2026-11-29):

| Kategorie | Barva | Typy (každý má vlastní ikonku) |
|---|---|---|
| Rail | červená | rail rovný, rail nahoru/dolů (handrail) |
| Bedna | modrá | bedna rovná (ledge, manual pad), bedna nahoru/dolů (hubba) |
| Schody a gap | žlutá | schody, gap (mezera) |
| Transition | fialová | rádius (quarterpipe typ), bank (nahrnutá rovina), wallride (nahnutá rovina do stěny) |
| Ostatní | šedá | co se nevejde jinam |

Spot může mít víc typů (rail podél schodů), na mapě se ukazuje ten hlavní.

**Stupně přiblížení:**
- **Z dálky (město, země):** shluky jako barevné kolečko s číslem, kolečko rozdělené podle podílu kategorií (hned vidíš "tady je hodně railů").
- **Středně (čtvrť):** barevné tečky, jedna tečka = jeden spot, barva = kategorie.
- **Zblízka (ulice):** konkrétní ikonka typu v odstínu barvy kategorie (rail dolů vypadá jinak než rail rovný). Barva + tvar, takže to funguje i pro barvoslepé.
- **Úplně zblízka:** ikonka se může zvětšit a ukázat malou náhledovou fotku.

- Další vlastnosti jako štítky: povrch, počet schodů, krytý (když prší), osvětlený.
- Filtr nahoře: kategorie, konkrétní typy, "Nové", "Top", jen můj seznam.
- **Výkon:** shlukování umí Apple nativně. Appka stahuje jen spoty ve výřezu mapy a pamatuje si je offline. 800 pinů je v pohodě, tisíce taky.

### 2b. Co vyniká na mapě
- **Nově přidané** (posledních 14 dní): pin má jemně pulzující kroužek a štítek NEW. Filtr "Nové" ukáže jen je.
- **Nejlépe hodnocené:** větší pin s korunkou nebo plamínkem. Počítá se z hodnocení i z počtu hodnotících, aby jeden hlas pět hvězd nepřebil spot se stovkou hodnocení. Filtr "Top" a seznam "Top spoty v okolí".
- Volitelně později: "Hot" (hodně updatů a návštěv za poslední týden).

### 2c. Vzhled: směr Waze
Cíl: hravá, přehledná mapa s výraznými kreslenými ikonkami, ne strohé technické piny. Je to freestyle mapa, má to bavit.

Dvě úrovně, obě zdarma:
1. **Apple Maps se ztlumeným podkladem** (napřed): Apple umí mapu zešednout a skrýt restaurace, obchody a další šum. Waze dojem pak dělají hlavně naše ikonky, animace (pin "doskočí" na mapu, NEW pulzuje), velké přátelské karty a zvuky/haptika. Satelit na dolaďování pinu zůstává.
2. **Úplně vlastní mapa** (později, pokud bude chuť): MapLibre (otevřená knihovna) + OpenFreeMap (podklady z OpenStreetMap zdarma, bez klíče a registrace). Barvy ulic, budov a parků si navrhneme sami v editoru Maputnik, třeba tmavá mapa s neonovými spoty. Daň: víc práce, OpenFreeMap nemá garance dostupnosti (dá se později hostovat jinde) a satelit by dál byl z Apple Maps.

Doporučení: začít úrovní 1 a vlastní ikonkami. Ty uděláme rovnou ve stylu, který přežije i přechod na úroveň 2. Ikonky může navrhnout Krystof (art je vyhrazený, `TRADEMARK.md`), nebo je připravím jako první verzi.

### 2d. Gamifikace a žebříčky
- **Přezdívka** místo jména. Volitelná.
- **Anonymní přidání:** u každého spotu jde zaškrtnout "přidat anonymně". Veřejně se neukáže, kdo ho přidal. Kvůli moderaci je spot interně svázaný s účtem, ale nikdo jiný to nevidí. Anonymní spoty se nepočítají do veřejného žebříčku (jinak by šlo dopočítat, kdo je přidal), jen do tvých soukromých statistik.
- **Body:** nový spot, první fotka ke spotu, update stavu ("ještě stojí", "zmetalovaný"), oprava polohy. Body za nový spot se připíšou až po ověření (jiný jezdec potvrdí, nebo 7 dní bez nahlášení), aby se nevyplatilo spamovat falešné spoty.
- **Žebříčky:** město, země, celkově, za měsíc i za celou dobu.
- **Odznaky:** třeba "Rail hunter" (10 railů), "Gap scout", "Strážce" (hodně updatů stavu), "První v městě".
- **Pozor na tajné spoty:** body nesmí tlačit lidi, aby zveřejňovali tajné spoty. Proto body i za updaty a fotky existujících spotů, ne jen za nové.

### 3. Detail spotu
Ťuk na pin = zespodu vyjede karta, nahoře hned fotka (posouvání mezi fotkami), pod ní:
- typ a štítky
- **vyhazování (bust):** v pohodě / občas / vyhazují hned
- **nejlepší doba:** třeba "neděle, večer po 19:00"
- popis volným textem
- hodnocení (1 až 5) a kolik lidí hodnotilo
- **stav a updaty:** "ještě stojí" potvrzeno před X dny, "zmetalovaný" (skatestopper), "zbouraný". Každý může poslat update s fotkou.
- tlačítka: Uložit do seznamu, Navigovat (otevře Apple/Google Maps), Sdílet

### 4. Seznamy a sdílení (jako uložená místa v Google Maps)
- Každý spot může být ve tvých seznamech: "Praha street", "Na výlet BCN", "Crew".
- Seznam má tři úrovně: **jen já**, **crew přes odkaz** (kdo má odkaz, vidí a může přidávat), **veřejný** (komunita).
- **Výchozí stav je soukromý.** Street kultura má tajné spoty, které po zveřejnění rychle zmetalujou. Do veřejné databáze jde spot jen tvým výslovným krokem.
- Odkaz na seznam funguje i pro někoho bez appky (později jednoduchá webová stránka na GitHub Pages).

### 5. Import (povinný)
Research ukázal, že "Google mapa" může znamenat dvě různé věci a každá se importuje jinak:

| Zdroj | Co umí | Jak |
|---|---|---|
| **Google My Maps** (vlastní mapy, tak jsou dělané mapy typu Vídeň a nejspíš i BCN) | Souřadnice, názvy, popisy, barvy vrstev, často i fotky | Export KML/KMZ (umí autor, u veřejné mapy i kdokoli, kdo ji vidí). Do Spotr vložíš odkaz nebo soubor. **Nejspolehlivější cesta.** |
| **Seznam uložených míst v Google Maps** (Uložené > tvůj seznam) | Názvy a polohy | Vložíš sdílecí odkaz na seznam, appka ho načte. Google na to nemá oficiální rozhraní, funguje to přes stejnou cestu jako web Google Maps, takže to Google může kdykoli rozbít. Bude to označené jako "experimentální". |
| **Google Takeout** (export všech tvých dat) | U vlastních seznamů jen název a odkaz, **bez souřadnic**. Souřadnice má jen seznam "S hvězdičkou". | Jako záloha, ne hlavní cesta. |
| Jedno místo z Google Maps | Poloha | Sdílet > Spotr. Z odkazu se vytáhnou souřadnice. |
| Soubory GPX, GeoJSON, CSV se souřadnicemi | Polohy | Prostě otevřít ve Spotr. |

Po importu: barvy vrstev z My Maps se nabídnou k převedení na typy spotů (třeba "červená vrstva = rail"), duplicity do 25 m od existujícího spotu se nabídnou ke sloučení.

**Cizí mapy a autorská práva:** importovat cizí mapu do svého soukromého seznamu je v pohodě. Zveřejnit cizí fotky v komunitní databázi bez souhlasu autora ne. Appka u importovaných spotů uloží zdroj (odkaz na původní mapu) a při zveřejňování upozorní. Fotky z cizí mapy zůstanou soukromé, dokud je nenahradí vlastní fotka nebo autor nesouhlasí.

## Konkurence (stav 11/2026)
- **CityLegends** (Skate, BMX, Parkour): pěkně udělané, ale hra o vlastnictví spotů přes videa, souboje a nákupy v appce. Paywall.
- **Smap**, **MobMaps**: předplatné na podstatné funkce.
- **ShredMap**: zdarma, komunitní, street i BMX. Nejbližší konkurent, stojí za to vyzkoušet a poučit se.
- **Sk8pots**, **SkateApp**: zdarma, ale jednoduché nebo nedodělané (SkateApp ještě neumí přidávat spoty).
- **Weby typu Vienna Spotmap**: Google My Maps vložené na WordPress, barvy pinů jako legenda. Funguje, ale spot nemá pořádný detail a přidat spot jde jen přes kontaktní formulář.

Čím bude Spotr jiné: zdarma navždy a bez zamčených funkcí, otevřená data, spot z fotky na pár ťuků, import Google map, BMX a scoot jako rovnocenní (ne "skate appka, kde se toleruje BMX"), soukromé a crew seznamy pro tajné spoty.

## Technika (pro Claude, Krystof může přeskočit)
- SwiftUI, iOS 17+ (nové MapKit API pro SwiftUI), iPhone napřed.
- MapKit: shlukování anotací, satelitní/hybridní mapa pro dolaďování pinu.
- Lokální úložiště SwiftData jako offline cache. Spoty se stahují po oblastech (dotaz CloudKit podle polohy, případně dlaždice podle geohashe).
- CloudKit: veřejná databáze (komunitní spoty, hodnocení, updaty, nahlášení), soukromá databáze + CKShare (osobní a crew seznamy).
- Fotky: zmenšit na cca 1600 px (asi 300 kB) + náhled 300 px, metadata pryč před nahráním.
- GPS z fotky: ImageIO nad souborem z PhotosPickeru (loadFileRepresentation). Share Extension přijme obrázek jako soubor. Na zařízení ověřit, jestli Share Extension dostane GPS. Fóra se rozcházejí a uživatel ji může vypnout v "Možnostech" při sdílení. Záloha: otevřít fotku přes výběr v appce.
- "Doplň fotky": PhotoKit s přístupem ke galerii (jen pokud uživatel povolí), hledání podle polohy a času, všechno lokálně.
- Import: parser KML/KMZ (XML + zip), GPX, GeoJSON, CSV. Google seznamy přes veřejný sdílecí odkaz, izolované v jednom modulu, aby rozbití na straně Google nerozbilo nic jiného.
- App Store pravidlo 1.2 (obsah od uživatelů): povinné nahlašování, blokování uživatelů, podmínky užívání a moderace. Jinak to Apple neschválí.
- Moderace: nahlášení, automatické skrytí po N nahlášeních, admin režim v appce pro Krystofa.
- Otevřená data: pravidelný export veřejných spotů do GeoJSON (GitHub Actions + CloudKit Web Services), licence ODbL.

## Postup po fázích

**Fáze 0: příprava (teď)**
- Krystof schválí směr (níže) a pošle do `inbox/` testovací data: export nebo odkaz na svoji mapu s 800 piny a odkaz na BCN mapu. Na reálných datech hned uvidíme, jaký typ importu je potřeba.
- Ověřit v CloudKit konzoli aktuální limity zdarma.

**Fáze 1: "Moje mapa" (jen v telefonu, první TestFlight)**
Mapa s barevnými kategoriemi a ikonkami podle přiblížení (Apple Maps ztlumené), detail s fotkou, spot z fotky (výběr v appce + Sdílet z Galerie), dolaďování pinu na satelitu, import My Maps / Google seznam / soubory, filtry, navigace. Data zatím jen v telefonu. Už tohle udělá ze 800 pinů použitelnou mapu.

**Fáze 2: "Crew"**
Synchronizace přes iCloud, seznamy, sdílení seznamu odkazem s kamarády, "Doplň fotky" z galerie.

**Fáze 3: "Komunita"**
Veřejná databáze, zveřejnění spotu, hodnocení, updaty stavu, nahlašování a moderace, přezdívka, anonymní přidání, zvýraznění Nové a Top, body, žebříčky a odznaky. Odeslání do App Store.

**Fáze 4: "Otevřená data" a dál**
Export GeoJSON, jednoduchý web pro prohlížení sdílených seznamů, případně Android.

## Rizika
- **Limity CloudKitu nejsou úplně jasné.** Apple oficiální čísla přestal ukazovat. Podle vývojářů začíná veřejná databáze zhruba na 10 GB fotek a roste s každým aktivním uživatelem, starší ceník zmiňuje platby za překročení. S malými fotkami (300 kB) se do 10 GB vejde přes 30 000 fotek. Ověříme v konzoli a appka bude hlídat velikost fotek.
- **Import Google seznamů** je neoficiální a může přestat fungovat. My Maps (KML) je stabilní.
- **GPS ve sdílené fotce** může uživatel vypnout. Appka to pozná a nabídne ruční pin.
- **Moderace** v komunitě bude potřeba, jakmile appka bude veřejná. Ve fázi 1 a 2 ne.

## Co potřebuju od Krystofa
1. Souhlas se směrem: Apple Maps + CloudKit, iPhone napřed, jediný náklad Apple Developer účet (počítám, že ho už máš kvůli jiným appkám).
2. ~~Testovací data do `inbox/`~~ Hotovo 2026-11-29: Krystofova mapa je Google My Maps, odkaz je v soukromém `inbox/inbox.md`. Nic dalšího nepřijde, BCN mapa nebude.
3. Souhlas s výchozím soukromím: nový i importovaný spot je soukromý, zveřejňuje se ručně.
4. Ikonky: navrhneš je sám, nebo mám připravit první verzi?

## Zdroje
- Export uložených míst, Takeout a jeho omezení: [dev.to: Exporting Google Saved Places](https://dev.to/kasuboski/exporting-google-saved-places-354n), [gist: export Google Maps listu](https://gist.github.com/ForceGT/bbb9423e2d23e9639672a390933eb710), [Google Data Portability: Maps (your places)](https://developers.google.cn/data-portability/schema-reference/local_actions)
- My Maps export (KMZ s fotkami, KML odkaz): [My Maps Schema Reference](https://developers.google.com/data-portability/schema-reference/mymaps), [Share, download, or print your map](https://support.google.com/mymaps/answer/3109452?hl=en), [Maps and latlong (forum)](https://discuss.google.dev/t/maps-and-latlong/51312)
- CloudKit limity: [Apple forum 665612](https://developer.apple.com/forums/thread/665612), [Apple forum 757065](https://developer.apple.com/forums/thread/757065), [Swift forums: ceník](https://forums.swift.org/t/questions-regarding-the-fee-for-the-public-container-of-cloudkit/40213)
- GPS z fotek na iOS: [Apple: Manage location metadata in Photos](https://support.apple.com/guide/personal-safety/ips0d7a5df82), [PHPicker a EXIF bez oprávnění](https://itnext.io/the-right-way-to-use-phpicker-and-retrieve-exif-data-without-requesting-library-permissions-in-336c13f87e3f), [Apple forum 694430 (share extension)](https://developer.apple.com/forums/thread/694430), [WebKit bug 257534](https://bugs.webkit.org/show_bug.cgi?id=257534)
- Vlastní vzhled mapy zdarma: [OpenFreeMap quick start](https://openfreemap.org/quick_start/), [MapLibre styly](https://maplibre.org/flutter-maplibre-gl/concepts/styles/)
- Konkurence: [CityLegends](https://apps.apple.com/us/app/-/id1582785813), [Smap](https://apps.apple.com/us/app/id1465732945), [MobMaps](https://apps.apple.com/us/app/mobmaps/id6753965737), [ShredMap](https://apps.apple.com/us/app/shredmap/id6737064028), [Sk8pots](https://apps.apple.com/uy/app/sk8pots/id1441893414), [SkateApp](https://apps.apple.com/cz/app/skateapp/id6444195477), [Vienna Spotmap](https://viennaskatespots.wordpress.com/)
