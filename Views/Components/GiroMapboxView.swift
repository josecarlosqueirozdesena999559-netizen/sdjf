import SwiftUI
import WebKit
import CoreLocation

// MARK: - Centralized Mapbox Configuration
enum GiroMapboxConfig {
    static var accessToken: String {
        let raw = (Bundle.main.object(forInfoDictionaryKey: "MAPBOX_ACCESS_TOKEN") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return raw.contains("$(") ? "" : raw
    }
    static let styleURL = "mapbox://styles/mapbox/navigation-night-v1"
    static let defaultCoordinate = CLLocationCoordinate2D(latitude: -6.0462, longitude: -38.4586)
}

// MARK: - Native SwiftUI Mapbox 3D View (Shared ProcessPool + Instant Load + Route Arrows)
struct GiroMapboxView: UIViewRepresentable {
    var coordinate: CLLocationCoordinate2D?
    var destinationCoordinate: CLLocationCoordinate2D? = nil
    var destinationQuery: String? = nil
    var interactive: Bool = false
    var showOriginMarker: Bool = true
    var animateInitialZoom: Bool = true
    var isSearching: Bool = false
    var followDriver: Bool = false

    private static let sharedProcessPool = WKProcessPool()

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.processPool = Self.sharedProcessPool
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 8/255, green: 10/255, blue: 8/255, alpha: 1)
        webView.scrollView.isScrollEnabled = false
        webView.isUserInteractionEnabled = interactive
        webView.allowsLinkPreview = false
        webView.navigationDelegate = context.coordinator

        let initial = coordinate ?? GiroMapboxConfig.defaultCoordinate
        context.coordinator.lastCoordinate = initial
        context.coordinator.lastSearching = isSearching
        context.coordinator.lastFollowDriver = followDriver
        context.coordinator.lastDestinationCoordinate = destinationCoordinate
        context.coordinator.lastDestinationQuery = destinationQuery

        let apiBase = GiroBackendService.shared.baseURL?.absoluteString ?? ""
        webView.loadHTMLString(
            Self.buildHTML(
                lat: initial.latitude,
                lng: initial.longitude,
                interactive: interactive,
                showOriginMarker: showOriginMarker,
                animateInitialZoom: animateInitialZoom,
                followDriver: followDriver,
                apiBaseUrl: apiBase
            ),
            baseURL: URL(string: "https://api.mapbox.com")
        )
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        context.coordinator.pendingCoordinate = coordinate
        context.coordinator.pendingSearching = isSearching
        context.coordinator.pendingFollowDriver = followDriver
        context.coordinator.pendingDestinationCoordinate = destinationCoordinate
        context.coordinator.pendingDestinationQuery = destinationQuery

        guard context.coordinator.didFinishNavigation else { return }
        context.coordinator.flushUpdates(to: webView)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var didFinishNavigation = false
        var lastCoordinate: CLLocationCoordinate2D?
        var lastDestinationCoordinate: CLLocationCoordinate2D?
        var lastDestinationQuery: String?
        var lastSearching: Bool = false
        var lastFollowDriver: Bool = false

