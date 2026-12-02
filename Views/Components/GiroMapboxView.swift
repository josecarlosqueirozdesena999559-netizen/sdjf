import SwiftUI
import WebKit
import CoreLocation

// MARK: - Centralized Mapbox Configuration (Injected via Info.plist / Codemagic env or backend later)
enum GiroMapboxConfig {
    static var accessToken: String {
        (Bundle.main.object(forInfoDictionaryKey: "MAPBOX_ACCESS_TOKEN") as? String ?? "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
    static let styleURL = "mapbox://styles/mapbox/navigation-night-v1"
    static let defaultCoordinate = CLLocationCoordinate2D(latitude: -23.5614, longitude: -46.6559)
}

// MARK: - Native SwiftUI Mapbox 3D View
struct GiroMapboxView: UIViewRepresentable {
    var coordinate: CLLocationCoordinate2D?
    var interactive: Bool = false
    var showOriginMarker: Bool = true
    var animateInitialZoom: Bool = true
    var isSearching: Bool = false

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true

        let webView = WKWebView(frame: .zero, configuration: config)
        webView.isOpaque = false
        webView.backgroundColor = UIColor(red: 8/255, green: 10/255, blue: 8/255, alpha: 1)
        webView.scrollView.isScrollEnabled = false
        webView.isUserInteractionEnabled = interactive
        webView.navigationDelegate = context.coordinator

        let initial = coordinate ?? GiroMapboxConfig.defaultCoordinate
        context.coordinator.lastCoordinate = initial
        context.coordinator.lastSearching = isSearching
        webView.loadHTMLString(
            Self.buildHTML(
                lat: initial.latitude,
                lng: initial.longitude,
                interactive: interactive,
                showOriginMarker: showOriginMarker,
                animateInitialZoom: animateInitialZoom
            ),
            baseURL: URL(string: "https://api.mapbox.com")
        )
        return webView
    }

    func updateUIView(_ webView: WKWebView, context: Context) {
        if context.coordinator.lastSearching != isSearching {
            context.coordinator.lastSearching = isSearching
            let jsSearch = "window.giroSetSearching && window.giroSetSearching(\(isSearching ? "true" : "false"));"
            webView.evaluateJavaScript(jsSearch, completionHandler: nil)
        }

        guard let target = coordinate else { return }
        if let last = context.coordinator.lastCoordinate,
           abs(last.latitude - target.latitude) < 0.0001,
           abs(last.longitude - target.longitude) < 0.0001 {
            return
        }
        context.coordinator.lastCoordinate = target
        let js = "window.giroFlyTo && window.giroFlyTo(\(target.longitude), \(target.latitude));"
        webView.evaluateJavaScript(js, completionHandler: nil)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        var lastCoordinate: CLLocationCoordinate2D?
        var lastSearching: Bool = false
    }

    private static func buildHTML(
        lat: Double,
        lng: Double,
        interactive: Bool,
        showOriginMarker: Bool,
        animateInitialZoom: Bool
    ) -> String {
        let token = GiroMapboxConfig.accessToken
        let style = GiroMapboxConfig.styleURL
        let interactiveFlag = interactive ? "true" : "false"
        let showPinFlag = showOriginMarker ? "true" : "false"
        let startZoom = animateInitialZoom ? "12.2" : "16.0"
        let startPitch = animateInitialZoom ? "0" : "56"
        let startBearing = animateInitialZoom ? "0" : "-16"
        let animateFlag = animateInitialZoom ? "true" : "false"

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
            const token = "\(token)";
            if (token && typeof mapboxgl !== "undefined") {
              mapboxgl.accessToken = token;
              const map = new mapboxgl.Map({
                container: "map",
                style: "\(style)",
                center: [\(lng), \(lat)],
                zoom: \(startZoom),
                pitch: \(startPitch),
                bearing: \(startBearing),
                interactive: \(interactiveFlag),
                antialias: true
              });

              let originMarker = null;
              if (\(showPinFlag)) {
                const originEl = document.createElement("div");
                originEl.className = "giro-origin-wrap";
                originEl.innerHTML = '<span class="giro-origin-pulse"></span><span class="giro-origin-dot"></span>';
                originMarker = new mapboxgl.Marker({ element: originEl, anchor: "center" })
                  .setLngLat([\(lng), \(lat)])
                  .addTo(map);
              }

              map.on("load", () => {
                const layers = map.getStyle().layers || [];
                const labelLayerId = layers.find(l => l.type === "symbol" && l.layout && l.layout["text-field"])?.id;
                if (!map.getLayer("giro-3d-buildings")) {
                  map.addLayer({
                    id: "giro-3d-buildings",
                    source: "composite",
                    "source-layer": "building",
                    filter: ["==", "extrude", "true"],
                    type: "fill-extrusion",
                    minzoom: 13,
                    paint: {
                      "fill-extrusion-color": "#202938",
                      "fill-extrusion-height": ["interpolate", ["linear"], ["zoom"], 13, 0, 14.5, ["get", "height"]],
                      "fill-extrusion-base": ["interpolate", ["linear"], ["zoom"], 13, 0, 14.5, ["get", "min_height"]],
                      "fill-extrusion-opacity": 0.85
                    }
                  }, labelLayerId);
                }

                if (\(animateFlag)) {
                  map.flyTo({
                    center: [\(lng), \(lat)],
                    zoom: 16.4,
                    pitch: 56,
                    bearing: -16,
                    speed: 1.05,
                    curve: 1.35,
                    essential: true
                  });
                }
              });

              let currentCenter = [\(lng), \(lat)];
              let radarMarker = null;
              let searchZoomTimer = null;
              let zoomWide = false;

              window.giroFlyTo = function(newLng, newLat) {
                currentCenter = [newLng, newLat];
                if (originMarker) originMarker.setLngLat(currentCenter);
                if (radarMarker) radarMarker.setLngLat(currentCenter);
                map.flyTo({
                  center: currentCenter,
                  zoom: 16.4,
                  pitch: 56,
                  bearing: -16,
                  speed: 1.05,
                  curve: 1.35,
                  essential: true
                });
              };

              window.giroSetSearching = function(active) {
                if (searchZoomTimer) {
                  clearInterval(searchZoomTimer);
                  searchZoomTimer = null;
                }
                if (radarMarker) {
                  radarMarker.remove();
                  radarMarker = null;
                }
                if (!active) {
                  map.flyTo({ center: currentCenter, zoom: 16.4, pitch: 56, bearing: -16, duration: 900 });
                  return;
                }
                const radarEl = document.createElement("div");
                radarEl.className = "uber-radar-wrap";
                radarEl.innerHTML = '<span class="uber-radar-ring"></span><span class="uber-radar-ring"></span><span class="uber-radar-ring"></span>';
                radarMarker = new mapboxgl.Marker({ element: radarEl, anchor: "center" })
                  .setLngLat(currentCenter)
                  .addTo(map);

                zoomWide = true;
                map.easeTo({ center: currentCenter, zoom: 14.9, pitch: 50, bearing: -8, duration: 1100 });
                searchZoomTimer = setInterval(() => {
                  zoomWide = !zoomWide;
                  map.easeTo({
                    center: currentCenter,
                    zoom: zoomWide ? 14.9 : 16.5,
                    pitch: zoomWide ? 48 : 58,
                    bearing: zoomWide ? -24 : 8,
                    duration: 1400
                  });
                }, 1500);
              };
            }
          </script>
        </body>
        </html>
        """
    }
}
