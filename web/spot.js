// Sdileny spot ze Spotru (od verze 1.1).
// Verejny spot: https://krechkry.github.io/spotr/spot?<kod>, kod = id spotu (16 bajtu) jako base64url, 22 znaku.
// Stranka z nej nezna nazev, typ ani polohu, spot si stahne az appka.
// Soukromy spot: spot#n=<nazev>&t=<typ>&ll=<sirka>,<delka>. Je za #, takze to prohlizec na server neposila.
// Starsi dlouhe odkazy na verejny spot (#id=<id>&n=...&t=...&ll=...) funguji dal.
// Odkaz muze napsat kdokoli: pouzije se jen to, co projde kontrolou, a text jde na stranku jen pres textContent.
// Tlacitko otevre appku: spotr://spot?<kod nebo stejne udaje>. Stejna pravidla cteni ma appka v SpotLink.swift.
// Prohlizece uvnitr appek (Instagram, Messenger) odkaz spotr:// casto zahodi: rada, co dal, je jako v crew.js.
"use strict";

// Jak dlouho po tuknuti cekat, nez se ukaze, co dal.
var WAIT_MS = 1500;
var NAME_LIMIT = 60;

// Typy spotu jako v appce (SpotType): cesky, anglicky.
var TYPES = {
  "rail-flat": ["Rail", "Rail"],
  "rail-down": ["Uprail / downrail", "Up / down rail"],
  "box-flat": ["Bedna", "Ledge"],
  "box-down": ["Upledge / downledge", "Up / down ledge"],
  "manual-pad": ["Manual pad", "Manual pad"],
  "stairs": ["Schody", "Stairs"],
  "gap": ["Gap", "Gap"],
  "drop": ["Drop", "Drop"],
  "quarter": ["Transition", "Transition"],
  "bank": ["Bank", "Bank"],
  "wallride": ["Wallride", "Wallride"],
  "curved-wallride": ["Curved wallride", "Curved wallride"],
  "other": ["Random jib", "Random jib"],
  "skatepark": ["Skate/bikepark", "Skate/bikepark"],
  "pumptrack-asphalt": ["Asfaltový pumptrack", "Asphalt pumptrack"],
  "pumptrack-dirt": ["Hliněný pumptrack", "Dirt pumptrack"],
  "bikepark": ["Skate/bikepark", "Skate/bikepark"] // starsi odkazy, od verze 1.1 jeden typ
};

var TEXTS = {
  cs: { // zbytek cestiny je v HTML, tady jen to, co se meni
    title: "Spot ve Spotru",
    copy: "Zkopírovat odkaz",
    copied: "Odkaz zkopírovaný"
  },
  en: {
    title: "A spot on Spotr",
    lead: "Someone shared a spot with you. Open it on the map in Spotr.",
    open: "Open in Spotr",
    update: "Only the map opened, without the spot? Update Spotr in the App Store.",
    failed: "Spotr didn't open?",
    inappTitle: "Button does nothing?",
    inapp: "Browsers inside Instagram, Messenger and other apps often can't open Spotr. Open the spot in Safari and tap Open in Spotr there.",
    safari: "Open in Safari",
    manual: "Still stuck? Tap ⋯ or the share icon and choose Open in browser. Or copy the link and paste it into Safari.",
    iphone: "No Spotr yet? Get it on the App Store, then come back here and tap Open in Spotr again.",
    other: "Spotr is an iPhone app. Copy the link and open it on an iPhone.",
    otherMaps: "Or see the place in the maps below.",
    copy: "Copy link",
    copied: "Link copied",
    brokenTitle: "This spot link is incomplete",
    broken: "Tap the link itself in the message, not the preview below it. If that doesn't help, hold the link in the message, copy it and paste it into Safari, or ask for a new one.",
    noapp: "No Spotr yet? It's free for iPhone.",
    download: "Get it on the App Store",
    maps: "Just the place on a map:",
    footer: "Spotr, a community map of street spots. No ads, free."
  }
};

var lang = "cs";
var timer = null;
var waiting = null; // co udelat, kdyz stranka po tuknuti zustane videt
var asked = false; // pres stranku visi systemova otazka (treba Safari: Otevrit ve Spotr?)
var copyTimer = null;

function byId(id) {
  return document.getElementById(id);
}

function show(id, visible) {
  byId(id).hidden = !visible;
}

function pickLanguage() {
  var langs = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language || "cs"];
  for (var i = 0; i < langs.length; i++) {
    var l = String(langs[i]).toLowerCase();
    if (l.indexOf("cs") === 0 || l.indexOf("sk") === 0) return "cs";
    if (l.indexOf("en") === 0) return "en";
  }
  return "en";
}

