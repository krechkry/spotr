// Podklad mapy (Mapa, Satelit, Vysky) a 3D pro map.html. Stejne jako appka (Spotr/Map/MapStyle.swift):
// - Mapa: OpenFreeMap jako dosud, v 3D s terenem a budovami.
// - Satelit: letecke snimky se jmeny ulic a mist z mapy, v 3D s terenem. Zdroje jsou volna data bez klice:
//   Cesko ortofoto CUZK (CC BY 4.0), Rakousko basemap.at (CC BY 4.0), zbytek sveta Sentinel-2 cloudless
//   od EOX (zdarma pro nekomercni pouziti, jen asi 10 m na pixel). Esri a dalsi globalni snimky chteji ucet a klic.
// - Vysky: mapa s barevnou vrstvou vysek, jen 2D. Data a barevna skala jako appka (Spotr/Map/ElevationModel.swift):
//   Terrain Tiles (Mapzen, AWS Open Data), skala od nejnizsiho po nejvyssi misto ve vyrezu, prebarveni jen pri vyrazne zmene.
// 3D: na pocitaci tazeni se stisknutym koleckem mysi (nebo pravym tlacitkem, nebo s Ctrl), na mobilu dvema prsty.
// Skoro plocha mapa se po pusteni dosklopi na plochou (jako MapCameraState.snapsToFlat v appce).
"use strict";

