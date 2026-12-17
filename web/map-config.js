// Nastaveni mapy spotu (map.html).
// ckApiToken: API token z CloudKit Console (kontejner iCloud.cz.krechler.spotr, Tokens & Keys > API Tokens),
// jen pro cteni verejne databaze a povoleny jen z adresy krechkry.github.io. Neni to tajny klic:
// je videt v kazdem prohlizeci, ktery stranku otevre. Prazdny = mapa ukaze jen hlasku (nebo ?demo).
"use strict";
window.SPOTR_CONFIG = {
  ckApiToken: "9b612e62d71c1a0efb9622b39122532cafa17326f7720443c0253a802965b62c",
  container: "iCloud.cz.krechler.spotr",
  environment: "production",
  appStoreURL: "https://apps.apple.com/app/id6841061028",
  // Az bude Android v Google Play, sem odkaz a tlacitko se ukaze samo.
  googlePlayURL: ""
};