function translate() {
  if (lang === "cs") return; // cestina je primo v HTML
  var texts = TEXTS[lang];
  document.documentElement.lang = lang;
  byId("link").setAttribute("aria-label", "Spot link");
  var nodes = document.querySelectorAll("[data-t]");
  for (var i = 0; i < nodes.length; i++) {
    var key = nodes[i].getAttribute("data-t");
    if (texts[key]) nodes[i].textContent = texts[key];
  }
}

// --- Cteni odkazu ---

// Kratky kod verejneho spotu z casti za ?. Vraci null = zadny tu neni, "" = je rozbity.
// Co pridaji socialni site (fbclid=..., utm_...=..., igsh=...), se preskoci, i tecka nebo neco jineho za kodem.
// Posledni znak nese jen 2 bity, proto jen A, Q, g, w: jeden spot ma jediny platny kod.
function readCode() {
  var parts = location.search.replace(/^\?/, "").split("&");
  for (var i = 0; i < parts.length; i++) {
    var part = parts[i];
    try { part = decodeURIComponent(part); } catch (e) { /* zustane, jak prislo */ }
    var match = /^([A-Za-z0-9_-]{21}[AQgw])(?![A-Za-z0-9_-]|=.)/.exec(part);
    if (match) return match[1];
    if (part && !/^[A-Za-z0-9_.\[\]-]+=/.test(part)) return "";
  }
  return null;
}

