// Data mapy spotu: verejna databaze iCloudu jen pro cteni, po dlazdicich geohashe jako appka.
// Stejna pravidla jako iOS (Spotr/Community/CommunityModel.swift, Community.swift):
// - dlazdice = geohash se 4 znaky, dotaz "geohash je jeden z techto", nejvys 16 dlazdic najednou,
// - spot cekajici na moderatora (review pending nebo rejected bez rozhodnuti Schvalit / Nechat) se neukazuje,
// - spot nebo fotka s rozhodnutim Odstranit / Odmitnout, nebo se 3+ nahlasenimi od posledniho Nechat, se neukazuje,
// - autor jen prezdivkou ze zaznamu, anonymni zustane anonymni.
// Web nic nezapisuje a nikoho neprihlasuje. Texty z databaze jdou na stranku jen pres textContent (map.js).
"use strict";

var SpotrData = (function () {
  var config = window.SPOTR_CONFIG || {};

  // --- Geohash (jako enum Geohash v appce) ---

  var PRECISION = 4;
  // Appka bere nejvys 16 dlazdic (asi 100 x 80 km). Web az 48 (cela Praha a okoli, vetsi mesto i z dalky),
  // stahuje je ale po 16 v jednom dotazu, stejne jako appka.
  var MAX_TILES = 1200;      // asi cela CR na sirokem displeji
  var TILES_PER_QUERY = 200; // CloudKit bere v IN nejvys 250 hodnot
  var ALPHABET = "0123456789bcdefghjkmnpqrstuvwxyz";

  function cellSize() {
    var bits = PRECISION * 5;
    var lonBits = Math.floor((bits + 1) / 2);
    var latBits = Math.floor(bits / 2);
    return { lat: 180 / Math.pow(2, latBits), lon: 360 / Math.pow(2, lonBits) };
  }

  function encode(lat, lon) {
    var latR = [-90, 90], lonR = [-180, 180];
    var result = "", bit = 0, value = 0, even = true;
    while (result.length < PRECISION) {
      var r = even ? lonR : latR;
      var v = even ? lon : lat;
      var mid = (r[0] + r[1]) / 2;
      if (v >= mid) { value = value * 2 + 1; r[0] = mid; } else { value *= 2; r[1] = mid; }
      even = !even;
      if (++bit === 5) { result += ALPHABET[value]; bit = 0; value = 0; }
    }
    return result;
  }

  function wrap(lon) {
    while (lon >= 180) lon -= 360;
    while (lon < -180) lon += 360;
    return lon;
  }

  // Dlazdice pro vyrez. null = vyrez je moc velky (staci priblizit), stejne jako Geohash.tiles v appce.
  function tiles(minLat, maxLat, minLon, maxLon) {
    var size = cellSize();
    var rows = Math.ceil((maxLat - minLat) / size.lat) + 1;
    var cols = Math.ceil((maxLon - minLon) / size.lon) + 1;
    if (rows * cols > MAX_TILES * 2) return null;
    var result = [];
    for (var lat = minLat; ; lat = Math.min(lat + size.lat, maxLat)) {
      for (var lon = minLon; ; lon = Math.min(lon + size.lon, maxLon)) {
        var hash = encode(Math.min(Math.max(lat, -89.999), 89.999), wrap(lon));
        if (result.indexOf(hash) < 0) result.push(hash);
        if (lon >= maxLon) break;
      }
      if (lat >= maxLat) break;
    }
    return result.length <= MAX_TILES ? result : null;
  }

  // --- Texty z cizich zaznamu (limity jako TextLimits v appce) ---

  var LIMITS = { name: 60, note: 500, nickname: 24, bestTime: 60, hours: 120, website: 200, address: 120 };

  function clean(text, kind, multiline) {
    var t = typeof text === "string" ? text : "";
    // Bez ridicich znaku a znaku, co obraci smer textu.
    t = t.replace(/[\u0000-\u0008\u000B-\u001F\u007F-\u009F‪-‮⁦-⁩]/g, "");
    if (!multiline) t = t.replace(/\s+/g, " ");
    t = t.trim();
    return Array.from(t).slice(0, LIMITS[kind] || 60).join("");
  }

  // --- Typy (SpotType v appce) ---

  var TYPES = ["rail-flat", "rail-down", "box-flat", "box-down", "manual-pad", "stairs", "gap", "drop",
    "quarter", "bank", "wallride", "curved-wallride", "other", "skatepark", "pumptrack-asphalt", "pumptrack-dirt"];

  var GROUPS = {
    skatepark: ["skatepark"],
    pumptrack: ["pumptrack-asphalt", "pumptrack-dirt"],
    street: TYPES.slice(0, 13)
  };

  function groupOf(type) {
    if (type === "skatepark") return "skatepark";
    if (GROUPS.pumptrack.indexOf(type) >= 0) return "pumptrack";
    return "street";
  }

  // Barva kategorie (SpotCategory) pro kolac u shluku a tecky.
  var CATEGORY = {
    "rail-flat": "rail", "rail-down": "rail",
    "box-flat": "box", "box-down": "box", "manual-pad": "box",
    "stairs": "drop", "gap": "drop", "drop": "drop",
    "quarter": "trans", "bank": "trans", "wallride": "trans", "curved-wallride": "trans",
    "other": "other", "skatepark": "skatepark",
    "pumptrack-asphalt": "pumptrack", "pumptrack-dirt": "pumptrack"
  };
  var CATEGORY_COLORS = {
    rail: "#E8413A", box: "#2F7DE1", drop: "#F5C518", trans: "#9B4DDB",
    other: "#4ADE80", skatepark: "#5E6B7A", pumptrack: "#A0622D"
  };
  var TYPE_COLORS = {
    "rail-flat": "#E8413A", "rail-down": "#B3261E", "box-flat": "#2F7DE1", "box-down": "#1A4FA8",
    "manual-pad": "#5B9DF0", "stairs": "#F5C518", "gap": "#E0A100", "drop": "#FFD84A",
    "quarter": "#9B4DDB", "bank": "#A562E3", "wallride": "#6E2FB0", "curved-wallride": "#C45BD9",
    "other": "#4ADE80", "skatepark": "#5E6B7A", "pumptrack-asphalt": "#8A5226", "pumptrack-dirt": "#B0703A"
  };

  // Od verze 1.1 je skatepark i bikepark jeden typ Skate/bikepark (id "skatepark"), stary "bikepark" se cte jako on.
  function upgradeType(t) { return t === "bikepark" ? "skatepark" : t; }
  function validType(t) { t = upgradeType(t); return TYPES.indexOf(t) >= 0 ? t : "other"; }

  // --- Pravidla (ReviewRule, Moderation) ---

  var HIDE_AFTER_REPORTS = 3;
  var NEW_DAYS = 14;

  function clears(action) { return action === "restore" || action === "approve"; }
  function hides(action) { return action === "hide" || action === "remove" || action === "reject"; }

  // Ceka na moderatora: ostatni ho nevidi (ReviewRule.isWaiting).
  function isWaiting(review, decision) {
    if (review !== "pending" && review !== "rejected") return false;
    return !(decision && clears(decision.action));
  }

  // Skryty pro vsechny (Moderation.isHidden).
  function isHidden(reporters, decision) {
    if (decision && hides(decision.action)) return true;
    var count = 0;
    for (var who in reporters) {
      if (decision && clears(decision.action) && !(reporters[who] > decision.date)) continue;
      count++;
    }
    return count >= HIDE_AFTER_REPORTS;
  }

  // --- CloudKit Web Services ---

  function hasToken() { return !!config.ckApiToken; }

  function endpoint(op) {
    return "https://api.apple-cloudkit.com/database/1/" + encodeURIComponent(config.container) + "/" +
      encodeURIComponent(config.environment) + "/public/records/" + op + "?ckAPIToken=" + encodeURIComponent(config.ckApiToken);
  }

  function post(op, body) {
    return fetch(endpoint(op), {
      method: "POST",
      headers: { "Content-Type": "text/plain" }, // bez preflight dotazu, CloudKit JSON prijme
      body: JSON.stringify(body),
      credentials: "omit",
      referrerPolicy: "no-referrer"
    }).then(function (response) {
      return response.json().then(function (json) {
        if (!response.ok) {
          var error = new Error((json && (json.serverErrorCode || json.reason)) || ("HTTP " + response.status));
          error.status = response.status;
          throw error;
        }
        return json;
      });
    });
  }

  // Vsechny zaznamy dotazu, po strankach (continuationMarker). Nejvys `max` zaznamu.
  function query(recordType, filterBy, desiredKeys, max) {
    var all = [];
    var limit = max || 5000;
    function page(marker) {
      var body = { query: { recordType: recordType }, resultsLimit: 200 };
      if (filterBy) body.query.filterBy = filterBy;
      if (desiredKeys) body.desiredKeys = desiredKeys;
      if (marker) body.continuationMarker = marker;
      return post("query", body).then(function (json) {
        var records = json.records || [];
        for (var i = 0; i < records.length; i++) if (!records[i].serverErrorCode) all.push(records[i]);
        if (json.continuationMarker && all.length < limit) return page(json.continuationMarker);
        return all;
      });
    }
    return page(null);
  }

  function inTiles(list) {
    return [{ fieldName: "geohash", comparator: "IN", fieldValue: { value: list, type: "STRING_LIST" } }];
  }

  function field(record, key) {
    var f = record.fields && record.fields[key];
    return f ? f.value : undefined;
  }

  function str(record, key) { var v = field(record, key); return typeof v === "string" ? v : ""; }
  function list(record, key) {
    var v = field(record, key);
    return Array.isArray(v) ? v.filter(function (x) { return typeof x === "string"; }) : [];
  }
  function num(record, key) { var v = field(record, key); return typeof v === "number" ? v : null; }

  var UUID_RE = /^[0-9A-Fa-f]{8}(-[0-9A-Fa-f]{4}){3}-[0-9A-Fa-f]{12}$/;

  function parsePark(raw) {
    if (!raw) return null;
    var p;
    try { p = JSON.parse(raw); } catch (e) { return null; }
    if (!p || typeof p !== "object") return null;
    var info = {
      cover: p.c === "indoor" || p.c === "outdoor" ? p.c : null,
      fee: p.f === "free" || p.f === "paid" ? p.f : null,
      hours: clean(p.h, "hours"),
      website: clean(p.w, "website"),
      address: clean(p.a, "address"),
      osm: p.s === "osm"
    };
    return info.cover || info.fee || info.hours || info.website || info.address ? info : null;
  }

  // Zaznam PublicSpot na spot pro mapu. null = poskozeny zaznam.
  function spotFromRecord(record) {
    var name = record.recordName || "";
    if (name.indexOf("spot.") !== 0 || !UUID_RE.test(name.slice(5))) return null;
    var loc = field(record, "location");
    if (!loc || typeof loc.latitude !== "number" || typeof loc.longitude !== "number") return null;
    if (Math.abs(loc.latitude) > 90 || Math.abs(loc.longitude) > 180) return null;
    var type = validType(str(record, "type"));
    var extra = list(record, "extraTypes").map(upgradeType)
      .filter(function (t, i, all) { return TYPES.indexOf(t) >= 0 && t !== type && all.indexOf(t) === i; });
    var published = num(record, "publishedAt") || (record.created && record.created.timestamp) || 0;
    return {
      id: name.slice(5).toUpperCase(),
      name: clean(str(record, "name"), "name"),
      type: type,
      extraTypes: extra,
      note: clean(str(record, "note"), "note", true),
      bust: ["chill", "sometimes", "instant"].indexOf(str(record, "bust")) >= 0 ? str(record, "bust") : "",
      bestTime: clean(str(record, "bestTime"), "bestTime"),
      bestTimeTags: list(record, "bestTimeTags"),
      photoIDs: list(record, "photoIDs").filter(function (p) { return /^[A-Za-z0-9._-]{1,80}$/.test(p); }),
      rejectedPhotoIDs: list(record, "rejectedPhotoIDs"),
      lat: loc.latitude,
      lon: loc.longitude,
      geohash: encode(loc.latitude, loc.longitude),
      publishedAt: published,
      authorName: str(record, "authorID") ? clean(str(record, "authorName"), "nickname") : "",
      verified: num(record, "verifiedOnSite") === 1,
      review: str(record, "review"),
      park: parsePark(str(record, "parkInfo")),
      status: null,
      rating: null
    };
  }

  // --- Mezipamet (jen v pameti stranky, nic se neuklada) ---

  var TILE_MAX_AGE = 10 * 60 * 1000;
  var tileFetched = {};   // dlazdice -> kdy
  var tileSpots = {};     // dlazdice -> [spot]
  var reports = {};       // cil (spot nebo fotka) -> { nahlasovatel: kdy }
  var moderation = null;  // cil -> { action, date }
  var moderationFetched = 0;
  var inFlight = {};      // dlazdice -> stahovani, ktere prave bezi

  function fetchModeration() {
    if (moderation && Date.now() - moderationFetched < TILE_MAX_AGE) return Promise.resolve();
    return query("Moderation", null, ["targetID", "action", "createdAt"], 10000).then(function (records) {
      var result = {};
      records.forEach(function (r) {
        var target = str(r, "targetID");
        var action = str(r, "action");
        if (!target || !action) return;
        result[target] = { action: action, date: num(r, "createdAt") || (r.modified && r.modified.timestamp) || 0 };
      });
      moderation = result;
      moderationFetched = Date.now();
    });
  }

  function decision(target) { return moderation ? moderation[target] : undefined; }

  // Stahne dlazdice, ktere nejsou v mezipameti. Vrati true, kdyz se neco zmenilo.
  function load(tileList) {
    var now = Date.now();
    var missing = tileList.filter(function (t) { return !tileFetched[t] || now - tileFetched[t] > TILE_MAX_AGE; });
    // Dlazdice, ktere se uz stahuji (treba z predchoziho posunu mapy), se nestahuji znovu.
    var waiting = [];
    missing = missing.filter(function (t) {
      if (inFlight[t]) { if (waiting.indexOf(inFlight[t]) < 0) waiting.push(inFlight[t]); return false; }
      return true;
    });
    if (!missing.length && !waiting.length) return Promise.resolve(false);
    var fresh = Promise.resolve();
    if (missing.length) {
      if (demo) {
        fresh = demoLoad(missing);
      } else {
        var chunks = [];
        for (var i = 0; i < missing.length; i += TILES_PER_QUERY) chunks.push(missing.slice(i, i + TILES_PER_QUERY));
        fresh = fetchModeration().then(function () { return Promise.all(chunks.map(loadChunk)); });
      }
      var mine = fresh;
      missing.forEach(function (t) { inFlight[t] = mine; });
      fresh = fresh.then(function () {
        missing.forEach(function (t) { if (inFlight[t] === mine) delete inFlight[t]; });
      }, function (error) {
        missing.forEach(function (t) { if (inFlight[t] === mine) delete inFlight[t]; });
        throw error;
      });
    }
    return Promise.all([fresh].concat(waiting)).then(function () { return true; });
  }

  function loadChunk(chunk) {
    var filter = inTiles(chunk);
    return Promise.all([
      query("PublicSpot", filter),
      query("Report", filter, ["targetID", "reporterID", "createdAt", "reason"]),
      query("SpotUpdate", filter, ["spotID", "status", "createdAt"]),
      query("PublicRating", filter, ["spotID", "authorID", "stars"])
    ]).then(function (res) {
      merge(chunk, res[0].map(spotFromRecord).filter(Boolean), res[1], res[2], res[3]);
    });
  }

  function merge(tileList, spots, reportRecords, updateRecords, ratingRecords) {
    reportRecords.forEach(function (r) {
      if (str(r, "reason") === "removedBySpotOwner") return; // jen pro street knowledge
      var target = str(r, "targetID"), who = str(r, "reporterID");
      if (!target || !who) return;
      (reports[target] = reports[target] || {})[who] = num(r, "createdAt") || 0;
    });
    // Stav: posledni zaznam u kazdeho spotu.
    var status = {};
    updateRecords.forEach(function (r) {
      var id = str(r, "spotID").toUpperCase(), s = str(r, "status"), at = num(r, "createdAt") || 0;
      if (["standing", "skatestopped", "demolished"].indexOf(s) < 0) return;
      if (!status[id] || status[id].date < at) status[id] = { status: s, date: at };
    });
    // Hodnoceni: jeden zaznam na cloveka a spot.
    var ratings = {};
    ratingRecords.forEach(function (r) {
      var id = str(r, "spotID").toUpperCase(), who = str(r, "authorID"), stars = num(r, "stars");
      if (!id || !who || !(stars >= 1 && stars <= 5)) return;
      (ratings[id] = ratings[id] || {})[who] = stars;
    });
    tileList.forEach(function (t) { tileSpots[t] = []; tileFetched[t] = Date.now(); });
    spots.forEach(function (spot) {
      if (!tileSpots[spot.geohash]) return;
      if (status[spot.id]) spot.status = status[spot.id].status;
      var r = ratings[spot.id];
      if (r) {
        var values = Object.keys(r).map(function (k) { return r[k]; });
        var sum = values.reduce(function (a, b) { return a + b; }, 0);
        spot.rating = { average: sum / values.length, count: values.length };
      }
      tileSpots[spot.geohash].push(spot);
    });
  }

  // Spoty, ktere se smi ukazat (pravidla se pocitaji pri kazdem cteni, moderace se mohla zmenit).
  function visibleSpots() {
    var result = [];
    for (var t in tileSpots) {
      var spots = tileSpots[t];
      for (var i = 0; i < spots.length; i++) {
        var s = spots[i];
        var d = decision(s.id);
        if (isWaiting(s.review, d)) continue;
        if (isHidden(reports[s.id] || {}, d)) continue;
        result.push(s);
      }
    }
    return result;
  }

  function visiblePhotos(spot) {
    return spot.photoIDs.filter(function (id) {
      if (spot.rejectedPhotoIDs.indexOf(id) >= 0) return false;
      return !isHidden(reports[id] || {}, decision(id));
    });
  }

  // Odkazy na fotky (rozmazane verejne kopie). Odkaz z iCloudu plati jen chvili, proto az pri otevreni karty.
  var photoURLs = {};
  function photoURL(id, variant) {
    var key = id + "|" + variant;
    if (photoURLs[key]) return photoURLs[key];
    if (demo) return (photoURLs[key] = Promise.resolve(demoPhoto(id)));
    var keys = variant === "full" ? ["full"] : ["thumb", "full"];
    photoURLs[key] = post("lookup", { records: [{ recordName: "photo." + id }], desiredKeys: keys }).then(function (json) {
      var record = json.records && json.records[0];
      if (!record || record.serverErrorCode) return null;
      for (var i = 0; i < keys.length; i++) {
        var asset = field(record, keys[i]);
        if (asset && typeof asset.downloadURL === "string" && /^https:\/\/[a-z0-9.-]+\.icloud-content\.com\//.test(asset.downloadURL)) {
          return asset.downloadURL.replace("${f}", "photo.jpg");
        }
      }
      return null;
    }).catch(function () { delete photoURLs[key]; return null; });
    return photoURLs[key];
  }

  // --- Kratky odkaz na spot (SpotLink.shortCode v appce): 16 bajtu id jako base64url ---

  function shortCode(uuid) {
    var hex = uuid.replace(/-/g, "");
    var bin = "";
    for (var i = 0; i < 32; i += 2) bin += String.fromCharCode(parseInt(hex.substr(i, 2), 16));
    return btoa(bin).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
  }

  // --- Ukazkova data (?demo): vymyslene spoty po Praze a CR, na zkouseni bez tokenu ---

  var demo = /(^|[?&])demo(=|&|$)/.test(location.search);
  var demoAll = null;

  function seeded(seed) {
    return function () {
      seed = (seed * 1664525 + 1013904223) % 4294967296;
      return seed / 4294967296;
    };
  }

  function buildDemo() {
    var rnd = seeded(42);
    var places = [
      [50.0755, 14.4378, 0.08, 1400], [49.1951, 16.6068, 0.05, 400], [49.7384, 13.3736, 0.04, 200],
      [49.8209, 18.2625, 0.05, 250], [50.7663, 15.0543, 0.03, 120], [49.5938, 17.2509, 0.03, 120],
      [50.2092, 15.8328, 0.03, 100], [48.9745, 14.4743, 0.03, 100], [50.0880, 14.4208, 0.6, 400],
      [48.2082, 16.3738, 0.06, 250], [52.52, 13.405, 0.08, 300]
    ];
    var words = ["Letná", "Stalin", "Smíchov", "Vinohrady", "Florenc", "Žižkov", "Karlín", "Holešovice", "Náplavka",
      "Anděl", "Palmovka", "Kačerov", "Chodov", "Háje", "Opatov", "Dejvice", "Hradčanská", "Vltavská", "Libeň", "Nusle"];
    var kinds = ["handrail", "ledge", "hubba", "gap", "banka", "wallride", "manual pad", "schody", "drop", "quarter"];
    var notes = ["", "", "Hladký beton, večer svítí lampa.", "Ochranka chodí kolem šesté.",
      "Krátký nájezd, přistání do mírného kopce. Po dešti klouže.",
      "Super spot na filmování, hlavně ráno, kdy tu nikdo není. Pozor na auta při výjezdu z garáží. Rail je trochu nakřivo, ale jede se dobře. Dlouhý popis na zkoušku, jak karta zvládne víc textu a jestli se dobře čte na mobilu i na počítači."];
    var tags = ["morning", "daytime", "evening", "night", "weekend", "weekdays", "afterHours", "dry"];
    var all = [];
    var n = 0;
    places.forEach(function (p) {
      for (var i = 0; i < p[3]; i++) {
        var a = rnd() * Math.PI * 2, r = Math.sqrt(rnd()) * p[2];
        var lat = p[0] + Math.sin(a) * r, lon = p[1] + Math.cos(a) * r * 1.5;
        var pick = rnd();
        var type = pick < 0.06 ? "skatepark" : pick < 0.09 ? GROUPS.pumptrack[Math.floor(rnd() * 2)] : TYPES[Math.floor(rnd() * 13)];
        var id = "DE000000-0000-4000-8000-" + ("000000000000" + (n++).toString(16)).slice(-12);
        var photos = [];
        var pc = rnd() < 0.5 ? Math.floor(rnd() * 4) + 1 : 0;
        for (var k = 0; k < pc; k++) photos.push("demo" + n + "-" + k);
        var tagList = [];
        tags.forEach(function (t) { if (rnd() < 0.15) tagList.push(t); });
        var spot = {
          id: id.toUpperCase(),
          name: type === "skatepark" ? "Demo skatepark " + words[Math.floor(rnd() * words.length)] :
            type.indexOf("pump") === 0 ? "Demo pumptrack " + words[Math.floor(rnd() * words.length)] :
            words[Math.floor(rnd() * words.length)] + " " + kinds[Math.floor(rnd() * kinds.length)],
          type: type,
          extraTypes: rnd() < 0.2 && groupOf(type) === "street" ? [TYPES[Math.floor(rnd() * 13)]].filter(function (t) { return t !== type; }) : [],
          note: notes[Math.floor(rnd() * notes.length)],
          bust: groupOf(type) === "street" ? ["", "chill", "sometimes", "instant"][Math.floor(rnd() * 4)] : "",
          bestTime: rnd() < 0.1 ? "Po šesté, když odejde ochranka" : "",
          bestTimeTags: tagList,
          photoIDs: photos,
          rejectedPhotoIDs: [],
          lat: lat, lon: lon, geohash: encode(lat, lon),
          publishedAt: Date.now() - Math.floor(rnd() * 120) * 86400000,
          authorName: rnd() < 0.3 ? "" : ["krechkry", "bmx_honza", "skatepetra", "scootkuba"][Math.floor(rnd() * 4)],
          verified: rnd() < 0.3,
          review: rnd() < 0.03 ? "pending" : "",
          park: groupOf(type) === "street" ? null : {
            cover: rnd() < 0.3 ? "indoor" : "outdoor", fee: rnd() < 0.5 ? "free" : "paid",
            hours: rnd() < 0.5 ? "Po až Ne 9:00 až 21:00" : "", website: rnd() < 0.5 ? "skatepark.example.cz" : "",
            address: rnd() < 0.5 ? "Ukázková 12, Praha" : "", osm: rnd() < 0.5
          },
          status: rnd() < 0.2 ? ["standing", "skatestopped", "demolished"][Math.floor(rnd() * 3)] : null,
          rating: rnd() < 0.3 ? { average: 3 + rnd() * 2, count: 1 + Math.floor(rnd() * 6) } : null
        };
        all.push(spot);
      }
    });
    // Jeden anonymni s dlouhym nazvem, jeden ve fronte ke schvaleni (nema byt videt).
    all[0].name = "Demo spot s hodně dlouhým názvem, aby bylo vidět zalomení na kartě";
    all[0].authorName = "";
    all[0].note = notes[5];
    return all;
  }

  function demoLoad(missing) {
    if (!demoAll) demoAll = buildDemo();
    return new Promise(function (resolve) {
      setTimeout(function () {
        var spots = demoAll.filter(function (s) { return missing.indexOf(s.geohash) >= 0; });
        moderation = moderation || {};
        merge(missing, spots, [], [], []);
        resolve(true);
      }, 300);
    });
  }

  function demoPhoto(id) {
    var hue = 0;
    for (var i = 0; i < id.length; i++) hue = (hue * 31 + id.charCodeAt(i)) % 360;
    var svg = "<svg xmlns='http://www.w3.org/2000/svg' width='640' height='480'><defs><linearGradient id='g' x1='0' y1='0' x2='1' y2='1'>" +
      "<stop offset='0' stop-color='hsl(" + hue + ",55%,55%)'/><stop offset='1' stop-color='hsl(" + ((hue + 60) % 360) + ",55%,35%)'/></linearGradient></defs>" +
      "<rect width='640' height='480' fill='url(#g)'/><text x='320' y='250' font-family='sans-serif' font-size='40' fill='white' text-anchor='middle'>Demo foto</text></svg>";
    return "data:image/svg+xml," + encodeURIComponent(svg);
  }

  return {
    demo: demo,
    hasToken: hasToken,
    tiles: tiles,
    encode: encode,
    load: load,
    visibleSpots: visibleSpots,
    visiblePhotos: visiblePhotos,
    photoURL: photoURL,
    shortCode: shortCode,
    groupOf: groupOf,
    GROUPS: GROUPS,
    TYPES: TYPES,
    CATEGORY: CATEGORY,
    CATEGORY_COLORS: CATEGORY_COLORS,
    TYPE_COLORS: TYPE_COLORS,
    NEW_DAYS: NEW_DAYS,
    _test: { isWaiting: isWaiting, isHidden: isHidden, spotFromRecord: spotFromRecord, parsePark: parsePark }
  };
})();
