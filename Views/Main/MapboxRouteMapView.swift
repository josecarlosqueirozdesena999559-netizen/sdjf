import SwiftUI
import MapKit

// MARK: - Mapa Interativo usando Tiles Mapbox (light-v11) + Rota + Pins Bike/Moto
struct MapboxRouteMapView: UIViewRepresentable {
    let mapboxToken: String
    let origin: CLLocationCoordinate2D
    let destination: CLLocationCoordinate2D?
    let routeCoordinates: [CLLocationCoordinate2D]
    let routeUnavailable: Bool
    let nearbyDrivers: [NearbyDriverPin]
    let showNearbyDrivers: Bool
    let activeDriverCoordinate: CLLocationCoordinate2D?
    let activeDriverTransport: TransportType
    @Binding var region: MKCoordinateRegion

    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView(frame: .zero)
        map.delegate = context.coordinator
        map.showsCompass = false
        map.showsScale = false
        map.showsBuildings = true
        map.overrideUserInterfaceStyle = .dark
        map.pointOfInterestFilter = .excludingAll

        // Mapa escuro 3D noturno igual ao site (SISTE-Claro: mapbox standard night / dark-v11)
        if !mapboxToken.isEmpty {
            let template = "https://api.mapbox.com/styles/v1/mapbox/dark-v11/tiles/256/{z}/{x}/{y}@2x?access_token=\(mapboxToken)"
            let overlay = MKTileOverlay(urlTemplate: template)
            overlay.canReplaceMapContent = true
            overlay.maximumZ = 20
            map.addOverlay(overlay, level: .aboveLabels)
        } else {
            let config = MKStandardMapConfiguration(elevationStyle: .realistic, emphasisStyle: .default)
            config.pointOfInterestFilter = .excludingAll
            map.preferredConfiguration = config
        }

        map.setRegion(region, animated: false)
        let camera = MKMapCamera(
            lookingAtCenter: region.center,
            fromDistance: 1200,
            pitch: 52,
            heading: 342
        )
        map.setCamera(camera, animated: false)
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        context.coordinator.parent = self

        // Atualiza região se mudou externamente (botões de zoom / centralizar / rastreio)
        let latDiff = abs(map.region.center.latitude - region.center.latitude)
        let lonDiff = abs(map.region.center.longitude - region.center.longitude)
        let spanDiff = abs(map.region.span.latitudeDelta - region.span.latitudeDelta)
        if latDiff > 0.0002 || lonDiff > 0.0002 || spanDiff > 0.0002 {
            context.coordinator.isProgrammaticChange = true
            map.setRegion(region, animated: true)
        }

        // Atualiza rota
        let existingPolylines = map.overlays.compactMap { $0 as? MKPolyline }
        map.removeOverlays(existingPolylines)

        if !routeUnavailable, let dest = destination {
            let coords: [CLLocationCoordinate2D] = routeCoordinates.count >= 2
                ? routeCoordinates
                : [
                    origin,
                    CLLocationCoordinate2D(
                        latitude: (origin.latitude + dest.latitude) / 2 + 0.0018,
                        longitude: (origin.longitude + dest.longitude) / 2 - 0.0025
                    ),
                    dest
                ]
            let polyline = MKPolyline(coordinates: coords, count: coords.count)
            map.addOverlay(polyline, level: .aboveRoads)
        }

        // Atualiza pinos
        map.removeAnnotations(map.annotations)

        let originPin = MapMarkerAnnotation(coordinate: origin, kind: .origin, title: "Retirada")
        map.addAnnotation(originPin)

        if let dest = destination {
            let destPin = MapMarkerAnnotation(coordinate: dest, kind: .destination, title: "Destino")
            map.addAnnotation(destPin)
        }

        if showNearbyDrivers {
            for driver in nearbyDrivers where driver.isAvailable {
                let kind: MapMarkerAnnotation.Kind = driver.transport == .bicycle ? .bike : .moto
                map.addAnnotation(MapMarkerAnnotation(coordinate: driver.coordinate, kind: kind, title: driver.name))
            }
        }