(function () {
  var BASES = ["standard", "satellite", "elevation"];
  var STORE_KEY = "spotr.mapBase";
  var MAX_PITCH = 70;
  var FLAT_SNAP = 12;
  var TERRAIN_EXAGGERATION = 1.2;

  var CZ_BOUNDS = [12.09, 48.55, 18.86, 51.06];
  var AT_BOUNDS = [9.53, 46.37, 17.17, 49.02];
  var DEM_TILES = ["https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"];
  var DEM_ATTRIBUTION = '<a href="https://github.com/tilezen/joerd/blob/master/docs/attribution.md" target="_blank" rel="noopener">Terrain Tiles: Mapzen, AWS Open Data (EU-DEM Copernicus, USGS, NOAA, DGM Österreich a další)</a>';

  // Barevna skala vysek, stejna jako ElevationScale.stops v appce.
  var SCALE = [
    [0.00, "rgb(28,30,170)"],
    [0.09, "rgb(30,95,235)"],
    [0.19, "rgb(40,185,240)"],
    [0.28, "rgb(35,190,155)"],
    [0.38, "rgb(55,170,60)"],
    [0.48, "rgb(150,205,55)"],
    [0.56, "rgb(245,228,50)"],
    [0.68, "rgb(248,160,40)"],
    [0.81, "rgb(232,72,30)"],
    [0.92, "rgb(200,22,22)"],
    [1.00, "rgb(130,0,12)"]
  ];
  var ELEVATION_OPACITY = 0.5;  // ElevationController.alpha
  var MINIMUM_SPAN = 12;        // ElevationRange.minimumSpan
  var TRIM = 0.005;             // ElevationRange.trim
  var RECOLOR_OUTSIDE = 0.08;   // ElevationRange.recolorOutside
  var RECOLOR_NARROWER = 0.5;   // ElevationRange.recolorNarrower
  var SETTLE_DELAY = 400;       // ElevationController.settleDelay

  // --- Cista logika vysek (jako ElevationModel.swift) ---

  function terrarium(r, g, b) { return r * 256 + g + b / 256 - 32768; }

  function rangeOf(samples) {
    var valid = [];
    for (var i = 0; i < samples.length; i++) {
      var v = samples[i];
      if (isFinite(v) && v > -11000 && v < 9000) valid.push(v);
    }
    if (!valid.length) return null;
    valid.sort(function (a, b) { return a - b; });
    var cut = Math.floor(valid.length * TRIM);
    var low = valid[cut], high = valid[valid.length - 1 - cut];
    if (high - low < MINIMUM_SPAN) {
      var middle = (high + low) / 2;
      low = middle - MINIMUM_SPAN / 2;
      high = middle + MINIMUM_SPAN / 2;
    }
    return { low: low, high: high };
  }

  function span(range) { return Math.max(range.high - range.low, 0.001); }

  function recolor(current, view) {
    if (!current) return view;
    var margin = span(current) * RECOLOR_OUTSIDE;
    if (view.low < current.low - margin || view.high > current.high + margin) return view;
    if (span(view) < span(current) * RECOLOR_NARROWER) return view;
    return null;
  }

  function colorExpression(range) {
    var expr = ["interpolate", ["linear"], ["elevation"]];
    var s = span(range);
    SCALE.forEach(function (stop) { expr.push(range.low + stop[0] * s, stop[1]); });
    return expr;
  }

  function legendValues(range) {
    return [Math.round(range.low), Math.round((range.low + range.high) / 2), Math.round(range.high)];
  }

  // --- Dlazdice vysek pro rozsah vyrezu (stazene jednou, v pameti jen ridka mrizka 64 x 64) ---

  var GRID = 64;
  var gridCache = new Map();
  var GRID_CACHE_MAX = 64;

  function decodeTile(blob) {
    return createImageBitmap(blob).then(function (bitmap) {
      var canvas = document.createElement("canvas");
      canvas.width = GRID;
      canvas.height = GRID;
      var ctx = canvas.getContext("2d", { willReadFrequently: true });
      ctx.imageSmoothingEnabled = false;
      ctx.drawImage(bitmap, 0, 0, GRID, GRID);
      var px = ctx.getImageData(0, 0, GRID, GRID).data;
      var values = new Float32Array(GRID * GRID);
      for (var i = 0; i < values.length; i++) values[i] = terrarium(px[i * 4], px[i * 4 + 1], px[i * 4 + 2]);
      return values;
    });
  }

  function loadGrid(z, x, y) {
    var key = z + "/" + x + "/" + y;
    if (gridCache.has(key)) return gridCache.get(key);
    var url = DEM_TILES[0].replace("{z}", z).replace("{x}", x).replace("{y}", y);
    var promise = fetch(url).then(function (r) {
      if (!r.ok) throw new Error("dem " + r.status);
      return r.blob();
    }).then(decodeTile);
    promise.catch(function () { gridCache.delete(key); });
    gridCache.set(key, promise);
    if (gridCache.size > GRID_CACHE_MAX) gridCache.delete(gridCache.keys().next().value);
    return promise;
  }

  function worldX(lon) { return (lon + 180) / 360; }
  function worldY(lat) {
    var s = Math.sin(Math.max(Math.min(lat, 85.05), -85.05) * Math.PI / 180);
    return 0.5 - Math.log((1 + s) / (1 - s)) / (4 * Math.PI);
  }

  // Vzorky vysek ve vyrezu. Zoom dlazdic tak, aby jich bylo nejvys 16.
  function viewSamples(bounds, mapZoom) {
    var minX = worldX(bounds.getWest()), maxX = worldX(bounds.getEast());
    var minY = worldY(bounds.getNorth()), maxY = worldY(bounds.getSouth());
    var z = Math.max(0, Math.min(15, Math.floor(mapZoom)));
    var x0, x1, y0, y1;
    for (;;) {
      var n = Math.pow(2, z);
      x0 = Math.floor(minX * n); x1 = Math.floor(Math.min(maxX, 0.999999) * n);
      y0 = Math.floor(Math.max(minY, 0) * n); y1 = Math.floor(Math.min(maxY, 0.999999) * n);
      if ((x1 - x0 + 1) * (y1 - y0 + 1) <= 16 || z === 0) break;
      z--;
    }
    var jobs = [];
    for (var x = x0; x <= x1; x++) {
      for (var y = y0; y <= y1; y++) jobs.push({ z: z, x: x, y: y });
    }
    return Promise.all(jobs.map(function (j) {
      return loadGrid(j.z, j.x, j.y).then(function (values) { return { job: j, values: values }; });
    })).then(function (tiles) {
      var samples = [];
      tiles.forEach(function (t) {
        var n = Math.pow(2, t.job.z);
        for (var row = 0; row < GRID; row++) {
          var wy = (t.job.y + (row + 0.5) / GRID) / n;
          if (wy < minY || wy > maxY) continue;
          for (var col = 0; col < GRID; col++) {
            var wx = (t.job.x + (col + 0.5) / GRID) / n;
            if (wx < minX || wx > maxX) continue;
            samples.push(t.values[row * GRID + col]);
          }
        }
      });
      return samples;
    });
  }

  // --- basemap.at vraci mimo Rakousko bile dlazdice: ty se zahodi, at je pod nimi videt Sentinel-2 ---

  var TRANSPARENT_PNG = Uint8Array.from(atob("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAAC0lEQVR4nGNgAAIAAAUAAXpeqz8AAAAASUVORK5CYII="), function (c) { return c.charCodeAt(0); }).buffer;

  function isBlankTile(buffer) {
    if (buffer.byteLength > 6000) return Promise.resolve(false);
    return createImageBitmap(new Blob([buffer])).then(function (bitmap) {
      var canvas = document.createElement("canvas");
      canvas.width = 8;
      canvas.height = 8;
      var ctx = canvas.getContext("2d", { willReadFrequently: true });
      ctx.drawImage(bitmap, 0, 0, 8, 8);
      var px = ctx.getImageData(0, 0, 8, 8).data;
      for (var i = 0; i < px.length; i += 4) {
        if (px[i] < 250 || px[i + 1] < 250 || px[i + 2] < 250) return false;
      }
      return true;
    }).catch(function () { return false; });
  }

  var protocolAdded = false;
  function addBasemapProtocol() {
    if (protocolAdded) return;
    protocolAdded = true;
    maplibregl.addProtocol("spotr-at", function (params, abort) {
      var url = params.url.replace(/^spotr-at:\/\//, "https://");
      return fetch(url, { signal: abort.signal }).then(function (r) {
        if (!r.ok) throw new Error("basemap.at " + r.status);
        return r.arrayBuffer();
      }).then(function (buffer) {
        return isBlankTile(buffer).then(function (blank) { return { data: blank ? TRANSPARENT_PNG : buffer }; });
      });
    });
  }

  // --- Napojeni na mapu ---

  function install(map, T, options) {
    options = options || {};
    var base = "standard";
    var styleLayers = [];     // vrstvy mapy, ktere satelit schova (plochy, cary, budovy)
    var firstSymbol = null;
    var ready = false;
    var elevationRange = null;
    var elevationTimer = null;
    var elevationSeq = 0;
    var middleDrag = null;
    var terrainOn = false;
    var isTouch = window.matchMedia && window.matchMedia("(pointer: coarse)").matches;

    try {
      var saved = new URLSearchParams(location.search).get("base") || localStorage.getItem(STORE_KEY);
      if (BASES.indexOf(saved) >= 0) base = saved;
    } catch (e) { /* bez ulozene volby */ }

    addBasemapProtocol();
    map.setMaxPitch(MAX_PITCH);

    // Legenda vysek vlevo dole (jako ElevationLegend v appce).
    var legend = document.createElement("div");
    legend.className = "elev-legend";
    legend.hidden = true;
    var bar = document.createElement("div");
    bar.className = "elev-bar";
    bar.style.background = "linear-gradient(90deg, " + SCALE.map(function (s) { return s[1] + " " + (s[0] * 100) + "%"; }).join(", ") + ")";
    var values = document.createElement("div");
    values.className = "elev-values";
    var credit = document.createElement("a");
    credit.className = "elev-credit";
    credit.href = "https://registry.opendata.aws/terrain-tiles/";
    credit.target = "_blank";
    credit.rel = "noopener";
    credit.textContent = "Terrain Tiles: Mapzen, AWS";
    legend.appendChild(bar);
    legend.appendChild(values);
    legend.appendChild(credit);
    document.body.appendChild(legend);

    function showLegend(range, failed) {
      values.textContent = "";
      legend.classList.toggle("loading", !range && !failed);
      if (failed && !range) {
        values.appendChild(document.createElement("span")).textContent = T.elevationFailed;
        return;
      }
      (range ? legendValues(range) : [0, 0, 0]).forEach(function (v) {
        values.appendChild(document.createElement("span")).textContent = v + " m";
      });
    }

    // Tlacitko podkladu nad zoomem vpravo dole a nabidka vedle nej.
    var menu = document.createElement("div");
    menu.className = "base-menu";
    menu.hidden = true;
    menu.setAttribute("role", "menu");
    var options3d = {};
    BASES.forEach(function (b) {
      var item = document.createElement("button");
      item.type = "button";
      item.className = "base-item base-" + b;
      item.setAttribute("role", "menuitemradio");
      var swatch = document.createElement("span");
      swatch.className = "base-swatch";
      item.appendChild(swatch);
      item.appendChild(document.createElement("span")).textContent = T["base_" + b];
      item.addEventListener("click", function () { setBase(b); closeMenu(); });
      menu.appendChild(item);
      options3d[b] = item;
    });
    var hint = document.createElement("p");
    hint.className = "base-hint";
    menu.appendChild(hint);

    var control = {
      onAdd: function () {
        var box = document.createElement("div");
        box.className = "maplibregl-ctrl maplibregl-ctrl-group base-ctrl";
        var button = document.createElement("button");
        button.type = "button";
        button.className = "base-button";
        button.title = T.baseButton;
        button.setAttribute("aria-label", T.baseButton);
        button.setAttribute("aria-haspopup", "menu");
        button.innerHTML = '<svg viewBox="0 0 24 24" width="22" height="22" aria-hidden="true"><path d="M12 3 2.5 8 12 13l9.5-5z" fill="currentColor"/><path d="M4.2 11.6 2.5 12.5 12 17.5l9.5-5-1.7-.9L12 15.7z" fill="currentColor" opacity=".65"/><path d="M4.2 15.6 2.5 16.5 12 21.5l9.5-5-1.7-.9L12 19.7z" fill="currentColor" opacity=".4"/></svg>';
        button.addEventListener("click", function (e) {
          e.stopPropagation();
          if (menu.hidden) openMenu(); else closeMenu();
        });
        box.appendChild(button);
        box.appendChild(menu);
        control.button = button;
        return box;
      },
      onRemove: function () {}
    };

    function openMenu() {
      menu.hidden = false;
      control.button.setAttribute("aria-expanded", "true");
    }
    function closeMenu() {
      menu.hidden = true;
      if (control.button) control.button.setAttribute("aria-expanded", "false");
    }
    document.addEventListener("click", function (e) { if (!menu.hidden && !menu.contains(e.target)) closeMenu(); });
    document.addEventListener("keydown", function (e) { if (e.key === "Escape") closeMenu(); });

    function updateMenu() {
      BASES.forEach(function (b) {
        options3d[b].classList.toggle("selected", b === base);
        options3d[b].setAttribute("aria-checked", b === base ? "true" : "false");
      });
      hint.textContent = base === "elevation" ? T.elevationFlat : isTouch ? T.hint3dTouch : T.hint3dMouse;
    }

    // --- Vrstvy ---

    function setupLayers() {
      var layers = map.getStyle().layers || [];
      layers.forEach(function (layer) {
        if (!firstSymbol && layer.type === "symbol") firstSymbol = layer.id;
        if (layer.type !== "symbol") styleLayers.push(layer.id);
      });
      map.addSource("sat-world", {
        type: "raster",
        tiles: ["https://tiles.maps.eox.at/wmts/1.0.0/s2cloudless-2024_3857/default/g/{z}/{y}/{x}.jpg"],
        tileSize: 256,
        maxzoom: 14,
        attribution: '<a href="https://cloudless.eox.at" target="_blank" rel="noopener">EOxCloudless by EOX IT Services GmbH (Contains modified Copernicus Sentinel data 2024)</a>'
      });
      map.addSource("sat-at", {
        type: "raster",
        tiles: ["spotr-at://mapsneu.wien.gv.at/basemap/bmaporthofoto30cm/normal/google3857/{z}/{y}/{x}.jpeg"],
        tileSize: 256,
        minzoom: 8,
        maxzoom: 19,
        bounds: AT_BOUNDS,
        attribution: '<a href="https://basemap.at" target="_blank" rel="noopener">basemap.at</a> (CC BY 4.0)'
      });
      map.addSource("sat-cz", {
        type: "raster",
        tiles: ["https://ags.cuzk.gov.cz/arcgis1/rest/services/ORTOFOTO_WM/MapServer/tile/{z}/{y}/{x}"],
        tileSize: 256,
        minzoom: 7,
        maxzoom: 20,
        bounds: CZ_BOUNDS,
        attribution: '<a href="https://cuzk.gov.cz" target="_blank" rel="noopener">Ortofoto © ČÚZK</a> (CC BY 4.0)'
      });
      var dem = { type: "raster-dem", tiles: DEM_TILES, tileSize: 256, maxzoom: 15, encoding: "terrarium", attribution: DEM_ATTRIBUTION };
      map.addSource("dem", dem);
      map.addSource("dem-3d", Object.assign({}, dem));
      ["sat-world", "sat-at", "sat-cz"].forEach(function (id) {
        map.addLayer({ id: id, type: "raster", source: id, layout: { visibility: "none" }, paint: { "raster-fade-duration": 150 } }, firstSymbol || undefined);
      });
      map.addLayer({
        id: "elevation",
        type: "color-relief",
        source: "dem",
        layout: { visibility: "none" },
        paint: { "color-relief-opacity": ELEVATION_OPACITY, "color-relief-color": colorExpression({ low: 0, high: 1000 }) }
      }, firstSymbol || undefined);
      ready = true;
      applyBase();
    }

    // Chybejici dlazdice snimku mimo Cesko a Rakousko (404) nejsou chyba, pod nimi je Sentinel-2.
    map.on("error", function (e) {
      if (e && e.sourceId && /^(sat-|dem)/.test(e.sourceId)) return;
      if (e && e.error && window.console) console.error(e.error);
    });

    function setVisible(id, on) {
      if (map.getLayer(id)) map.setLayoutProperty(id, "visibility", on ? "visible" : "none");
    }

    function applyBase() {
      updateMenu();
      document.body.dataset.base = base;
      if (!ready) return;
      var satellite = base === "satellite";
      styleLayers.forEach(function (id) { setVisible(id, !satellite); });
      ["sat-world", "sat-at", "sat-cz"].forEach(function (id) { setVisible(id, satellite); });
      setVisible("elevation", base === "elevation");
      if (base === "elevation") {
        if (map.getPitch() > 0) map.jumpTo({ pitch: 0 });
        map.setMaxPitch(0);
        legend.hidden = false;
        showLegend(elevationRange, false);
        scheduleElevation(0);
      } else {
        map.setMaxPitch(MAX_PITCH);
        legend.hidden = true;
      }
      updateTerrain();
    }

    function setBase(b) {
      if (BASES.indexOf(b) < 0 || b === base) return;
      base = b;
      try { localStorage.setItem(STORE_KEY, b); } catch (e) { /* jen se nezapamatuje */ }
      applyBase();
    }

    // --- Rozsah barev vysek ---

    function scheduleElevation(delay) {
      if (base !== "elevation" || !ready) return;
      clearTimeout(elevationTimer);
      elevationTimer = setTimeout(updateElevation, delay === undefined ? SETTLE_DELAY : delay);
    }

    function updateElevation() {
      var seq = ++elevationSeq;
      viewSamples(map.getBounds(), map.getZoom()).then(function (samples) {
        if (seq !== elevationSeq || base !== "elevation") return;
        var view = rangeOf(samples);
        if (!view) return;
        var next = recolor(elevationRange, view);
        if (!next) return;
        elevationRange = next;
        map.setPaintProperty("elevation", "color-relief-color", colorExpression(next));
        showLegend(next, false);
      }).catch(function () {
        if (seq === elevationSeq) showLegend(elevationRange, true);
      });
    }

    map.on("moveend", function () { scheduleElevation(); });

    // --- 3D ---

    // Teren jen kdyz je mapa sklopena (na ploche mape neni videt a stoji data navic).
    function updateTerrain() {
      if (!ready) return;
      var want = base !== "elevation" && map.getPitch() > 0.5;
      if (want === terrainOn) return;
      terrainOn = want;
      map.setTerrain(want ? { source: "dem-3d", exaggeration: TERRAIN_EXAGGERATION } : null);
    }

    function updateCompass() {
      var flat = map.getPitch() < 0.5 && Math.abs(map.getBearing()) < 0.5;
      document.body.classList.toggle("map-flat", flat);
    }

    map.on("pitch", updateTerrain);
    map.on("pitch", updateCompass);
    map.on("rotate", updateCompass);

    // Skoro plocha mapa se po pusteni dosklopi na plochou.
    function snapFlat() {
      if (middleDrag || map.isMoving()) return;
      var pitch = map.getPitch();
      if (pitch > 0 && pitch < FLAT_SNAP) map.easeTo({ pitch: 0, duration: 200 });
    }
    map.on("moveend", snapFlat);

    // Tazeni se stisknutym koleckem mysi: do stran otaci, nahoru a dolu sklapi.
    var container = map.getCanvasContainer();
    container.addEventListener("mousedown", function (e) {
      if (e.button !== 1) return;
      e.preventDefault();
      closeMenu();
      map.stop();
      middleDrag = { x: e.clientX, y: e.clientY, bearing: map.getBearing(), pitch: map.getPitch() };
      document.body.classList.add("map-tilting");
    });
    container.addEventListener("auxclick", function (e) { if (e.button === 1) e.preventDefault(); });
    window.addEventListener("mousemove", function (e) {
      if (!middleDrag) return;
      e.preventDefault();
      var dx = e.clientX - middleDrag.x;
      var dy = e.clientY - middleDrag.y;
      map.jumpTo({
        bearing: middleDrag.bearing + dx * 0.4,
        pitch: Math.max(0, Math.min(map.getMaxPitch(), middleDrag.pitch - dy * 0.4))
      });
    });
    window.addEventListener("mouseup", function (e) {
      if (!middleDrag || e.button !== 1) return;
      middleDrag = null;
      document.body.classList.remove("map-tilting");
      snapFlat();
    });

    if (map.loaded() || map.isStyleLoaded()) setupLayers();
    else map.once("load", setupLayers);
    updateMenu();
    updateCompass();
    document.body.dataset.base = base;

    return {
      control: control,
      base: function () { return base; },
      setBase: setBase
    };
  }

  window.SpotrBase = {
    install: install,
    _test: { rangeOf: rangeOf, recolor: recolor, colorExpression: colorExpression, terrarium: terrarium, legendValues: legendValues }
  };
})();