// klic=hodnota oddelene &. Z opakovaneho klice plati prvni, rozbite kodovani se preskoci.
function readValues() {
  var values = Object.create(null);
  var parts = location.hash.replace(/^#/, "").split("&");
  for (var i = 0; i < parts.length; i++) {
    var at = parts[i].indexOf("=");
    if (at < 1) continue;
    var key = parts[i].slice(0, at);
    if (key in values) continue;
    try { values[key] = decodeURIComponent(parts[i].slice(at + 1)); } catch (e) { /* rozbita hodnota */ }
  }
  return values;
}

// Nazev na jeden radek, bez ridicich znaku (i tech, co obraci smer textu) a nejvys 60 znaku.
function cleanName(text) {
  var one = String(text || "").replace(/\s+/g, " ").replace(/[\u0000-\u001F\u007F-\u009F‪-‮⁦-⁩]/g, "").trim();
  return Array.from(one).slice(0, NAME_LIMIT).join("");
}

function readPlace(text) {
  var match = /^(-?[0-9]{1,3}(?:\.[0-9]{1,10})?),(-?[0-9]{1,3}(?:\.[0-9]{1,10})?)(?!\.?[0-9])/.exec(text || "");
  if (!match) return null;
  var lat = Number(match[1]);
  var lng = Number(match[2]);
  if (Math.abs(lat) > 90 || Math.abs(lng) > 180 || (lat === 0 && lng === 0)) return null;
  return lat.toFixed(6) + "," + lng.toFixed(6);
}

// Overeny spot z odkazu, nebo null. Id, ktere neni cele, znamena rozbity odkaz (ne soukromy spot).
function readSpot() {
  var code = readCode();
  if (code !== null) return code ? { code: code, id: null, name: "", type: null, place: null } : null;
  var values = readValues();
  var spot = { code: null, id: null, name: cleanName(values.n), type: null, place: readPlace(values.ll) };
  if ("id" in values) {
    if (!/^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$/.test(values.id)) return null;
    spot.id = values.id;
  }
  if (Object.prototype.hasOwnProperty.call(TYPES, values.t)) spot.type = values.t;
  return spot.id || spot.place ? spot : null;
}

// Udaje odkazu slozene znovu jen z overenych hodnot.
function spotData(spot) {
  if (spot.code) return spot.code;
  var parts = [];
  if (spot.id) parts.push("id=" + spot.id);
  if (spot.name) parts.push("n=" + encode(spot.name));
  if (spot.type) parts.push("t=" + spot.type);
  if (spot.place) parts.push("ll=" + spot.place);
  return parts.join("&");
}

function encode(text) {
  return encodeURIComponent(text).replace(/[!'()*]/g, function (c) {
    return "%" + c.charCodeAt(0).toString(16).toUpperCase();
  });
}

// --- Co dal, kdyz se Spotr neotevre (stejne jako na strance pozvanky) ---

function isIOS() {
  var ua = navigator.userAgent;
  // iPad se hlasi jako Mac, pozna se podle dotyku.
  return /iPhone|iPad|iPod/.test(ua) || (/Macintosh/.test(ua) && navigator.maxTouchPoints > 1);
}

// Prohlizec uvnitr jine appky: zname appky podle jmena, na iPhonu i kazdy, kdo se nehlasi jako Safari.
function isInApp() {
  var ua = navigator.userAgent;
  if (/Instagram|FBAN|FBAV|FB_IAB|FBIOS|Messenger|Barcelona|Twitter|musical_ly|BytedanceWebview|TikTok|Snapchat|Pinterest|LinkedInApp|WhatsApp|\bLine\//i.test(ua)) return true;
  return /iPhone|iPad|iPod/.test(ua) && !/Safari\//.test(ua);
}

// failed = po tuknuti na Otevrit ve Spotru stranka zustala videt.
function showHelp(failed) {
  var ios = isIOS();
  var inApp = ios && isInApp();
  show("help", failed || inApp);
  show("help-failed", failed);
  show("help-inapp", inApp);
  show("help-inapp-title", !failed);
  show("help-iphone", ios && !inApp);
  show("help-other", !ios);
  show("copy", !ios || inApp);
  // V Safari je App Store primo v napovede, dole by byl podruhe.
  show("get", !(failed && ios && !inApp));
  byId("help").classList.toggle("failed", failed);
  if (failed) reveal(byId("help"));
}

function reveal(node) {
  if (node.scrollIntoView) node.scrollIntoView({ behavior: "smooth", block: "nearest" });
}

// Zavola `stuck`, kdyz je stranka po chvili porad videt. Kdyz se otevre appka, stranka se schova a nic se nedeje.
function watch(stuck) {
  waiting = stuck;
  asked = false;
  startTimer();
}

function startTimer() {
  clearTimeout(timer);
  timer = setTimeout(function () {
    // Safari se ptalo, jestli appku otevrit: pockej, az otazka zmizi (questionGone).
    if (!waiting || asked) return;
    var stuck = waiting;
    waiting = null;
    if (document.visibilityState === "visible") stuck();
  }, WAIT_MS);
}

function questionShown() {
  if (waiting) asked = true;
}

function questionGone() {
  if (!waiting || !asked) return;
  asked = false;
  startTimer();
}

// Otevrela se jina appka: neni co radit, po navratu je stranka zase jako na zacatku.
function leftPage() {
  if (document.visibilityState === "visible") return;
  clearTimeout(timer);
  waiting = null;
  if (readSpot()) showHelp(false);
}

function copyLink() {
  var field = byId("link");
  function done(ok) {
    if (ok) {
      byId("copy").textContent = TEXTS[lang].copied;
      clearTimeout(copyTimer);
      copyTimer = setTimeout(function () {
        byId("copy").textContent = TEXTS[lang].copy;
      }, 2500);
    } else {
      // Kopirovani nejde: ukaz odkaz oznaceny, at ho jde zkopirovat rukou.
      selectLink(field);
    }
  }
  function oldWay() {
    selectLink(field);
    var ok = false;
    try { ok = document.execCommand("copy"); } catch (e) { ok = false; }
    if (ok) { field.blur(); field.hidden = true; }
    done(ok);
  }
  if (navigator.clipboard && navigator.clipboard.writeText) {
    navigator.clipboard.writeText(field.value).then(function () { done(true); }, oldWay);
  } else {
    oldWay();
  }
}

function selectLink(field) {
  field.hidden = false;
  field.focus();
  field.setSelectionRange(0, field.value.length);
}

// --- Stranka ---

function setup() {
  var spot = readSpot();
  var texts = TEXTS[lang];
  show("spot", !!spot);
  show("broken", !spot);
  show("get", true);
  show("maps", !!(spot && spot.place));
  document.title = spot && spot.name ? spot.name + " · Spotr" : texts.title;
  if (!spot) return;
  var data = spotData(spot);
  // Cisty odkaz bez toho, co za adresu prilepi socialni site. Pred # jde jen kratky kod, udaje zustavaji za #.
  var link = location.origin + location.pathname + (spot.code ? "?" : "#") + data;
  byId("name").textContent = spot.name || texts.title;
  show("type", !!spot.type);
  if (spot.type) byId("type").textContent = TYPES[spot.type][lang === "cs" ? 0 : 1];
  byId("open").href = "spotr://spot?" + data;
  byId("safari").href = "x-safari-" + link; // x-safari-https://..., otevre Safari (iOS 17+)
  byId("link").value = link;
  show("help-maps", !!spot.place);
  if (spot.place) {
    byId("apple").href = "https://maps.apple.com/?ll=" + spot.place + "&q=" + encode(spot.name || "Spot");
    byId("google").href = "https://www.google.com/maps/search/?api=1&query=" + encodeURIComponent(spot.place);
  }
  showHelp(false);
}

document.addEventListener("DOMContentLoaded", function () {
  lang = pickLanguage();
  translate();
  setup();
  byId("open").addEventListener("click", function () {
    watch(function () { showHelp(true); });
  });
  byId("safari").addEventListener("click", function () {
    watch(function () {
      byId("manual").classList.add("strong");
      reveal(byId("manual"));
    });
  });
  byId("copy").addEventListener("click", copyLink);
});
document.addEventListener("visibilitychange", leftPage);
window.addEventListener("blur", questionShown);
window.addEventListener("focus", questionGone);
document.addEventListener("pointerdown", questionGone);
window.addEventListener("hashchange", setup);
