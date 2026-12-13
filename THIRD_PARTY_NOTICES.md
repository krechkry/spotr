# Third-party notices

The iPhone app has no external code libraries. The web map (`web/map.html`) uses MapLibre GL JS. A few third-party assets and data sources are used under their own licences.

## Elevation map data

- Source: Terrain Tiles by Mapzen (a Linux Foundation project), hosted on AWS Open Data (Registry of Open Data on AWS, `elevation-tiles-prod`). Tiles are downloaded only while the Elevation map is on.
- The tiles combine public elevation data sets (for example SRTM, GMTED, ETOPO1, NED, EU-DEM and others). Attribution as required by the data providers: https://github.com/tilezen/joerd/blob/master/docs/attribution.md
- Shown in the app under the map switcher > Elevation > data sources.

## Web map: MapLibre GL JS

- Files: `web/vendor/maplibre-gl-5.24.1/` (`maplibre-gl.js`, `maplibre-gl.css`), used unchanged, served from the Spotr site (no CDN).
- Source: https://github.com/maplibre/maplibre-gl-js, version 5.24.1 from npm.
- Licence: 3-Clause BSD, full text in `web/vendor/maplibre-gl-5.24.1/LICENSE.txt`.

## Web map: base map (OpenFreeMap, OpenMapTiles, OpenStreetMap)

- The base map of the web map is loaded from OpenFreeMap (https://openfreemap.org, style "Liberty"), free and without API keys.
- Map data © OpenStreetMap contributors, Open Database License (ODbL): https://www.openstreetmap.org/copyright. Vector tile schema © OpenMapTiles.
- Shown on the map in the attribution (i) in the bottom left corner.

## OpenStreetMap data (skateparks and pumptracks)

- When adding a spot of the skatepark, pumptrack or bikepark type, Spotr may ask OpenStreetMap (Overpass API) for the name, surface, lighting and opening hours at the pin.
- Data © OpenStreetMap contributors, available under the Open Database License (ODbL): https://www.openstreetmap.org/copyright
- Shown in the app as "© OpenStreetMap contributors" next to data taken from OpenStreetMap.

## Moderator handshake icon

- File: `Spotr/Assets.xcassets/Moderator/mod-handshake.imageset/mod-handshake.svg`
- Source: Microsoft Fluent Emoji, "Handshake" (Flat), https://github.com/microsoft/fluentui-emoji (`assets/Handshake/Flat/handshake_flat.svg`)
- Licence: MIT, used unchanged. Shown in the app under Menu > About Spotr > Open source licences.

```
MIT License

Copyright (c) Microsoft Corporation.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE
```
