// Pozvanka do crew ve Spotru (od 2026-12-06).
// Odkaz: https://krechkry.github.io/spotr/crew#<kod>. Kod je kus iCloud odkazu za /share/.
// Je za #, takze ho prohlizec na server neposila. Tlacitko otevre appku: spotr://crew?share=<kod>.
// Prohlizece uvnitr appek (Instagram, Messenger) odkaz spotr:// casto zahodi a nic nereknou.
// Proto: kdyz stranka po tuknuti zustane videt, ukaze se, co dal (Safari, zkopirovat odkaz, App Store).
"use strict";

// Jak dlouho po tuknuti cekat, nez se ukaze, co dal.
var WAIT_MS = 1500;

var TEXTS = {
  cs: { // zbytek cestiny je v HTML, tady jen to, co se na tlacitku meni
    copy: "Zkopírovat odkaz",
    copied: "Odkaz zkopírovaný"
  },
  en: {
    title: "Crew invite on Spotr",
    lead: "Someone invited you to their crew. You'll see its lists and spots on your map and can add your own.",
    open: "Open in Spotr",
    failed: "Spotr didn't open?",
    inappTitle: "Button does nothing?",
    inapp: "Browsers inside Instagram, Messenger and other apps often can't open Spotr. Open the invite in Safari and tap Open in Spotr there.",
    safari: "Open in Safari",
    manual: "Still stuck? Tap ⋯ or the share icon and choose Open in browser. Or copy the link and paste it into Safari.",
    iphone: "No Spotr yet? Get it on the App Store, then come back here and tap Open in Spotr again.",
    other: "Spotr is an iPhone app. Copy the link and open it on an iPhone.",
    copy: "Copy link",
    copied: "Link copied",
    brokenTitle: "The invite code is missing from this link",
    broken: "Tap the link itself in the message, not the preview below it. If that doesn't help, hold the link in the message, copy it and paste it into Safari, or ask for a new one.",
    noapp: "No Spotr yet? It's free for iPhone.",
    download: "Get it on the App Store",
    icloud: "Open via iCloud",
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
  document.title = texts.title;
  byId("link").setAttribute("aria-label", "Invite link");
  var nodes = document.querySelectorAll("[data-t]");
  for (var i = 0; i < nodes.length; i++) {
    var key = nodes[i].getAttribute("data-t");
    if (texts[key]) nodes[i].textContent = texts[key];
  }
}

// Kod z casti za #. Co za nej prilepila jina appka (treba "?utm=..." nebo zavorka), se zahodi.
function inviteCode() {
  var raw = location.hash.replace(/^#/, "");
  try { raw = decodeURIComponent(raw); } catch (e) { /* zustane, jak prislo */ }
  var match = /^([A-Za-z0-9_-]{6,200})(?![A-Za-z0-9_-])/.exec(raw.trim());
  return match ? match[1] : null;
}

// Cisty odkaz na pozvanku: bez toho, co za adresu prilepi socialni site, kod zustava za #.
function inviteLink(code) {
  return location.origin + location.pathname + "#" + code;
}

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
  if (inviteCode()) showHelp(false);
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

function setup() {
  var code = inviteCode();
  show("invite", !!code);
  show("broken", !code);
  show("icloud", !!code);
  show("get", true);
  if (!code) return;
  var link = inviteLink(code);
  byId("open").href = "spotr://crew?share=" + encodeURIComponent(code);
  byId("icloud").href = "https://www.icloud.com/share/" + encodeURIComponent(code);
  byId("safari").href = "x-safari-" + link; // x-safari-https://..., otevre Safari (iOS 17+)
  byId("link").value = link;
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
