# SPOTY

iPhone appka postavená na mapě pro freestyle sporty (BMX, skate, scoot, inline a další). Jezdci si na streetu hledají spoty, ukládají je a sdílí. Spoty má být volná, jednoduchá a funkční komunitní databáze spotů: bez komerčního záměru, přispívají všichni. Autor: Krystof (filmař, ne programátor).

Stav: založený workspace (2026-11-29), zatím bez kódu. Zadání a plán doplní Krystof v první pracovní session. Začni v `docs/roadmap.md`.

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
- `docs/decisions.md` rozhodnutí s datem
- `docs/changelog.md` co uvidí uživatelé, pro What's New

Mimo git, vedle repa v `SPOTY/`: `assets/` (ikony, art, store obrázky), `backups/` (buildy, zálohy), `inbox/` (nápady, bugy, screenshoty, `inbox.md`).

## Jak buildit
Zatím není co. Až vznikne Xcode projekt, doplň sem postup (lokální build, CI, TestFlight podle `docs/app-store.md`).
