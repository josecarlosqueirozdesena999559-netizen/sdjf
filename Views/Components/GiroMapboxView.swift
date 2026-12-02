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

              window.giroFlyTo = function(newLng, newLat) {
                if (originMarker) originMarker.setLngLat([newLng, newLat]);
                map.flyTo({
                  center: [newLng, newLat],
                  zoom: 16.4,
                  pitch: 56,
                  bearing: -16,
                  speed: 1.05,
                  curve: 1.35,
                  essential: true
                });
              };
            }
          </script>
        </body>
        </html>
        """
    }
}
