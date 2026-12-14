// Mapa spotu Spotru v prohlizeci (map.html): jen prohlizeni, pridavat jde v appce.
// Shluky z dalky (kolecko s kolacem barev jako v appce), bliz tecky a ikonky typu, kdyz se nepřekryvaji.
// Data a pravidla jsou v map-data.js. Text z databaze jde na stranku jen pres textContent.
"use strict";

(function () {
  var config = window.SPOTR_CONFIG || {};
  var D = window.SpotrData;

  // --- Texty ---

  var TYPE_NAMES = {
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
    "pumptrack-dirt": ["Hliněný pumptrack", "Dirt pumptrack"]
  };

  var TEXTS = {
    cs: {
      title: "Mapa spotů · Spotr",
      mapLabel: "Mapa spotů",
      filter: "Filtr",
      filterTitle: "Co ukázat",
      allTypes: "Všechny spoty",
      reset: "Zrušit filtr",
      done: "Hotovo",
      groups: { skatepark: "Skate/bikeparky", pumptrack: "Pumptracky", street: "Street spoty" },
      groupOne: { skatepark: "Skate/bikepark", pumptrack: "Pumptrack", street: "Street spot" },
      getApp: "Přidávej spoty v appce Spotr",
      getAppSub: "Zdarma pro iPhone, bez reklam",
      getAppPlay: "Spotr v Google Play",
      zoomIn: "Přibliž mapu, ať se načtou spoty",
      loading: "Načítají se spoty…",
      failed: "Spoty se nepodařilo načíst. Zkusím to znovu.",
      noToken: "Mapa spotů se právě připravuje. Zatím je najdeš v appce Spotr.",
      demo: "Ukázková data, ne skutečné spoty",
      empty: "Tady zatím nic není. Přidej první spot v appce Spotr.",
      close: "Zavřít",
      searchPlaceholder: "Hledat místo nebo spot",
      searchClear: "Smazat hledání",
      searchSpots: "Spoty",
      searchPlaces: "Místa",
      searchNone: "Nic jsem nenašel",
      searchFailed: "Hledání teď nefunguje, zkus to za chvíli",
      newBadge: "Nové",
      topBadge: "Top",
      verified: "Ověřeno na místě",
      status: { standing: "Stojí", skatestopped: "Zmetalovaný", demolished: "Zbouraný" },
      statusTitle: "Stav",
      description: "Popis",
      bestTime: "Nejlepší doba",
      bestTimeTags: { morning: "Ráno", daytime: "Přes den", evening: "Večer", night: "V noci", weekend: "Víkend",
        weekdays: "Pracovní dny", afterHours: "Po zavíračce", dry: "Za sucha" },
      bust: "Vyhazování",
      bustLevels: { chill: "V pohodě, nevyhazují", sometimes: "Občas vyhazují", instant: "Vyhazují hned" },
      cover: { indoor: "Krytý", outdoor: "Venku" },
      fee: { free: "Zdarma", paid: "Placený" },
      hours: "Otevírací doba",
      website: "Web",
      address: "Adresa",
      osm: "Údaje o parku: © přispěvatelé OpenStreetMap",
      sharedBy: "Zveřejnil(a) ",
      anonymous: "Zveřejněno anonymně",
      ratings: function (n) { return n === 1 ? "1 hodnocení" : n + " hodnocení"; },
      appleMaps: "Apple Mapy",
      googleMaps: "Google Mapy",
      navigate: "Navigovat",
      share: "Sdílet",
      copied: "Odkaz zkopírovaný",
      openInApp: "Otevřít ve Spotru",
      contribute: "Fotky, hodnocení a stav spotu přidáš v appce Spotr.",
      several: function (n) { return n + " spotů na jednom místě"; },
      photo: "Fotka spotu",
      prevPhoto: "Předchozí fotka",
      nextPhoto: "Další fotka",
      untitled: "Spot bez názvu",
      baseButton: "Podklad mapy",
      base_standard: "Mapa",
      base_satellite: "Satelit",
      base_elevation: "Výšky",
      hint3dMouse: "3D: drž kolečko myši (nebo pravé tlačítko) a táhni. Kompas vrátí mapu naplocho.",
      hint3dTouch: "3D: táhni dvěma prsty nahoru, otáčej dvěma prsty. Kompas vrátí mapu naplocho.",
      elevationFlat: "Výšky jsou jen na ploché mapě, 3D jde u Mapy a Satelitu.",
      elevationFailed: "Výšky se nepodařilo načíst"
    },
    en: {
      title: "Spot map · Spotr",
      mapLabel: "Spot map",
      filter: "Filter",
      filterTitle: "What to show",
      allTypes: "All spots",
      reset: "Clear filter",
      done: "Done",
      groups: { skatepark: "Skate/bikeparks", pumptrack: "Pumptracks", street: "Street spots" },
      groupOne: { skatepark: "Skate/bikepark", pumptrack: "Pumptrack", street: "Street spot" },
      getApp: "Add spots in the Spotr app",
      getAppSub: "Free for iPhone, no ads",
      getAppPlay: "Spotr on Google Play",
      zoomIn: "Zoom in to load spots",
      loading: "Loading spots…",
      failed: "Couldn't load spots. Trying again.",
      noToken: "The spot map is almost ready. Until then, find spots in the Spotr app.",
      demo: "Demo data, not real spots",
      empty: "Nothing here yet. Add the first spot in the Spotr app.",
      close: "Close",
      searchPlaceholder: "Search a place or spot",
      searchClear: "Clear search",
      searchSpots: "Spots",
      searchPlaces: "Places",
      searchNone: "Nothing found",
      searchFailed: "Search is not working right now, try again later",
      newBadge: "New",
      topBadge: "Top",
      verified: "Verified on site",
      status: { standing: "Still there", skatestopped: "Skatestopped", demolished: "Demolished" },
      statusTitle: "Status",
      description: "Description",
      bestTime: "Best time",
      bestTimeTags: { morning: "Morning", daytime: "Daytime", evening: "Evening", night: "Night", weekend: "Weekend",
        weekdays: "Weekdays", afterHours: "After closing", dry: "When dry" },
      bust: "Bust",
      bustLevels: { chill: "Chill, no bust", sometimes: "Sometimes get kicked out", instant: "Instant bust" },
      cover: { indoor: "Indoor", outdoor: "Outdoor" },
      fee: { free: "Free", paid: "Paid" },
      hours: "Opening hours",
      website: "Website",
      address: "Address",
      osm: "Park details: © OpenStreetMap contributors",
      sharedBy: "Shared by ",
      anonymous: "Shared anonymously",
      ratings: function (n) { return n === 1 ? "1 rating" : n + " ratings"; },
      appleMaps: "Apple Maps",
      googleMaps: "Google Maps",
      navigate: "Directions",
      share: "Share",
      copied: "Link copied",
      openInApp: "Open in Spotr",
      contribute: "Add photos, ratings and spot status in the Spotr app.",
      several: function (n) { return n + " spots in one place"; },
      photo: "Spot photo",
      prevPhoto: "Previous photo",
      nextPhoto: "Next photo",
      untitled: "Untitled spot",
      baseButton: "Map type",
      base_standard: "Map",
      base_satellite: "Satellite",
      base_elevation: "Elevation",
      hint3dMouse: "3D: hold the mouse wheel (or right button) and drag. The compass makes the map flat again.",
      hint3dTouch: "3D: drag up with two fingers, twist with two fingers to rotate. The compass makes the map flat again.",
      elevationFlat: "Elevation works on the flat map only, 3D is for Map and Satellite.",
      elevationFailed: "Could not load elevation"
    }
  };

  var STATUS_COLORS = { standing: "#2EA44F", skatestopped: "#E08A00", demolished: "#E8413A" };
  var BEST_TIME_ORDER = ["morning", "daytime", "evening", "night", "weekend", "weekdays", "afterHours", "dry"];

  function pickLanguage() {
    var langs = navigator.languages && navigator.languages.length ? navigator.languages : [navigator.language || "cs"];
    for (var i = 0; i < langs.length; i++) {
      var l = String(langs[i]).toLowerCase();
      if (l.indexOf("cs") === 0 || l.indexOf("sk") === 0) return "cs";
      if (l.indexOf("en") === 0) return "en";
    }
    return "en";
  }

  var lang = /(^|[?&])lang=en(&|$)/.test(location.search) ? "en" : /(^|[?&])lang=cs(&|$)/.test(location.search) ? "cs" : pickLanguage();
  var T = TEXTS[lang];
  function typeName(t) { return (TYPE_NAMES[t] || TYPE_NAMES.other)[lang === "cs" ? 0 : 1]; }

  function byId(id) { return document.getElementById(id); }

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (text !== undefined && text !== null) node.textContent = text;
    return node;
  }

  function translatePage() {
    document.documentElement.lang = lang;
    document.title = T.title;
    byId("map").setAttribute("aria-label", T.mapLabel);
    byId("panel-close").setAttribute("aria-label", T.close);
    byId("search-clear").setAttribute("aria-label", T.searchClear);
    var holders = document.querySelectorAll("[data-tp]");
    for (var j = 0; j < holders.length; j++) {
      var text = T[holders[j].getAttribute("data-tp")];
      holders[j].placeholder = text;
      holders[j].setAttribute("aria-label", text);
    }
    var nodes = document.querySelectorAll("[data-t]");
    for (var i = 0; i < nodes.length; i++) {
      var value = T[nodes[i].getAttribute("data-t")];
      if (typeof value === "string") nodes[i].textContent = value;
    }
    if (config.appStoreURL) byId("get-app").href = config.appStoreURL;
  }

  // --- Hlaska nahore ---

  var statusTimer = null;
  function setStatus(text, sticky) {
    var box = byId("status");
    clearTimeout(statusTimer);
    if (!text) { box.hidden = true; return; }
    box.textContent = text;
    box.hidden = false;
    if (!sticky) statusTimer = setTimeout(function () { box.hidden = true; }, 3500);
  }

  // --- Filtr (jako SpotFilter v appce: nic vybraneho = vsechno) ---

  var FILTER_KEY = "spotr.map.types";
  var picked = loadFilter();

  function loadFilter() {
    try {
      var saved = JSON.parse(localStorage.getItem(FILTER_KEY) || "[]");
      if (Array.isArray(saved)) return saved.filter(function (t) { return D.TYPES.indexOf(t) >= 0; });
    } catch (e) { /* zadny nebo rozbity */ }
    return [];
  }

  function saveFilter() {
    try { localStorage.setItem(FILTER_KEY, JSON.stringify(picked)); } catch (e) { /* soukromy rezim */ }
  }

  function matches(spot) {
    if (!picked.length) return true;
    if (picked.indexOf(spot.type) >= 0) return true;
    for (var i = 0; i < spot.extraTypes.length; i++) if (picked.indexOf(spot.extraTypes[i]) >= 0) return true;
    return false;
  }

  function groupState(group) {
    var types = D.GROUPS[group];
    var n = types.filter(function (t) { return picked.indexOf(t) >= 0; }).length;
    if (n === types.length) return "on";
    if (n > 0) return "partial";
    return picked.length ? "off" : "all";
  }

  function toggleGroup(group) {
    var types = D.GROUPS[group];
    if (groupState(group) === "on") picked = picked.filter(function (t) { return types.indexOf(t) < 0; });
    else types.forEach(function (t) { if (picked.indexOf(t) < 0) picked.push(t); });
  }

  function toggleType(type) {
    var at = picked.indexOf(type);
    if (at >= 0) picked.splice(at, 1); else picked.push(type);
  }

  // Cislo na tlacitku: cela vybrana hlavni kategorie je jedna volba.
  function filterCount() {
    var count = 0;
    Object.keys(D.GROUPS).forEach(function (g) {
      var types = D.GROUPS[g];
      var n = types.filter(function (t) { return picked.indexOf(t) >= 0; }).length;
      count += n === types.length && types.length > 1 ? 1 : n;
    });
    return count;
  }

  function updateFilterButton() {
    var count = filterCount();
    var badge = byId("filter-count");
    badge.hidden = count === 0;
    badge.textContent = String(count);
    byId("filter-button").classList.toggle("active", count > 0);
  }

  function check(state) {
    var box = el("span", "check " + state);
    box.setAttribute("aria-hidden", "true");
    return box;
  }

  function renderFilter() {
    var body = byId("panel-body");
    body.textContent = "";
    body.appendChild(el("h2", "panel-title", T.filterTitle));
    ["skatepark", "pumptrack", "street"].forEach(function (group) {
      var section = el("section", "filter-group");
      var head = el("button", "filter-row group-row");
      head.type = "button";
      var state = groupState(group);
      head.setAttribute("aria-pressed", state === "on" ? "true" : state === "partial" ? "mixed" : "false");
      head.appendChild(check(state));
      head.appendChild(el("span", "filter-name", T.groups[group]));
      head.addEventListener("click", function () { toggleGroup(group); filterChanged(); });
      section.appendChild(head);
      if (D.GROUPS[group].length > 1) {
        var grid = el("div", "type-grid");
        D.GROUPS[group].forEach(function (type) {
          var on = picked.indexOf(type) >= 0;
          var row = el("button", "filter-row type-row");
          row.type = "button";
          row.setAttribute("aria-pressed", on ? "true" : "false");
          row.appendChild(check(on ? "on" : picked.length ? "off" : "all"));
          var icon = el("img", "type-icon");
          icon.src = "pins/" + type + ".svg";
          icon.alt = "";
          row.appendChild(icon);
          row.appendChild(el("span", "filter-name", typeName(type)));
          row.addEventListener("click", function () { toggleType(type); filterChanged(); });
          grid.appendChild(row);
        });
        section.appendChild(grid);
      }
      body.appendChild(section);
    });
    var actions = el("div", "panel-actions");
    var reset = el("button", "secondary-button", T.reset);
    reset.type = "button";
    reset.disabled = !picked.length;
    reset.addEventListener("click", function () { picked = []; filterChanged(); });
    var done = el("button", "primary-button", T.done);
    done.type = "button";
    done.addEventListener("click", closePanel);
    actions.appendChild(reset);
    actions.appendChild(done);
    setFoot(actions);
  }

  // Tlacitka prilepena ke spodni hrane panelu (jen filtr), obsah nad nimi se scrolluje.
  function setFoot(node) {
    var foot = byId("panel-foot");
    foot.textContent = "";
    if (node) foot.appendChild(node);
    foot.hidden = !node;
  }

  function filterChanged() {
    saveFilter();
    updateFilterButton();
    renderFilter();
    refreshSource();
  }

  // --- Panel (filtr nebo karta spotu) ---

  var panelMode = null;

  function openPanel(mode) {
    panelMode = mode;
    var panel = byId("panel");
    panel.hidden = false;
    panel.className = "panel " + mode;
    byId("panel-body").scrollTop = 0;
    document.body.classList.add("panel-open");
  }

  function closePanel() {
    panelMode = null;
    byId("panel").hidden = true;
    document.body.classList.remove("panel-open");
    selectSpot(null);
  }

  // --- Karta spotu ---

  var spotsByID = {};

  function isNew(spot) {
    return spot.publishedAt && Date.now() - spot.publishedAt < D.NEW_DAYS * 86400000;
  }

  function isTop(spot) {
    return spot.rating && spot.rating.count >= 3 && spot.rating.average >= 4.5;
  }

  function spotURL(spot) {
    return "https://krechkry.github.io/spotr/spot?" + D.shortCode(spot.id);
  }

  function websiteURL(text) {
    var t = (text || "").trim();
    if (!t || /\s/.test(t)) return null;
    if (!/^https?:\/\//i.test(t)) t = "https://" + t;
    try {
      var url = new URL(t);
      if (url.protocol !== "https:" && url.protocol !== "http:") return null;
      if (url.hostname.indexOf(".") < 0) return null;
      return url.href;
    } catch (e) { return null; }
  }

  function infoRow(title, value) {
    var row = el("div", "info-row");
    row.appendChild(el("div", "info-title", title));
    if (typeof value === "string") row.appendChild(el("div", "info-value", value));
    else row.appendChild(value);
    return row;
  }

  function linkButton(text, href, className) {
    var a = el("a", className || "secondary-button", text);
    a.href = href;
    a.target = "_blank";
    a.rel = "noopener noreferrer";
    return a;
  }

  function renderPhotos(spot, body) {
    var photos = D.visiblePhotos(spot);
    if (!photos.length) return;
    var strip = el("div", "photos");
    strip.setAttribute("aria-label", T.photo);
    var shown = photos.slice(0, 12);
    shown.forEach(function (id, index) {
      var button = el("button", "photo loading");
      button.type = "button";
      button.setAttribute("aria-label", T.photo);
      strip.appendChild(button);
      D.photoURL(id, "thumb").then(function (url) {
        if (!url) { button.remove(); return; }
        var img = el("img");
        img.alt = "";
        img.decoding = "async";
        img.referrerPolicy = "no-referrer";
        img.onload = function () { button.classList.remove("loading"); };
        img.onerror = function () { button.remove(); };
        img.src = url;
        button.appendChild(img);
      });
      button.addEventListener("click", function () { openLightbox(shown, index); });
    });
    body.appendChild(strip);
  }

  // Fotka pres celou obrazovku: cela (bez orezu), sipky a klavesy vlevo / vpravo, na mobilu prejeti prstem.
  function openLightbox(ids, start) {
    var list = ids.slice();
    var index = start || 0;
    var box = el("div", "lightbox");
    box.setAttribute("role", "dialog");
    box.setAttribute("aria-label", T.photo);
    var close = byId("panel-close").cloneNode(true);
    close.removeAttribute("id");
    var img = el("img");
    img.alt = T.photo;
    img.referrerPolicy = "no-referrer";
    var prev = arrowButton("prev", T.prevPhoto, "M15 5l-7 7 7 7");
    var next = arrowButton("next", T.nextPhoto, "M9 5l7 7-7 7");
    var counter = el("div", "lightbox-count");
    box.appendChild(img);
    box.appendChild(prev);
    box.appendChild(next);
    box.appendChild(counter);
    box.appendChild(close);

    function arrowButton(kind, label, path) {
      var b = el("button", "lightbox-arrow " + kind);
      b.type = "button";
      b.setAttribute("aria-label", label);
      b.innerHTML = '<svg viewBox="0 0 24 24" width="26" height="26" aria-hidden="true"><path d="' + path + '" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>';
      b.addEventListener("click", function (e) { e.stopPropagation(); go(kind === "next" ? 1 : -1); });
      return b;
    }

    var shownID = null;
    function show() {
      var id = list[index];
      shownID = id;
      var many = list.length > 1;
      prev.hidden = next.hidden = counter.hidden = !many;
      counter.textContent = (index + 1) + " / " + list.length;
      img.removeAttribute("src");
      box.classList.add("loading");
      D.photoURL(id, "full").then(function (url) {
        if (shownID !== id) return;
        if (url) img.src = url; else drop(id);
      });
    }
    function drop(id) {
      var at = list.indexOf(id);
      if (at < 0) return;
      list.splice(at, 1);
      if (!list.length) { remove(); return; }
      if (index >= list.length) index = 0;
      show();
    }
    img.onload = function () { box.classList.remove("loading"); };
    img.onerror = function () { if (img.getAttribute("src")) drop(shownID); };
    function go(step) {
      if (list.length < 2) return;
      index = (index + step + list.length) % list.length;
      show();
    }
    function remove() { box.remove(); document.removeEventListener("keydown", onKey, true); }
    function onKey(e) {
      if (e.key === "Escape") { e.stopPropagation(); e.preventDefault(); remove(); }
      else if (e.key === "ArrowRight") { e.stopPropagation(); e.preventDefault(); go(1); }
      else if (e.key === "ArrowLeft") { e.stopPropagation(); e.preventDefault(); go(-1); }
    }
    var touchX = null;
    box.addEventListener("touchstart", function (e) { touchX = e.touches.length === 1 ? e.touches[0].clientX : null; }, { passive: true });
    box.addEventListener("touchend", function (e) {
      if (touchX === null || !e.changedTouches.length) return;
      var dx = e.changedTouches[0].clientX - touchX;
      touchX = null;
      if (Math.abs(dx) > 50) { swiped = true; go(dx < 0 ? 1 : -1); }
    });
    var swiped = false;
    box.addEventListener("click", function () {
      if (swiped) { swiped = false; return; } // prejeti prstem neni zavreni
      remove();
    });
    document.addEventListener("keydown", onKey, true);
    document.body.appendChild(box);
    show();
  }


  function renderSpot(spot) {
    var body = byId("panel-body");
    body.textContent = "";
    setFoot(null);
    renderPhotos(spot, body);

    var badges = el("div", "badges");
    if (isNew(spot)) badges.appendChild(el("span", "badge new", T.newBadge));
    if (isTop(spot)) badges.appendChild(el("span", "badge top", T.topBadge));
    if (spot.verified) badges.appendChild(el("span", "badge verified", "✓ " + T.verified));
    if (badges.childNodes.length) body.appendChild(badges);

    body.appendChild(el("h2", "spot-name", spot.name || T.untitled));

    var types = el("div", "types");
    types.appendChild(el("span", "group-name", T.groupOne[D.groupOf(spot.type)]));
    [spot.type].concat(spot.extraTypes).forEach(function (t) {
      var chip = el("span", "type-chip");
      var icon = el("img");
      icon.src = "pins/" + t + ".svg";
      icon.alt = "";
      chip.appendChild(icon);
      chip.appendChild(document.createTextNode(typeName(t)));
      types.appendChild(chip);
    });
    body.appendChild(types);

    if (spot.status || spot.rating) {
      var line = el("div", "status-line");
      if (spot.status) {
        var s = el("span", "spot-status", T.status[spot.status]);
        s.style.color = STATUS_COLORS[spot.status];
        line.appendChild(s);
      }
      if (spot.rating) {
        line.appendChild(el("span", "rating", "★ " + spot.rating.average.toFixed(1).replace(".", lang === "cs" ? "," : ".") + " · " + T.ratings(spot.rating.count)));
      }
      body.appendChild(line);
    }

    if (spot.note) body.appendChild(infoRow(T.description, spot.note));

    var tags = BEST_TIME_ORDER.filter(function (t) { return spot.bestTimeTags.indexOf(t) >= 0; });
    if (tags.length || spot.bestTime) {
      var time = el("div", "bubbles");
      tags.forEach(function (t) { time.appendChild(el("span", "bubble", T.bestTimeTags[t])); });
      if (spot.bestTime) time.appendChild(el("span", "bubble-text", spot.bestTime));
      body.appendChild(infoRow(T.bestTime, time));
    }

    if (D.groupOf(spot.type) === "street" && spot.bust) body.appendChild(infoRow(T.bust, T.bustLevels[spot.bust]));

    if (spot.park) {
      var p = spot.park;
      var facts = [];
      if (p.cover) facts.push(T.cover[p.cover]);
      if (p.fee) facts.push(T.fee[p.fee]);
      if (facts.length) {
        var factRow = el("div", "bubbles");
        facts.forEach(function (f) { factRow.appendChild(el("span", "bubble", f)); });
        body.appendChild(factRow);
      }
      if (p.hours) body.appendChild(infoRow(T.hours, p.hours));
      var web = websiteURL(p.website);
      if (web) {
        var a = el("a", "plain-link", p.website);
        a.href = web;
        a.target = "_blank";
        a.rel = "noopener noreferrer nofollow";
        body.appendChild(infoRow(T.website, a));
      }
      if (p.address) body.appendChild(infoRow(T.address, p.address));
      if (p.osm) body.appendChild(el("p", "fine", T.osm));
    }

    body.appendChild(el("p", "author", spot.authorName ? T.sharedBy + spot.authorName : T.anonymous));

    var ll = spot.lat.toFixed(6) + "," + spot.lon.toFixed(6);
    var nav = el("div", "button-row");
    nav.appendChild(linkButton(T.appleMaps, "https://maps.apple.com/?daddr=" + ll));
    nav.appendChild(linkButton(T.googleMaps, "https://www.google.com/maps/dir/?api=1&destination=" + ll));
    body.appendChild(infoRow(T.navigate, nav));

    var actions = el("div", "button-row");
    var share = el("button", "secondary-button", T.share);
    share.type = "button";
    share.addEventListener("click", function () { shareSpot(spot); });
    actions.appendChild(share);
    var open = el("a", "secondary-button", T.openInApp);
    open.href = spotURL(spot);
    actions.appendChild(open);
    body.appendChild(actions);

    var cta = el("div", "card-cta");
    cta.appendChild(el("p", "fine", T.contribute));
    var get = el("a", "primary-button", T.getApp);
    get.href = config.appStoreURL;
    cta.appendChild(get);
    if (config.googlePlayURL) {
      var play = el("a", "secondary-button", T.getAppPlay);
      play.href = config.googlePlayURL;
      cta.appendChild(play);
    }
    body.appendChild(cta);
  }

  function shareSpot(spot) {
    var url = spotURL(spot);
    if (navigator.share) {
      navigator.share({ title: spot.name || "Spotr", url: url }).catch(function () { /* zavreno */ });
      return;
    }
    copy(url);
  }

  function copy(text) {
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(function () { setStatus(T.copied); }, function () { window.prompt("", text); });
    } else {
      window.prompt("", text);
    }
  }

  function renderChoice(ids) {
    var body = byId("panel-body");
    body.textContent = "";
    setFoot(null);
    body.appendChild(el("h2", "panel-title", T.several(ids.length)));
    ids.forEach(function (id) {
      var spot = spotsByID[id];
      if (!spot) return;
      var row = el("button", "choice-row");
      row.type = "button";
      var icon = el("img", "type-icon");
      icon.src = "pins/" + spot.type + ".svg";
      icon.alt = "";
      row.appendChild(icon);
      row.appendChild(el("span", "filter-name", spot.name || typeName(spot.type)));
      row.addEventListener("click", function () { showSpot(id, false); });
      body.appendChild(row);
    });
  }

  function showSpot(id, move) {
    var spot = spotsByID[id];
    if (!spot) return;
    selectSpot(id);
    renderSpot(spot);
    openPanel("card");
    keepVisible(spot, move);
  }

  // Spot pod kartou: mapa se posune, at je videt vedle karty (pocitac) nebo nad ni (mobil).
  function keepVisible(spot, always) {
    var rect = byId("panel").getBoundingClientRect();
    var p = map.project([spot.lon, spot.lat]);
    var wide = window.innerWidth >= 720;
    var hidden = wide ? p.x < rect.right + 30 : p.y > rect.top - 20 || p.y < 80;
    if (!hidden && !always) return;
    var offset = wide ? [(rect.right) / 2, 0] : [0, -(window.innerHeight - rect.top) / 2 + 20];
    map.easeTo({ center: [spot.lon, spot.lat], offset: offset, duration: 400 });
  }

  // --- Mapa ---

  var hasData = D.demo || D.hasToken();

  var map = new maplibregl.Map({
    container: "map",
    style: "https://tiles.openfreemap.org/styles/liberty",
    center: [14.4378, 50.0755],
    zoom: 12,
    minZoom: 2,
    maxZoom: 19,
    hash: true,
    attributionControl: false,
    maxPitch: 70,
    locale: lang === "cs" ? {
      "NavigationControl.ZoomIn": "Přiblížit",
      "NavigationControl.ZoomOut": "Oddálit",
      "NavigationControl.ResetBearing": "Na sever a naplocho",
      "GeolocateControl.FindMyLocation": "Moje poloha",
      "GeolocateControl.LocationNotAvailable": "Poloha není k dispozici",
      "AttributionControl.ToggleAttribution": "Zdroje mapy"
    } : {
      "NavigationControl.ResetBearing": "North up and flat"
    }
  });
  // Podklad mapy (Mapa, Satelit, Vysky) a 3D: map-base.js.
  var mapBase = window.SpotrBase ? window.SpotrBase.install(map, T) : null;
  window.spotrMap = map; // jen kvuli ladeni v konzoli
  // Spoty se zacnou stahovat hned, ne az po dokresleni podkladu (na pomalem telefonu to trva).
  if (hasData) {
    (function () {
      var b = map.getBounds();
      var first = D.tiles(b.getSouth(), b.getNorth(), b.getWest(), b.getEast());
      if (first) D.load(first).catch(function () { /* loadVisible to zkusi znovu */ });
    })();
  }
  // Atribuce OpenFreeMap, OpenMapTiles a OpenStreetMap prijde sama ze stylu mapy.
  map.addControl(new maplibregl.AttributionControl({ compact: true }), "bottom-left");
  map.addControl(new maplibregl.NavigationControl({ showCompass: true, visualizePitch: true }), "bottom-right");
  map.addControl(new maplibregl.GeolocateControl({
    positionOptions: { enableHighAccuracy: false },
    trackUserLocation: false,
    showAccuracyCircle: false
  }), "bottom-right");
  if (mapBase) map.addControl(mapBase.control, "bottom-right");

  function loadIcons() {
    return Promise.all(D.TYPES.map(function (type) {
      return new Promise(function (resolve) {
        var img = new Image(108, 126);
        img.onload = function () {
          if (!map.hasImage("pin-" + type)) map.addImage("pin-" + type, img, { pixelRatio: 3 });
          resolve();
        };
        img.onerror = function () { resolve(); };
        img.src = "pins/" + type + ".svg";
      });
    }));
  }

  var CLUSTER_MAX_ZOOM = 11;
  var categories = Object.keys(D.CATEGORY_COLORS);

  function features() {
    var all = D.visibleSpots();
    spotsByID = {};
    var list = [];
    for (var i = 0; i < all.length; i++) {
      var s = all[i];
      spotsByID[s.id] = s;
      if (!matches(s)) continue;
      // Nove a Top maji prednost, kdyz se ikonky prekryvaji.
      var priority = isNew(s) || isTop(s) ? 0 : D.groupOf(s.type) === "street" ? 2 : 1;
      list.push({
        type: "Feature",
        geometry: { type: "Point", coordinates: [s.lon, s.lat] },
        properties: { id: s.id, type: s.type, color: D.TYPE_COLORS[s.type], cat: D.CATEGORY[s.type], rank: priority }
      });
    }
    return { type: "FeatureCollection", features: list };
  }

  function refreshSource() {
    var source = map.getSource("spots");
    if (source) source.setData(features());
    if (selectedID && !spotsByID[selectedID] && panelMode === "card") closePanel();
  }

  var selectedID = null;
  function selectSpot(id) {
    selectedID = id;
    if (!map.getLayer("spot-pins")) return;
    map.setLayoutProperty("spot-pins", "icon-size", ["case", ["==", ["get", "id"], id || ""], 1.3, 1]);
    map.setLayoutProperty("spot-pins", "symbol-sort-key", ["case", ["==", ["get", "id"], id || ""], -1, ["get", "rank"]]);
  }

  function addLayers() {
    var props = {};
    categories.forEach(function (c) { props[c] = ["+", ["case", ["==", ["get", "cat"], c], 1, 0]]; });
    map.addSource("spots", {
      type: "geojson",
      data: features(),
      cluster: true,
      clusterMaxZoom: CLUSTER_MAX_ZOOM,
      clusterRadius: 48,
      clusterProperties: props
    });
    // Neviditelna vrstva shluku (kvuli kliknuti a hledani), vzhled shluku jsou HTML kolecka nize.
    map.addLayer({
      id: "spot-clusters",
      type: "circle",
      source: "spots",
      filter: ["has", "point_count"],
      paint: { "circle-radius": 22, "circle-opacity": 0 }
    });
    map.addLayer({
      id: "spot-dots",
      type: "circle",
      source: "spots",
      filter: ["!", ["has", "point_count"]],
      paint: {
        "circle-color": ["get", "color"],
        "circle-radius": ["interpolate", ["linear"], ["zoom"], 8, 4, 14, 6, 17, 4],
        "circle-stroke-color": "#ffffff",
        "circle-stroke-width": 1.5
      }
    });
    map.addLayer({
      id: "spot-pins",
      type: "symbol",
      source: "spots",
      minzoom: CLUSTER_MAX_ZOOM + 1,
      filter: ["!", ["has", "point_count"]],
      layout: {
        "icon-image": ["concat", "pin-", ["get", "type"]],
        "icon-anchor": "bottom",
        "icon-offset": [0, 4.5],
        "icon-size": 1,
        // Zblizka vsechny ikonky, jinak jen ty, co se neprekryvaji (ostatni zustanou teckou).
        "icon-allow-overlap": false,
        "icon-padding": 1,
        "symbol-sort-key": ["get", "rank"]
      }
    });
    map.on("zoomend", function () {
      map.setLayoutProperty("spot-pins", "icon-allow-overlap", map.getZoom() >= 17);
    });
    ["spot-pins", "spot-dots", "spot-clusters"].forEach(function (layer) {
      map.on("mouseenter", layer, function () { map.getCanvas().style.cursor = "pointer"; });
      map.on("mouseleave", layer, function () { map.getCanvas().style.cursor = ""; });
    });
    map.on("click", onMapClick);
    map.on("render", updateClusterMarkers);
  }

  function onMapClick(e) {
    var box = [[e.point.x - 10, e.point.y - 10], [e.point.x + 10, e.point.y + 10]];
    var pins = map.queryRenderedFeatures([[e.point.x - 2, e.point.y - 2], [e.point.x + 2, e.point.y + 2]], { layers: ["spot-pins"] });
    var hits = pins.length ? pins : map.queryRenderedFeatures(box, { layers: ["spot-dots"] });
    if (hits.length) {
      var ids = [];
      hits.forEach(function (f) { if (ids.indexOf(f.properties.id) < 0) ids.push(f.properties.id); });
      if (ids.length === 1) { showSpot(ids[0], false); return; }
      // Vic spotu skoro na stejnem miste: seznam (jako v appce).
      var first = spotsByID[ids[0]];
      var same = ids.every(function (id) {
        var s = spotsByID[id];
        return s && Math.abs(s.lat - first.lat) < 0.0003 && Math.abs(s.lon - first.lon) < 0.0005;
      });
      if (same || map.getZoom() >= 17) { selectSpot(null); renderChoice(ids); openPanel("card"); }
      else showSpot(pins.length ? ids[0] : ids[0], false);
      return;
    }
    var clusters = map.queryRenderedFeatures(box, { layers: ["spot-clusters"] });
    if (clusters.length) { zoomIntoCluster(clusters[0]); return; }
    if (panelMode === "card" && window.innerWidth < 720) closePanel();
  }

  function zoomIntoCluster(feature) {
    map.getSource("spots").getClusterExpansionZoom(feature.properties.cluster_id).then(function (zoom) {
      map.easeTo({ center: feature.geometry.coordinates, zoom: Math.min(zoom + 0.5, 18) });
    });
  }

  // Shluky jako v appce: bile kolecko, okraj jako kolac z barev kategorii, cislo uprostred.
  var markers = {};
  var markersOnScreen = {};

  function clusterElement(props) {
    var total = props.point_count;
    var stops = [];
    var at = 0;
    categories.forEach(function (c) {
      var n = props[c] || 0;
      if (!n) return;
      var from = at / total * 360, to = (at + n) / total * 360;
      stops.push(D.CATEGORY_COLORS[c] + " " + from.toFixed(1) + "deg " + to.toFixed(1) + "deg");
      at += n;
    });
    var size = total < 10 ? 34 : total < 100 ? 40 : total < 1000 ? 46 : 52;
    var node = el("button", "cluster");
    node.type = "button";
    node.style.width = size + "px";
    node.style.height = size + "px";
    node.style.background = "conic-gradient(" + stops.join(", ") + ")";
    var inner = el("span", "cluster-inner", total >= 1000 ? (Math.round(total / 100) / 10).toString().replace(".", lang === "cs" ? "," : ".") + "k" : String(total));
    node.appendChild(inner);
    node.setAttribute("aria-label", String(total));
    return node;
  }

  function updateClusterMarkers() {
    if (!map.getSource("spots") || !map.isSourceLoaded("spots")) return;
    var next = {};
    var found = map.querySourceFeatures("spots", { filter: ["has", "point_count"] });
    for (var i = 0; i < found.length; i++) {
      var f = found[i];
      var props = f.properties;
      var id = props.cluster_id + ":" + props.point_count;
      if (next[id]) continue;
      var marker = markers[id];
      if (!marker) {
        var node = clusterElement(props);
        (function (feature) {
          node.addEventListener("click", function (e) { e.stopPropagation(); zoomIntoCluster(feature); });
        })({ properties: props, geometry: f.geometry });
        marker = markers[id] = new maplibregl.Marker({ element: node }).setLngLat(f.geometry.coordinates);
      }
      next[id] = marker;
      if (!markersOnScreen[id]) marker.addTo(map);
    }
    for (var key in markersOnScreen) if (!next[key]) markersOnScreen[key].remove();
    markersOnScreen = next;
  }

  // --- Stahovani po dlazdicich ---

  var loadTimer = null;
  var retryDelay = 3000;

  function scheduleLoad(delay) {
    clearTimeout(loadTimer);
    loadTimer = setTimeout(loadVisible, delay);
  }

  function loadVisible() {
    if (!hasData) return;
    var b = map.getBounds();
    var list = D.tiles(b.getSouth(), b.getNorth(), b.getWest(), b.getEast());
    if (!list) { setStatus(T.zoomIn, true); return; }
    var slow = setTimeout(function () { setStatus(T.loading, true); }, 400);
    D.load(list).then(function (changed) {
      clearTimeout(slow);
      retryDelay = 3000;
      if (changed) refreshSource();
      setStatus(D.demo ? T.demo : null, false);
      if (!D.visibleSpots().length && changed) setStatus(T.empty);
    }).catch(function (error) {
      clearTimeout(slow);
      console.warn("Spotr: loading spots failed", error);
      setStatus(T.failed, true);
      scheduleLoad(retryDelay);
      retryDelay = Math.min(retryDelay * 2, 60000);
    });
  }

  // --- Hledani: spoty podle jmena (uz stazene) a mista z Photonu (OpenStreetMap, bez obchodu a firem) ---

  var PHOTON = "https://photon.komoot.io/api/";
  var searchInput = byId("search-input");
  var searchBox = byId("search-results");
  var searchTimer = null;
  var searchSeq = 0;
  var searchHits = [];

  function plain(text) {
    return String(text || "").normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase().trim();
  }

  function findSpots(query) {
    var q = plain(query);
    if (q.length < 2) return [];
    var found = [];
    for (var id in spotsByID) {
      var s = spotsByID[id];
      if (!s.name || !matches(s)) continue;
      var name = plain(s.name);
      var at = name.indexOf(q);
      if (at < 0) continue;
      found.push({ spot: s, score: at === 0 ? 0 : name.charAt(at - 1) === " " ? 1 : 2 });
    }
    found.sort(function (a, b) { return a.score - b.score || a.spot.name.length - b.spot.name.length; });
    return found.slice(0, 4).map(function (f) { return f.spot; });
  }

  function kmBetween(lat1, lon1, lat2, lon2) {
    var dLat = (lat2 - lat1) * 111.2;
    var dLon = (lon2 - lon1) * 111.2 * Math.cos((lat1 + lat2) / 2 * Math.PI / 180);
    return Math.sqrt(dLat * dLat + dLon * dLon);
  }

  function placeLabel(p) {
    var name = p.name || [p.street, p.housenumber].filter(Boolean).join(" ");
    var detail = [p.name && p.street ? [p.street, p.housenumber].filter(Boolean).join(" ") : "", p.district, p.city, p.country]
      .filter(function (x, i, all) { return x && x !== name && all.indexOf(x) === i; });
    return { name: name, detail: detail.slice(0, 2).join(", ") };
  }

  function findPlaces(query) {
    if (query.length < 3) return Promise.resolve([]);
    var c = map.getCenter();
    var url = PHOTON + "?q=" + encodeURIComponent(query) + "&limit=12&lat=" + c.lat.toFixed(2) + "&lon=" + c.lng.toFixed(2) +
      (lang === "en" ? "&lang=en" : "") + "&osm_tag=!shop&osm_tag=!amenity&osm_tag=!craft&osm_tag=!office";
    return fetch(url, { credentials: "omit", referrerPolicy: "no-referrer" }).then(function (r) {
      if (!r.ok) throw new Error("photon " + r.status);
      return r.json();
    }).then(function (json) {
      var seen = {};
      var places = [];
      (json.features || []).forEach(function (f) {
        var p = f.properties || {}, g = f.geometry || {};
        if (!g.coordinates || typeof g.coordinates[0] !== "number") return;
        var label = placeLabel(p);
        if (!label.name) return;
        var key = label.name + "|" + label.detail;
        if (seen[key]) return; // ulice z vic kusu jen jednou
        seen[key] = true;
        places.push({ label: label, lon: g.coordinates[0], lat: g.coordinates[1], extent: p.extent, kind: p.type });
      });
      // Napred mista blizko vyrezu a velka mista (mesta, zeme), pak zbytek. Photon sam blizkost skoro nebere.
      var BIG = { city: 1, county: 1, state: 1, country: 1 };
      places.forEach(function (pl, i) {
        var near = kmBetween(c.lat, c.lng, pl.lat, pl.lon) < 30;
        pl.rank = (near || BIG[pl.kind] ? 0 : 1) * 100 + i;
      });
      places.sort(function (a, b) { return a.rank - b.rank; });
      return places.slice(0, 5);
    });
  }

  function hideResults() {
    searchBox.hidden = true;
    searchInput.setAttribute("aria-expanded", "false");
  }

  function resultRow(icon, name, detail, onPick) {
    var row = el("button", "result-row");
    row.type = "button";
    row.setAttribute("role", "option");
    row.appendChild(icon);
    var text = el("span", "result-text");
    text.appendChild(el("span", "result-name", name));
    if (detail) text.appendChild(el("span", "result-detail", detail));
    row.appendChild(text);
    // mousedown, ne click: input by jinak ztratil fokus a seznam zmizel driv
    row.addEventListener("mousedown", function (e) { e.preventDefault(); });
    row.addEventListener("click", onPick);
    searchHits.push(onPick);
    return row;
  }

  function showResults(spots, places, failed) {
    searchBox.textContent = "";
    searchHits = [];
    if (spots.length) {
      searchBox.appendChild(el("div", "result-head", T.searchSpots));
      spots.forEach(function (s) {
        var icon = el("img", "type-icon");
        icon.src = "pins/" + s.type + ".svg";
        icon.alt = "";
        searchBox.appendChild(resultRow(icon, s.name, typeName(s.type), function () { pickSpot(s); }));
      });
    }
    if (places.length) {
      searchBox.appendChild(el("div", "result-head", T.searchPlaces));
      places.forEach(function (p) {
        var icon = document.querySelector(".search-icon").cloneNode(true);
        icon.setAttribute("class", "result-icon");
        searchBox.appendChild(resultRow(icon, p.label.name, p.label.detail, function () { pickPlace(p); }));
      });
    }
    if (!spots.length && !places.length) searchBox.appendChild(el("div", "result-empty", failed ? T.searchFailed : T.searchNone));
    searchBox.hidden = false;
    searchInput.setAttribute("aria-expanded", "true");
  }

  function runSearch() {
    var query = searchInput.value.trim();
    var seq = ++searchSeq;
    if (query.length < 2) { hideResults(); return; }
    var spots = findSpots(query);
    if (spots.length) showResults(spots, []);
    findPlaces(query).then(function (places) {
      if (seq === searchSeq) showResults(spots, places);
    }, function () {
      if (seq === searchSeq) showResults(spots, [], true);
    });
  }

  function endSearch() {
    hideResults();
    searchInput.blur();
  }

  function pickSpot(spot) {
    endSearch();
    if (map.getZoom() < 16) map.jumpTo({ center: [spot.lon, spot.lat], zoom: 16 });
    showSpot(spot.id, true);
  }

  // Zoom podle druhu mista (jako PlaceKind v appce).
  var PLACE_ZOOM = { house: 17, street: 16, locality: 15, district: 14, city: 12, county: 10, state: 8, country: 6 };

  function pickPlace(place) {
    endSearch();
    if (panelMode) closePanel();
    var e = place.extent;
    if (Array.isArray(e) && e.length === 4 && place.kind !== "house") {
      map.fitBounds([[e[0], e[3]], [e[2], e[1]]], { padding: 40, maxZoom: 17, duration: 800 });
    } else {
      map.flyTo({ center: [place.lon, place.lat], zoom: PLACE_ZOOM[place.kind] || 15, duration: 800 });
    }
  }

  searchInput.addEventListener("input", function () {
    byId("search-clear").hidden = !searchInput.value;
    clearTimeout(searchTimer);
    searchTimer = setTimeout(runSearch, 300);
  });
  searchInput.addEventListener("keydown", function (e) {
    if (e.key === "Enter") {
      e.preventDefault();
      clearTimeout(searchTimer);
      if (searchHits.length && !searchBox.hidden) searchHits[0]();
      else runSearch();
    } else if (e.key === "Escape") {
      e.stopPropagation();
      endSearch();
    }
  });
  searchInput.addEventListener("focus", function () {
    if (searchInput.value.trim().length >= 2 && searchBox.childNodes.length) {
      searchBox.hidden = false;
      searchInput.setAttribute("aria-expanded", "true");
    }
  });
  searchInput.addEventListener("blur", function () { setTimeout(hideResults, 150); });
  byId("search-clear").addEventListener("mousedown", function (e) { e.preventDefault(); });
  byId("search-clear").addEventListener("click", function () {
    searchInput.value = "";
    byId("search-clear").hidden = true;
    searchSeq++;
    searchBox.textContent = "";
    hideResults();
    searchInput.focus();
  });

  // --- Start ---

  translatePage();
  updateFilterButton();

  byId("filter-button").addEventListener("click", function () {
    if (panelMode === "filter") { closePanel(); return; }
    selectSpot(null);
    renderFilter();
    openPanel("filter");
  });
  byId("panel-close").addEventListener("click", closePanel);
  document.addEventListener("keydown", function (e) { if (e.key === "Escape" && panelMode) closePanel(); });

  if (config.googlePlayURL) {
    var play = el("a", "get-app-play", T.getAppPlay);
    play.href = config.googlePlayURL;
    byId("get-app").after(play);
  }

  // Nazvy mest a ulic v jazyce stranky, kde je v OpenStreetMap maji.
  function localizeLabels() {
    var layers = map.getStyle().layers || [];
    layers.forEach(function (layer) {
      if (layer.type !== "symbol" || !layer.layout || !layer.layout["text-field"]) return;
      var field = JSON.stringify(layer.layout["text-field"]);
      if (field.indexOf("name") < 0 || field.indexOf("ref") >= 0) return;
      map.setLayoutProperty(layer.id, "text-field", ["coalesce", ["get", "name:" + lang], ["get", "name:latin"], ["get", "name"]]);
    });
  }

  // Obchody, skoly a dalsi mista z mapy by se pletly se spoty: pryc, zastavky MHD zustanou.
  function hidePlaces() {
    (map.getStyle().layers || []).forEach(function (layer) {
      if (/^poi_r/.test(layer.id)) map.setLayoutProperty(layer.id, "visibility", "none");
    });
  }

  map.on("load", function () {
    try { localizeLabels(); hidePlaces(); } catch (e) { /* mapa zustane, jak je */ }
    loadIcons().then(function () {
      addLayers();
      if (!hasData) { setStatus(T.noToken, true); return; }
      if (D.demo) setStatus(T.demo, true);
      loadVisible();
    });
  });
  map.on("moveend", function () { scheduleLoad(250); });
})();