        if let activeCoord = activeDriverCoordinate {
            let kind: MapMarkerAnnotation.Kind = activeDriverTransport == .bicycle ? .activeBike : .activeMoto
            map.addAnnotation(MapMarkerAnnotation(coordinate: activeCoord, kind: kind, title: "Entregador"))
        }
    }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var parent: MapboxRouteMapView
        var isProgrammaticChange = false

        init(_ parent: MapboxRouteMapView) {
            self.parent = parent
        }

        func mapView(_ mapView: MKMapView, regionDidChangeAnimated animated: Bool) {
            if isProgrammaticChange {
                isProgrammaticChange = false
                return
            }
            let newReg = mapView.region
            DispatchQueue.main.async {
                self.parent.region = newReg
            }
        }

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            if let tile = overlay as? MKTileOverlay {
                return MKTileOverlayRenderer(tileOverlay: tile)
            }
            if let line = overlay as? MKPolyline {
                let renderer = MKPolylineRenderer(polyline: line)
                renderer.strokeColor = UIColor(red: 0.37, green: 0.88, blue: 0.65, alpha: 1.0)
                renderer.lineWidth = 5.0
                renderer.lineCap = .round
                renderer.lineJoin = .round
                return renderer
            }
            return MKOverlayRenderer(overlay: overlay)
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let item = annotation as? MapMarkerAnnotation else { return nil }
            let id = "ELMarker_\(item.kind.rawValue)"
            let view = mapView.dequeueReusableAnnotationView(withIdentifier: id) ?? MKAnnotationView(annotation: annotation, reuseIdentifier: id)
            view.annotation = annotation
            view.canShowCallout = false
            view.image = item.kind.renderImage()
            return view
        }
    }
}

private final class MapMarkerAnnotation: NSObject, MKAnnotation {
    enum Kind: String {
        case origin
        case destination
        case bike
        case moto
        case activeBike
        case activeMoto

        func renderImage() -> UIImage {
            let size: CGSize
            switch self {
            case .activeBike, .activeMoto: size = CGSize(width: 40, height: 40)
            default: size = CGSize(width: 32, height: 32)
            }
            let renderer = UIGraphicsImageRenderer(size: size)
            return renderer.image { ctx in
                let rect = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
                switch self {
                case .origin:
                    UIColor.white.setFill()
                    UIBezierPath(ovalIn: rect).fill()
                    UIColor.black.setStroke()
                    let path = UIBezierPath(ovalIn: rect)
                    path.lineWidth = 2.5
                    path.stroke()
                    UIColor.black.setFill()
                    UIBezierPath(ovalIn: rect.insetBy(dx: 8, dy: 8)).fill()
                case .destination:
                    UIColor.black.setFill()
                    UIBezierPath(roundedRect: rect.insetBy(dx: 2, dy: 2), cornerRadius: 6).fill()
                    UIColor.white.setFill()
                    UIBezierPath(roundedRect: rect.insetBy(dx: 10, dy: 10), cornerRadius: 2).fill()
                case .bike, .moto:
                    UIColor.white.setFill()
                    UIBezierPath(ovalIn: rect).fill()
                    UIColor.black.setStroke()
                    let border = UIBezierPath(ovalIn: rect)
                    border.lineWidth = 1.6
                    border.stroke()
                    let symName = (self == .bike) ? "bicycle" : "motorcycle"
                    let cfg = UIImage.SymbolConfiguration(pointSize: 13, weight: .bold)
                    if let sym = UIImage(systemName: symName, withConfiguration: cfg)?.withTintColor(.black, renderingMode: .alwaysOriginal) {
                        let symRect = CGRect(
                            x: (size.width - sym.size.width) / 2,
                            y: (size.height - sym.size.height) / 2,
                            width: sym.size.width,
                            height: sym.size.height
                        )
                        sym.draw(in: symRect)
                    }
                case .activeBike, .activeMoto:
                    UIColor.black.setFill()
                    UIBezierPath(ovalIn: rect).fill()
                    UIColor.white.setStroke()
                    let border = UIBezierPath(ovalIn: rect)
                    border.lineWidth = 2.0
                    border.stroke()
                    let symName = (self == .activeBike) ? "bicycle" : "motorcycle"
                    let cfg = UIImage.SymbolConfiguration(pointSize: 16, weight: .bold)
                    if let sym = UIImage(systemName: symName, withConfiguration: cfg)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                        let symRect = CGRect(
                            x: (size.width - sym.size.width) / 2,
                            y: (size.height - sym.size.height) / 2,
                            width: sym.size.width,
                            height: sym.size.height
                        )
                        sym.draw(in: symRect)
                    }
                }
            }
        }
    }

    dynamic var coordinate: CLLocationCoordinate2D
    let kind: Kind
    var title: String?

    init(coordinate: CLLocationCoordinate2D, kind: Kind, title: String?) {
        self.coordinate = coordinate
        self.kind = kind
        self.title = title
    }
}
