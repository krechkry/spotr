// Pozvanka do crew ve Spotru (od 2026-12-06).
// Odkaz: https://krechkry.github.io/spotr/crew#<kod>. Kod je kus iCloud odkazu za /share/.
// Je za #, takze ho prohlizec na server neposila. Tlacitko otevre appku: spotr://crew?share=<kod>.
"use strict";

// Odkaz na stazeni appky (TestFlight public link nebo App Store). Prazdne = jen text "Spotr je zatim v betě".
var DOWNLOAD_URL = "";

var TEXTS = {
  en: {
    title: "Crew invite on Spotr",
    lead: "Someone invited you to their crew. You'll see its lists and spots on your map and can add your own.",
    open: "Open in Spotr",
    stuck: "Nothing happened? Tap ⋯ at the top, choose Open in browser, then Open in Spotr again.",
    broken: "This invite link is incomplete. Ask for a new one.",
    noapp: "No Spotr yet?",
    beta: "Spotr is in beta for now.",
    download: "Get Spotr",
    icloud: "Open via iCloud",
    footer: "Spotr, a community map of street spots. No ads, free."
  }
};

function pickLanguage() {
  var langs = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language || "cs"];
  for (var i = 0; i < langs.length; i++) {
    var l = String(langs[i]).toLowerCase();
    if (l.indexOf("cs") === 0 || l.indexOf("sk") === 0) return "cs";
    if (l.indexOf("en") === 0) return "en";
  }
  return "en";
}

function translate(lang) {
  var texts = TEXTS[lang];
  if (!texts) return; // cestina je primo v HTML
  document.documentElement.lang = lang;
  document.title = texts.title;
  var nodes = document.querySelectorAll("[data-t]");
  for (var i = 0; i < nodes.length; i++) {
    var key = nodes[i].getAttribute("data-t");
    if (texts[key]) nodes[i].textContent = texts[key];
  }
}

function inviteCode() {
  var raw = location.hash.replace(/^#/, "");
  try { raw = decodeURIComponent(raw); } catch (e) { return null; }
  raw = raw.trim();
  return /^[A-Za-z0-9_-]{6,200}$/.test(raw) ? raw : null;
}

function show(id, visible) {
  document.getElementById(id).hidden = !visible;
}

function setup() {
  translate(pickLanguage());
  var code = inviteCode();
  show("invite", !!code);
  show("broken", !code);
  show("icloud", !!code);
  if (code) {
    document.getElementById("open").href = "spotr://crew?share=" + encodeURIComponent(code);
    document.getElementById("icloud").href = "https://www.icloud.com/share/" + encodeURIComponent(code);
  }
  if (DOWNLOAD_URL) {
    var download = document.getElementById("download");
    download.href = DOWNLOAD_URL;
    download.hidden = false;
  }
}

document.addEventListener("DOMContentLoaded", setup);
window.addEventListener("hashchange", setup);