        var pendingCoordinate: CLLocationCoordinate2D?
        var pendingDestinationCoordinate: CLLocationCoordinate2D?
        var pendingDestinationQuery: String?
        var pendingSearching: Bool = false
        var pendingFollowDriver: Bool = false

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            didFinishNavigation = true
            flushUpdates(to: webView, force: true)
        }

        func flushUpdates(to webView: WKWebView, force: Bool = false) {
            if force || lastFollowDriver != pendingFollowDriver {
                lastFollowDriver = pendingFollowDriver
                let followVal = pendingFollowDriver ? "true" : "false"
                let jsFollow = "window.__giroPendingFollowDriver = \(followVal); window.giroSetFollowDriver && window.giroSetFollowDriver(\(followVal));"
                webView.evaluateJavaScript(jsFollow, completionHandler: nil)
            }

            if force || lastSearching != pendingSearching {
                lastSearching = pendingSearching
                let val = pendingSearching ? "true" : "false"
                let jsSearch = "window.__giroPendingSearching = \(val); window.giroSetSearching && window.giroSetSearching(\(val));"
                webView.evaluateJavaScript(jsSearch, completionHandler: nil)
            }

            if let target = pendingCoordinate {
                let moved: Bool
                if force {
                    moved = true
                } else if let last = lastCoordinate {
                    moved = abs(last.latitude - target.latitude) >= 0.000035 ||
                            abs(last.longitude - target.longitude) >= 0.000035
                } else {
                    moved = true
                }
                if moved {
                    lastCoordinate = target
                    let js = "window.__giroPendingCenter = [\(target.longitude), \(target.latitude)]; window.giroFlyTo && window.giroFlyTo(\(target.longitude), \(target.latitude));"
                    webView.evaluateJavaScript(js, completionHandler: nil)
                }
            }

            let destChanged = force || !GiroMapboxView.coordsEqual(lastDestinationCoordinate, pendingDestinationCoordinate)
            let cleanQuery = pendingDestinationQuery?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let lastQuery = lastDestinationQuery?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let queryChanged = force || (cleanQuery != lastQuery)

            if destChanged || queryChanged {
                lastDestinationCoordinate = pendingDestinationCoordinate
                lastDestinationQuery = cleanQuery

                if let dest = pendingDestinationCoordinate {
                    let js = "window.__giroPendingDest = [\(dest.longitude), \(dest.latitude)]; window.__giroPendingQuery = null; window.giroSetRoute && window.giroSetRoute(\(dest.longitude), \(dest.latitude));"
                    webView.evaluateJavaScript(js, completionHandler: nil)
                } else if !cleanQuery.isEmpty, let escaped = GiroMapboxView.jsonStringLiteral(cleanQuery) {
                    let js = "window.__giroPendingQuery = \(escaped); window.__giroPendingDest = null; window.giroSetRouteByQuery && window.giroSetRouteByQuery(\(escaped));"
                    webView.evaluateJavaScript(js, completionHandler: nil)
                } else if !force {
                    let js = "window.__giroPendingDest = null; window.__giroPendingQuery = null; window.giroClearRoute && window.giroClearRoute();"
                    webView.evaluateJavaScript(js, completionHandler: nil)
                }
            }
        }
    }

    static func coordsEqual(_ lhs: CLLocationCoordinate2D?, _ rhs: CLLocationCoordinate2D?) -> Bool {
        switch (lhs, rhs) {
        case (nil, nil):
            return true
        case let (a?, b?):
            return abs(a.latitude - b.latitude) < 0.0001 && abs(a.longitude - b.longitude) < 0.0001
        default:
            return false
        }
    }

    static func jsonStringLiteral(_ value: String) -> String? {
        guard let data = try? JSONSerialization.data(withJSONObject: [value]),
              let raw = String(data: data, encoding: .utf8),
              raw.count >= 2 else {
            return nil
        }
        return String(raw.dropFirst().dropLast())
    }

    private static func buildHTML(
        lat: Double,
        lng: Double,
        interactive: Bool,
        showOriginMarker: Bool,
        animateInitialZoom: Bool,
        followDriver: Bool,
        apiBaseUrl: String
    ) -> String {
        let token = GiroMapboxConfig.accessToken
        let style = GiroMapboxConfig.styleURL
        let interactiveFlag = interactive ? "true" : "false"
        let showPinFlag = showOriginMarker ? "true" : "false"
        // Start close to street level and animate into deep 3D perspective when map loads
        let startZoom = animateInitialZoom ? "16.6" : "16.4"
        let startPitch = animateInitialZoom ? "48" : "58"
        let startBearing = animateInitialZoom ? "-10" : "-16"
        let animateFlag = animateInitialZoom ? "true" : "false"
        let followFlag = followDriver ? "true" : "false"
        let safeApiBase = apiBaseUrl.trimmingCharacters(in: CharacterSet(charactersIn: "/"))

        return """
        <!DOCTYPE html>
        <html lang="pt-BR">
        <head>
          <meta charset="utf-8">
          <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no">
          <link href="https://api.mapbox.com/mapbox-gl-js/v3.7.0/mapbox-gl.css" rel="stylesheet">
          <style>
            html, body, #map {
              margin: 0;
              padding: 0;
              width: 100%;
              height: 100%;
              background: #080A08;
              overflow: hidden;
            }
            .mapboxgl-ctrl-logo, .mapboxgl-ctrl-attrib { opacity: 0.35; }
            .giro-origin-wrap {
              position: relative;
              width: 34px;
              height: 34px;
              display: flex;
              align-items: center;
              justify-content: center;
            }
            .giro-origin-pulse {
              position: absolute;
              width: 20px;
              height: 20px;
              border-radius: 50%;
              background: rgba(168, 242, 42, 0.42);
              animation: pulse 2s ease-out infinite;
            }
            @keyframes pulse {
              0% { transform: scale(0.8); opacity: 0.95; }
              100% { transform: scale(2.8); opacity: 0; }
            }
            .giro-origin-dot {
              position: relative;
              width: 16px;
              height: 16px;
              border-radius: 50%;
              background: #A8F22A;
              border: 3px solid #FFFFFF;
              box-shadow: 0 3px 10px rgba(0,0,0,0.75);
            }
            .uber-radar-wrap {
              position: relative;
              width: 220px;
              height: 220px;
              display: flex;
              align-items: center;
              justify-content: center;
              pointer-events: none;
            }
            .uber-radar-ring {
              position: absolute;
              width: 32px;
              height: 32px;
              border-radius: 50%;
              border: 2px solid rgba(168, 242, 42, 0.78);
              background: rgba(168, 242, 42, 0.14);
              animation: radarWave 2.1s cubic-bezier(0.16, 1, 0.3, 1) infinite;
            }
            .uber-radar-ring:nth-child(2) { animation-delay: 0.7s; }
            .uber-radar-ring:nth-child(3) { animation-delay: 1.4s; }
            @keyframes radarWave {
              0% { width: 32px; height: 32px; opacity: 0.92; }
              100% { width: 220px; height: 220px; opacity: 0; }
            }
          </style>
        </head>
        <body>
          <div id="map"></div>
          <script src="https://api.mapbox.com/mapbox-gl-js/v3.7.0/mapbox-gl.js"></script>
          <script>
            (async function bootGiroMap() {
              let token = "\(token)";
              const apiBase = "\(safeApiBase)";

              if (!token && apiBase) {
                try {
                  const res = await fetch(apiBase + "/api/config/public");
                  if (res.ok) {
                    const cfg = await res.json();
                    if (cfg && cfg.mapboxToken) token = cfg.mapboxToken;
                  }
                } catch {}
              }

              if (!token || typeof mapboxgl === "undefined") return;
              mapboxgl.accessToken = token;

              let currentCenter = window.__giroPendingCenter || [\(lng), \(lat)];
              let currentHeading = -16;
              let followDriverMode = typeof window.__giroPendingFollowDriver === "boolean" ? window.__giroPendingFollowDriver : \(followFlag);
              let mapLoaded = false;
              let pendingCenter = window.__giroPendingCenter || null;
              let pendingSearching = typeof window.__giroPendingSearching === "boolean" ? window.__giroPendingSearching : null;
              let pendingDestCoords = window.__giroPendingDest || null;
              let pendingQuery = window.__giroPendingQuery || null;
              let originMarker = null;
              let destMarker = null;
              let radarMarker = null;
              let searchZoomTimer = null;
              let zoomWide = false;
              let routeAnimFrame = null;
              let activeRouteMetrics = null;
              let queryDebounceTimer = null;

              const map = new mapboxgl.Map({
                container: "map",
                style: "\(style)",
                center: currentCenter,
                zoom: \(startZoom),
                pitch: \(startPitch),
                bearing: \(startBearing),
                interactive: \(interactiveFlag),
                antialias: false,
                fadeDuration: 120,
                maxTileCacheSize: 40
              });

              if (\(showPinFlag)) {
                const originEl = document.createElement("div");
                originEl.className = "giro-origin-wrap";
                originEl.innerHTML = '<span class="giro-origin-pulse"></span><span class="giro-origin-dot"></span>';
                originMarker = new mapboxgl.Marker({ element: originEl, anchor: "center" })
                  .setLngLat(currentCenter)
                  .addTo(map);
              }

              function registerRouteArrowIcon() {
                if (map.hasImage("giro-route-arrow")) return;
                const size = 64;
                const canvas = document.createElement("canvas");
                canvas.width = size;
                canvas.height = size;
                const ctx = canvas.getContext("2d");

                ctx.beginPath();
                ctx.moveTo(32, 10);
                ctx.lineTo(50, 48);
                ctx.lineTo(32, 39);
                ctx.lineTo(14, 48);
                ctx.closePath();

                ctx.lineJoin = "round";
                ctx.strokeStyle = "#080A08";
                ctx.lineWidth = 7;
                ctx.stroke();

                ctx.fillStyle = "#FFFFFF";
                ctx.fill();

                const imgData = ctx.getImageData(0, 0, size, size);
                map.addImage("giro-route-arrow", imgData, { pixelRatio: 2 });
              }

              function haversineKm(a, b) {
                const R = 6371;
                const toRad = d => (d * Math.PI) / 180;
                const dLat = toRad(b[1] - a[1]);
                const dLng = toRad(b[0] - a[0]);
                const s = Math.sin(dLat / 2) ** 2 +
                  Math.cos(toRad(a[1])) * Math.cos(toRad(b[1])) * Math.sin(dLng / 2) ** 2;
                return R * 2 * Math.atan2(Math.sqrt(s), Math.sqrt(1 - s));
              }

              function compassBearing(a, b) {
                const toRad = d => (d * Math.PI) / 180;
                const dLng = toRad(b[0] - a[0]);
                const y = Math.sin(dLng) * Math.cos(toRad(b[1]));
                const x = Math.cos(toRad(a[1])) * Math.sin(toRad(b[1])) -
                  Math.sin(toRad(a[1])) * Math.cos(toRad(b[1])) * Math.cos(dLng);
                return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
              }

              function buildRouteMetrics(coords) {
                const segments = [];
                let total = 0;
                for (let i = 0; i < coords.length - 1; i++) {
                  const a = coords[i];
                  const b = coords[i + 1];
                  const len = haversineKm(a, b);
                  if (len <= 0) continue;
                  segments.push({ a, b, start: total, end: total + len, len, bearing: compassBearing(a, b) });
                  total += len;
                }
                return { segments, total };
              }

              function sampleRouteAt(metrics, fraction) {
                const target = Math.max(0, Math.min(1, fraction)) * metrics.total;
                for (let i = 0; i < metrics.segments.length; i++) {
                  const seg = metrics.segments[i];
                  if (target <= seg.end || i === metrics.segments.length - 1) {
                    const t = seg.len > 0 ? Math.max(0, Math.min(1, (target - seg.start) / seg.len)) : 0;
                    return {
                      coord: [
                        seg.a[0] + (seg.b[0] - seg.a[0]) * t,
                        seg.a[1] + (seg.b[1] - seg.a[1]) * t
                      ],
                      bearing: seg.bearing
                    };
                  }
                }
                return null;
              }

              function stopRouteArrowAnimation() {
                if (routeAnimFrame) {
                  cancelAnimationFrame(routeAnimFrame);
                  routeAnimFrame = null;
                }
                activeRouteMetrics = null;
                if (mapLoaded && map.getSource("giro-route-arrows")) {
                  map.getSource("giro-route-arrows").setData({ type: "FeatureCollection", features: [] });
                }
              }

              function startRouteArrowAnimation(coords) {
                stopRouteArrowAnimation();
                if (!coords || coords.length < 2) return;
                activeRouteMetrics = buildRouteMetrics(coords);
                if (!activeRouteMetrics.total || !activeRouteMetrics.segments.length) return;

                const dist = activeRouteMetrics.total;
                const arrowCount = dist > 6 ? 10 : Math.max(6, Math.min(12, Math.round(dist * 7)));
                const cycleMs = Math.min(7200, Math.max(2600, Math.round(dist * 1700)));
                let startTime = null;

                function tick(now) {
                  if (!activeRouteMetrics || !mapLoaded) return;
                  if (!startTime) startTime = now;
                  const progress = ((now - startTime) % cycleMs) / cycleMs;

                  const features = [];
                  for (let i = 0; i < arrowCount; i++) {
                    const f = (progress + i / arrowCount) % 1;
                    const edgeFade = Math.min(1, f * 10, (1 - f) * 10);
                    const sample = sampleRouteAt(activeRouteMetrics, f);
                    if (sample) {
                      features.push({
                        type: "Feature",
                        geometry: { type: "Point", coordinates: sample.coord },
                        properties: { bearing: sample.bearing, opacity: Number((edgeFade * 0.96).toFixed(2)) }
                      });
                    }
                  }
                  const src = map.getSource("giro-route-arrows");
                  if (src) src.setData({ type: "FeatureCollection", features });
                  routeAnimFrame = requestAnimationFrame(tick);
                }
                routeAnimFrame = requestAnimationFrame(tick);
              }

              async function fetchRouteCoords(origin, dest) {
                for (const profile of ["cycling", "driving"]) {
                  try {
                    const url = "https://api.mapbox.com/directions/v5/mapbox/" + profile + "/" +
                      origin[0] + "," + origin[1] + ";" + dest[0] + "," + dest[1] +
                      "?geometries=geojson&overview=full&access_token=" + encodeURIComponent(token);
                    const res = await fetch(url);
                    if (!res.ok) continue;
                    const data = await res.json();
                    const coords = data.routes && data.routes[0] && data.routes[0].geometry && data.routes[0].geometry.coordinates;
                    if (coords && coords.length >= 2) return [origin, ...coords, dest];
                  } catch {}
                }
                return [origin, dest];
              }

              async function drawRouteTo(destCoords) {
                if (!mapLoaded) {
                  pendingDestCoords = destCoords;
                  return;
                }
                if (destMarker) destMarker.remove();
                const dEl = document.createElement("div");
                dEl.innerHTML = '<svg width="28" height="36" viewBox="0 0 28 36" fill="none"><line x1="14" y1="22" x2="14" y2="34" stroke="#FFFFFF" stroke-width="2.6" stroke-linecap="round"/><circle cx="14" cy="13" r="10" fill="#080A08" stroke="#FFFFFF" stroke-width="2.6"/><rect x="10.5" y="9.5" width="7" height="7" rx="1.5" fill="#A8F22A"/></svg>';
                destMarker = new mapboxgl.Marker({ element: dEl, anchor: "bottom" })
                  .setLngLat(destCoords)
                  .addTo(map);

                const fullCoords = await fetchRouteCoords(currentCenter, destCoords);
                const routeSrc = map.getSource("giro-route");
                if (routeSrc) {
                  routeSrc.setData({
                    type: "Feature",
                    geometry: { type: "LineString", coordinates: fullCoords }
                  });
                }
                startRouteArrowAnimation(fullCoords);

                if (followDriverMode) {
                  if (fullCoords.length >= 2 && haversineKm(fullCoords[0], fullCoords[1]) > 0.002) {
                    currentHeading = compassBearing(fullCoords[0], fullCoords[1]);
                  }
                  map.easeTo({
                    center: currentCenter,
                    zoom: 18.3,
                    pitch: 66,
                    bearing: currentHeading,
                    padding: { top: 210, bottom: 260, left: 20, right: 20 },
                    duration: 950,
                    essential: true
                  });
                } else {
                  const bounds = new mapboxgl.LngLatBounds();
                  fullCoords.forEach(c => bounds.extend(c));
                  map.fitBounds(bounds, {
                    padding: { top: 80, bottom: 260, left: 44, right: 44 },
                    maxZoom: 17.2,
                    pitch: 58,
                    bearing: -14,
                    duration: 800
                  });
                }
              }

              function moveCameraFast(target) {
                const distKm = haversineKm(currentCenter, target);
                if (distKm > 0.003 && distKm < 5) {
                  currentHeading = compassBearing(currentCenter, target);
                }
                currentCenter = target;
                if (originMarker) originMarker.setLngLat(currentCenter);
                if (radarMarker) radarMarker.setLngLat(currentCenter);
                if (destMarker && !followDriverMode) return;

                const targetZoom = followDriverMode ? (destMarker ? 18.3 : 17.9) : 17.4;
                const targetPitch = followDriverMode ? 66 : 60;
                const targetPadding = (followDriverMode && destMarker)
                  ? { top: 210, bottom: 260, left: 20, right: 20 }
                  : { top: 60, bottom: 160, left: 16, right: 16 };

                if (distKm > 1.5) {
                  map.jumpTo({
                    center: currentCenter,
                    zoom: targetZoom,
                    pitch: targetPitch,
                    bearing: currentHeading,
                    padding: targetPadding
                  });
                } else {
                  map.easeTo({
                    center: currentCenter,
                    zoom: targetZoom,
                    pitch: targetPitch,
                    bearing: currentHeading,
                    padding: targetPadding,
                    duration: 720,
                    essential: true
                  });
                }
              }

              window.giroSetFollowDriver = function(active) {
                followDriverMode = !!active;
                if (!mapLoaded) return;
                if (followDriverMode) {
                  map.easeTo({
                    center: currentCenter,
                    zoom: destMarker ? 18.3 : 17.9,
                    pitch: 66,
                    bearing: currentHeading,
                    padding: destMarker ? { top: 210, bottom: 260, left: 20, right: 20 } : { top: 60, bottom: 160, left: 16, right: 16 },
                    duration: 850,
                    essential: true
                  });
                }
              };

              window.giroClearRoute = function() {
                pendingDestCoords = null;
                if (queryDebounceTimer) {
                  clearTimeout(queryDebounceTimer);
                  queryDebounceTimer = null;
                }
                stopRouteArrowAnimation();
                if (destMarker) {
                  destMarker.remove();
                  destMarker = null;
                }
                if (mapLoaded && map.getSource("giro-route")) {
                  map.getSource("giro-route").setData({ type: "FeatureCollection", features: [] });
                }
              };

              window.giroSetRoute = function(destLng, destLat) {
                drawRouteTo([destLng, destLat]);
              };

              window.giroSetRouteByQuery = function(query) {
                if (queryDebounceTimer) clearTimeout(queryDebounceTimer);
                queryDebounceTimer = setTimeout(async () => {
                  try {
                    const localQuery = /pereiro/i.test(query) ? query : query + ", Pereiro, Cear?";
                    const url = "https://api.mapbox.com/geocoding/v5/mapbox.places/" +
                      encodeURIComponent(localQuery) +
                      ".json?access_token=" + encodeURIComponent(token) +
                      "&country=BR&language=pt-BR&limit=1&proximity=-38.4586,-6.0462";
                    const res = await fetch(url);
                    if (!res.ok) return;
                    const data = await res.json();
                    const center = data.features && data.features[0] && data.features[0].center;
                    if (center && center.length === 2) {
                      drawRouteTo(center);
                    }
                  } catch {}
                }, 420);
              };

              window.giroFlyTo = function(newLng, newLat) {
                const next = [newLng, newLat];
                if (!mapLoaded) {
                  pendingCenter = next;
                  return;
                }
                moveCameraFast(next);
              };

              window.giroSetSearching = function(active) {
                if (!mapLoaded) {
                  pendingSearching = active;
                  return;
                }
                if (searchZoomTimer) {
                  clearInterval(searchZoomTimer);
                  searchZoomTimer = null;
                }
                if (radarMarker) {
                  radarMarker.remove();
                  radarMarker = null;
                }
                if (!active) {
                  map.easeTo({ center: currentCenter, zoom: 16.2, pitch: 54, bearing: -16, duration: 550 });
                  return;
                }
                const radarEl = document.createElement("div");
                radarEl.className = "uber-radar-wrap";
                radarEl.innerHTML = '<span class="uber-radar-ring"></span><span class="uber-radar-ring"></span><span class="uber-radar-ring"></span>';
                radarMarker = new mapboxgl.Marker({ element: radarEl, anchor: "center" })
                  .setLngLat(currentCenter)
                  .addTo(map);

                zoomWide = true;
                map.easeTo({ center: currentCenter, zoom: 14.9, pitch: 50, bearing: -8, duration: 700 });
                searchZoomTimer = setInterval(() => {
                  zoomWide = !zoomWide;
                  map.easeTo({
                    center: currentCenter,
                    zoom: zoomWide ? 14.9 : 16.3,
                    pitch: zoomWide ? 48 : 56,
                    bearing: zoomWide ? -22 : 8,
                    duration: 1200
                  });
                }, 1350);
              };

              map.on("load", () => {
                mapLoaded = true;
                const layers = map.getStyle().layers || [];
                const labelLayerId = layers.find(l => l.type === "symbol" && l.layout && l.layout["text-field"])?.id;
                if (!map.getLayer("giro-3d-buildings")) {
                  map.addLayer({
                    id: "giro-3d-buildings",
                    source: "composite",
                    "source-layer": "building",
                    filter: ["==", "extrude", "true"],
                    type: "fill-extrusion",
                    minzoom: 12,
                    paint: {
                      "fill-extrusion-color": "#243042",
                      "fill-extrusion-height": ["interpolate", ["linear"], ["zoom"], 12.5, 0, 14.8, ["get", "height"]],
                      "fill-extrusion-base": ["interpolate", ["linear"], ["zoom"], 12.5, 0, 14.8, ["get", "min_height"]],
                      "fill-extrusion-opacity": 0.90
                    }
                  }, labelLayerId);
                }

                map.addSource("giro-route", {
                  type: "geojson",
                  data: { type: "FeatureCollection", features: [] }
                });
                map.addLayer({
                  id: "giro-route-glow",
                  type: "line",
                  source: "giro-route",
                  layout: { "line-join": "round", "line-cap": "round" },
                  paint: { "line-color": "#A8F22A", "line-width": 13, "line-opacity": 0.24, "line-blur": 5 }
                });
                map.addLayer({
                  id: "giro-route-line",
                  type: "line",
                  source: "giro-route",
                  layout: { "line-join": "round", "line-cap": "round" },
                  paint: { "line-color": "#A8F22A", "line-width": 5, "line-opacity": 0.88 }
                });

                registerRouteArrowIcon();
                map.addSource("giro-route-arrows", {
                  type: "geojson",
                  data: { type: "FeatureCollection", features: [] }
                });
                map.addLayer({
                  id: "giro-route-arrows-layer",
                  type: "symbol",
                  source: "giro-route-arrows",
                  layout: {
                    "icon-image": "giro-route-arrow",
                    "icon-size": ["interpolate", ["linear"], ["zoom"], 10, 0.46, 13, 0.62, 16, 0.82],
                    "icon-rotate": ["get", "bearing"],
                    "icon-rotation-alignment": "map",
                    "icon-pitch-alignment": "map",
                    "icon-allow-overlap": true,
                    "icon-ignore-placement": true
                  },
                  paint: { "icon-opacity": ["get", "opacity"] }
                });

                if (pendingCenter) {
                  const c = pendingCenter;
                  pendingCenter = null;
                  moveCameraFast(c);
                } else if (\(animateFlag)) {
                  map.easeTo({
                    center: currentCenter,
                    zoom: followDriverMode ? 17.9 : 17.4,
                    pitch: followDriverMode ? 66 : 60,
                    bearing: currentHeading,
                    duration: 850,
                    essential: true
                  });
                }

                if (pendingDestCoords) {
                  const target = pendingDestCoords;
                  pendingDestCoords = null;
                  drawRouteTo(target);
                } else if (pendingQuery) {
                  const q = pendingQuery;
                  pendingQuery = null;
                  window.giroSetRouteByQuery(q);
                }
                if (pendingSearching !== null) {
                  const s = pendingSearching;
                  pendingSearching = null;
                  window.giroSetSearching(s);
                }
              });
            })();
          </script>
        </body>
        </html>
        """
    }
}
