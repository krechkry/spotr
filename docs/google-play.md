# Google Play (Android)

Stav a postup vydání Android verze Spotru. Kliká Krystof, Claude připraví build, texty a checklist.

## Důležité: 14 dní testu před zveřejněním
Nový osobní vývojářský účet Google Play musí mít před zveřejněním v obchodě **uzavřený test aspoň 14 dní s aspoň 12 testery**, kteří mají test zapnutý celou dobu. Teprve potom jde požádat o produkční přístup. Proto je cíl na úterý 2026-12-15 **funkční build k testu**, ne Play Store.

## Build
- Debug APK (na zkoušku, instalace přímo do telefonu): v `android/` spusť `gradle --no-daemon assembleDebug`, soubor je `android/app/build/outputs/apk/debug/app-debug.apk`. Stáhnout jde i z CI (`Build Android app` > Artifacts > `spotr-debug-apk`).
- Podepsaný AAB pro Google Play: `gradle --no-daemon bundleRelease`, soubor `android/app/build/outputs/bundle/release/app-release.aab`. Potřebuje upload klíč (níž).
- Číslo verze a buildu: `versionName` a `versionCode` v `android/app/build.gradle.kts`. Každé nahrání do Google Play potřebuje vyšší `versionCode`.

## Upload klíč (jednou)
- Klíč je mimo repo: `~/.spotr/spotr-upload.jks` a `~/.spotr/keystore.properties` (`storeFile`, `storePassword`, `keyAlias`, `keyPassword`). Nikdy do gitu.
- Google Play App Signing: Google drží podpisový klíč appky, my jen upload klíč. Když se upload klíč ztratí, jde ho přes Google Play Console vyměnit.
- Záloha klíče a hesla: do správce hesel Krystofa, ne do repa ani `backups/` v gitu.

## Checklist pro Krystofa (Google Play Console)
- [ ] Vývojářský účet Google Play (jednorázový poplatek 25 USD, ověření identity). Osobní, nebo organizace (organizace nemá povinných 14 dní testu, ale potřebuje D-U-N-S číslo).
- [ ] Vytvořit appku: název Spotr, výchozí jazyk čeština nebo angličtina, zdarma, appka (ne hra).
- [ ] Nastavení appky: zásady ochrany soukromí (odkaz na `docs/privacy.md` zveřejněné na webu), přístup k appce (přidávání potřebuje přihlášení Apple ID, popsat pro review), reklamy: ne, hodnocení obsahu (dotazník), cílová skupina, Bezpečnost dat (poloha jen při přidání spotu, fotky veřejně, nic se neprodává).
- [ ] Interní test: nahrát AAB, přidat testery (e-maily), poslat odkaz.
- [ ] Uzavřený test s 12+ testery na 14 dní.
- [ ] Po 14 dnech: žádost o produkci, texty obchodu, screenshoty, ikona 512 px, grafika 1024 x 500.

## Odkazy na spot (App Links)
Aby odkaz `https://krechkry.github.io/spotr/spot?<kód>` otevřel appku, musí na `https://krechkry.github.io/.well-known/assetlinks.json` ležet soubor s SHA-256 otiskem podpisového klíče (z Google Play Console > App Signing). To je kořen domény `krechkry.github.io`, ne složka `spotr/`, takže by šel do repa `krechkry/krechkry.github.io`. Zveřejní se až po souhlasu Krystofa. Do té doby otevírá appku odkaz `spotr://spot?<kód>` a webová stránka spotu.
