import Foundation
import SwiftUI
import MapKit
import CoreLocation

@MainActor
final class EntregasStore: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var flowStep: AppFlowStep = .welcomeLanding
    @Published var selectedTab: MainTab = .home

    // Autenticação apenas por e-mail + senha
    @Published var emailText: String = ""
    @Published var passwordText: String = ""

    // Cadastro passo a passo (Usuário ou Entregador)
    @Published var accountRole: AccountRole = .user
    @Published var fullName: String = ""
    @Published var cpfText: String = ""
    @Published var transportType: TransportType = .bicycle
    @Published var facialPhotoData: Data? = nil
    @Published var transportPhotoData: Data? = nil
    @Published var agreedTerms: Bool = false

    // Navegação / Modais principais
    @Published var showPlanDeliverySheet: Bool = false
    @Published var showQuoteMapScreen: Bool = false
    @Published var showCommunityModal: Bool = false
    @Published var showInboxSheet: Bool = false

    // Localização atual (rua + número reais via GPS) e Destino
    @Published var currentStreetName: String = "Obtendo localização..."
    @Published var needsLocationPermission: Bool = false
    @Published var originCoordinate: CLLocationCoordinate2D = CLLocationCoordinate2D(latitude: -3.7915, longitude: -38.4860)
    @Published var destinationQuery: String = ""
    @Published var liveSearchResults: [AddressSuggestion] = []
    @Published var isSearchingAddresses: Bool = false
    @Published var selectedDestination: AddressSuggestion? = nil
    @Published var selectedTransportChoice: TransportType = .bicycle
    @Published var selectedPayment: PaymentOption = .applePay
    @Published var routeUnavailable: Bool = false

    // Mapbox + Localização atual + Rota real (token vem do backend / Info.plist, nunca hardcoded no Git)
    @Published var mapboxToken: String = (Bundle.main.object(forInfoDictionaryKey: "MBXAccessToken") as? String) ?? ""
    @Published var routeCoordinates: [CLLocationCoordinate2D] = []
    @Published var mapboxBikeKm: Double? = nil
    @Published var mapboxBikeMin: Int? = nil
    @Published var mapboxMotoKm: Double? = nil
    @Published var mapboxMotoMin: Int? = nil
    @Published var observedGasolinePrice: Double = 6.19
    @Published var currentH3Index: String = "8880102881fffff"
    @Published var nearbyDrivers: [NearbyDriverPin] = [
        NearbyDriverPin(id: 1, name: "Lucas Ferreira", transport: .bicycle, coordinate: CLLocationCoordinate2D(latitude: -3.7885, longitude: -38.4845), h3Index: "8880102881fffff", plateCode: "BIKE-204", isAvailable: true),
        NearbyDriverPin(id: 2, name: "Mariana Alves", transport: .bicycle, coordinate: CLLocationCoordinate2D(latitude: -3.7840, longitude: -38.4890), h3Index: "8880102883fffff", plateCode: "BIKE-318", isAvailable: true),
        NearbyDriverPin(id: 3, name: "Rafael Costa", transport: .moto, coordinate: CLLocationCoordinate2D(latitude: -3.7810, longitude: -38.4815), h3Index: "8880102885fffff", plateCode: "MOTO-881", isAvailable: true),
        NearbyDriverPin(id: 4, name: "Bruno Silva", transport: .moto, coordinate: CLLocationCoordinate2D(latitude: -3.7925, longitude: -38.4880), h3Index: "8880102887fffff", plateCode: "MOTO-412", isAvailable: true)
    ]
    @Published var backendBaseURL: String = "http://localhost:3080"

    // Rastreio em tempo real, Nome do cliente, Código de confirmação e Zoom do Mapa
    @Published var trackingStage: TrackingStage = .recipientInfo
    @Published var recipientName: String = ""
    @Published var confirmationCode: String = ""
    @Published var codeConfirmationInput: String = ""
    @Published var driverProgress: Double = 0.0
    @Published var assignedDriverName: String = "Lucas Ferreira"
    @Published var assignedDriverRating: String = "4,9"
    @Published var assignedDriverPlate: String = "EL-402"
    @Published var toastMessage: String? = nil

    private let locationManager = CLLocationManager()
    private var trackingTimer: Timer?

    // Seção "Para você": Lojas Parceiras (cliente compra e manda entregar)
    let partnerStores: [PartnerStore] = [
        PartnerStore(
            name: "Farmácia Central",
            category: "Medicamentos",
            address: "Av. Washington Soares, 420",
            etaText: "15 min",
            icon: "cross.case.fill",
            coordinate: CLLocationCoordinate2D(latitude: -3.7790, longitude: -38.4820)
        ),
        PartnerStore(
            name: "Padaria Bom Dia",
            category: "Padaria & Café",
            address: "Rua João Regino, 510",
            etaText: "12 min",
            icon: "cup.and.saucer.fill",
            coordinate: CLLocationCoordinate2D(latitude: -3.7820, longitude: -38.4875)
        ),
        PartnerStore(
            name: "Mercado São José",
            category: "Mercearia",
            address: "Rua Garcia Fortunato, 120",
            etaText: "20 min",
            icon: "basket.fill",
            coordinate: CLLocationCoordinate2D(latitude: -3.7740, longitude: -38.4910)
        ),
        PartnerStore(
            name: "Pet Shop Amigo",
            category: "Pet & Rações",
            address: "Av. Eng. Santana Jr., 980",
            etaText: "18 min",
            icon: "pawprint.fill",
            coordinate: CLLocationCoordinate2D(latitude: -3.7685, longitude: -38.4840)
        ),
        PartnerStore(
            name: "Lanchonete Centro",
            category: "Lanches",
            address: "Rua do Comércio, 88",
            etaText: "14 min",
            icon: "fork.knife",
            coordinate: CLLocationCoordinate2D(latitude: -3.7710, longitude: -38.4860)
        ),
        PartnerStore(
            name: "Papelaria Express",
            category: "Papelaria",
            address: "Av. Central, 305",
            etaText: "16 min",
            icon: "doc.text",
            coordinate: CLLocationCoordinate2D(latitude: -3.7755, longitude: -38.4895)
        )
    ]

    @Published var driverJobs: [DriverJobOffer] = [
        DriverJobOffer(
            customerName: "Ana Paula",
            originAddress: "Farmácia Central · Av. Washington Soares, 420",
            destinationAddress: "Rua João Regino, 973",
            distanceText: "2,8 km · Bicicleta",
            earningText: "R$ 9,94",
            itemLabel: "Pedido Farmácia (1,5 kg)"
        ),
        DriverJobOffer(
            customerName: "Carlos Eduardo",
            originAddress: "Mercado São José · Rua Garcia Fortunato, 120",
            destinationAddress: "Shopping Iguatemi Bosque",
            distanceText: "4,1 km · Moto",
            earningText: "R$ 14,50",
            itemLabel: "Sacola de compras"
        )
    ]

    @Published var driverOnline: Bool = true

    @Published var orders: [DeliveryOrder] = [
        DeliveryOrder(
            destinationTitle: "Newland Washington Soares",
            originTitle: "Rua João Regino, 973 - Parque",
            tierName: "Bicicleta",
            priceText: "R$ 9,94",
            dateText: "Hoje · 20:13",
            statusText: "Concluída"
        ),
        DeliveryOrder(
            destinationTitle: "Farmácia Central",
            originTitle: "Av. Jose Milton De Morais, 329",
            tierName: "Moto",
            priceText: "R$ 14,50",
            dateText: "Ontem · 16:40",
            statusText: "Entregue"
        )
    ]

    let quickDestinations: [AddressSuggestion] = [
        AddressSuggestion(
            title: "Rua João Regino, 973",
            subtitle: "Parque Manibura · 2,8 km",
            coordinate: CLLocationCoordinate2D(latitude: -3.7765, longitude: -38.4810),
            distanceKm: 2.8,
            isUnavailableArea: false
        ),
        AddressSuggestion(
            title: "Shopping Iguatemi Bosque",
            subtitle: "Av. Washington Soares, 85 · 4,1 km",
            coordinate: CLLocationCoordinate2D(latitude: -3.7568, longitude: -38.4893),
            distanceKm: 4.1,
            isUnavailableArea: false
        ),
        AddressSuggestion(
            title: "Rua Garcia Fortunato Moreira, 120",
            subtitle: "Vila Nova · 1,9 km",
            coordinate: CLLocationCoordinate2D(latitude: -3.7682, longitude: -38.4940),
            distanceKm: 1.9,
            isUnavailableArea: false
        ),
        AddressSuggestion(
            title: "Zona Rural / Sem cobertura",
            subtitle: "Estrada Distrital Km 24 - Área fora de rota",
            coordinate: CLLocationCoordinate2D(latitude: -3.8120, longitude: -38.5450),
            distanceKm: 18.0,
            isUnavailableArea: true
        )
    ]

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        checkLocationStatus()
    }

    func checkLocationStatus() {
        let status = locationManager.authorizationStatus
        switch status {
        case .notDetermined:
            needsLocationPermission = true
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            needsLocationPermission = true
            if currentStreetName == "Localizando rua atual..." {
                currentStreetName = "Ativar localização"
            }
        case .authorizedWhenInUse, .authorizedAlways:
            needsLocationPermission = false
            locationManager.requestLocation()
        @unknown default:
            needsLocationPermission = true
        }
    }

    func requestCurrentLocation() {
        let status = locationManager.authorizationStatus
        if status == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        } else if status == .authorizedWhenInUse || status == .authorizedAlways {
            needsLocationPermission = false
            locationManager.requestLocation()
        } else {
            needsLocationPermission = true
            showToast("Ative a localização nos Ajustes do iPhone.")
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if status == .authorizedWhenInUse || status == .authorizedAlways {
                self.needsLocationPermission = false
                self.locationManager.requestLocation()
            } else if status == .denied || status == .restricted {
                self.needsLocationPermission = true
                self.currentStreetName = "Ativar localização"
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let loc = locations.last else { return }
        Task { @MainActor in
            self.originCoordinate = loc.coordinate
            self.repositionNearbyDriversAround(loc.coordinate)
            await self.reverseGeocodeWithMapbox(lat: loc.coordinate.latitude, lng: loc.coordinate.longitude)
        }
    }

    private func repositionNearbyDriversAround(_ center: CLLocationCoordinate2D) {
        nearbyDrivers = [
            NearbyDriverPin(id: 1, name: "Lucas Ferreira", transport: .bicycle, coordinate: CLLocationCoordinate2D(latitude: center.latitude + 0.0022, longitude: center.longitude + 0.0018), h3Index: currentH3Index, plateCode: "BIKE-204", isAvailable: true),
            NearbyDriverPin(id: 2, name: "Mariana Alves", transport: .bicycle, coordinate: CLLocationCoordinate2D(latitude: center.latitude - 0.0019, longitude: center.longitude + 0.0024), h3Index: currentH3Index, plateCode: "BIKE-318", isAvailable: true),
            NearbyDriverPin(id: 3, name: "Rafael Costa", transport: .moto, coordinate: CLLocationCoordinate2D(latitude: center.latitude + 0.0031, longitude: center.longitude - 0.0021), h3Index: currentH3Index, plateCode: "MOTO-881", isAvailable: true),
            NearbyDriverPin(id: 4, name: "Bruno Silva", transport: .moto, coordinate: CLLocationCoordinate2D(latitude: center.latitude - 0.0026, longitude: center.longitude - 0.0015), h3Index: currentH3Index, plateCode: "MOTO-412", isAvailable: true)
        ]
    }

    func searchRealAddresses(_ query: String) async {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 3 else {
            liveSearchResults = []
            return
        }
        isSearchingAddresses = true
        defer { isSearchingAddresses = false }

        let request = MKLocalSearch.Request()
        request.naturalLanguageQuery = q
        request.region = MKCoordinateRegion(
            center: originCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.15, longitudeDelta: 0.15)
        )

        if let response = try? await MKLocalSearch(request: request).start() {
            let originLoc = CLLocation(latitude: originCoordinate.latitude, longitude: originCoordinate.longitude)
            liveSearchResults = response.mapItems.prefix(6).map { item in
                let coord = item.placemark.coordinate
                let distKm = max(0.3, CLLocation(latitude: coord.latitude, longitude: coord.longitude).distance(from: originLoc) / 1000.0)
                let street = [item.placemark.thoroughfare, item.placemark.subThoroughfare].compactMap { $0 }.joined(separator: ", ")
                let title = !street.isEmpty ? street : (item.name ?? q)
                let sub = [item.placemark.subLocality, item.placemark.locality].compactMap { $0 }.joined(separator: " · ")
                let kmStr = String(format: "%.1f km", distKm).replacingOccurrences(of: ".", with: ",")
                return AddressSuggestion(
                    title: title,
                    subtitle: sub.isEmpty ? kmStr : "\(sub) · \(kmStr)",
                    coordinate: coord,
                    distanceKm: distKm,
                    isUnavailableArea: false
                )
            }
        }
    }

    private func isHighwayOnly(_ text: String) -> Bool {
        let upper = text.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if upper.isEmpty { return true }
        return upper.hasPrefix("CE-") || upper.hasPrefix("CE ") || upper.hasPrefix("BR-") || upper.hasPrefix("BR ")
    }

    func reverseGeocodeWithMapbox(lat: Double, lng: Double) async {
        // 1. Tenta Mapbox Geocoding se token configurado
        if !mapboxToken.isEmpty {
            let urlStr = "https://api.mapbox.com/geocoding/v5/mapbox.places/\(lng),\(lat).json?types=address,neighborhood,place&language=pt&limit=3&access_token=\(mapboxToken)"
            if let url = URL(string: urlStr),
               let (data, _) = try? await URLSession.shared.data(from: url),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let features = json["features"] as? [[String: Any]] {
                for feat in features {
                    let street = feat["text"] as? String ?? ""
                    let num = feat["address"] as? String ?? ""
                    if !isHighwayOnly(street) {
                        self.currentStreetName = !num.isEmpty ? "\(street), \(num)" : street
                        return
                    }
                }
            }
        }

        // 2. CLGeocoder real filtrando rodovia (CE-138 / BR-...)
        if let place = try? await CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: lat, longitude: lng)).first {
            let street = place.thoroughfare ?? ""
            let num = place.subThoroughfare ?? ""
            let neighborhood = place.subLocality ?? place.locality ?? ""
            if !street.isEmpty && !isHighwayOnly(street) {
                self.currentStreetName = !num.isEmpty ? "\(street), \(num)" : street
            } else if !neighborhood.isEmpty && !isHighwayOnly(neighborhood) {
                self.currentStreetName = neighborhood
            } else if let city = place.locality, !city.isEmpty {
                self.currentStreetName = city
            }
        }
    }

    func fetchMapboxDirections(origin: CLLocationCoordinate2D, dest: CLLocationCoordinate2D) async {
        // 1. Se tiver token Mapbox carregado, usa Mapbox Directions
        if !mapboxToken.isEmpty {
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await self.fetchProfile(profile: "cycling", origin: origin, dest: dest) }
                group.addTask { await self.fetchProfile(profile: "driving", origin: origin, dest: dest) }
            }
            if !routeCoordinates.isEmpty { return }
        }

        // 2. Garante rota real de ruas via Apple MKDirections em qualquer iPhone
        let req = MKDirections.Request()
        req.source = MKMapItem(placemark: MKPlacemark(coordinate: origin))
        req.destination = MKMapItem(placemark: MKPlacemark(coordinate: dest))
        req.transportType = .automobile
        if let response = try? await MKDirections(request: req).calculate(),
           let route = response.routes.first {
            let km = max(0.4, route.distance / 1000.0)
            let motoMin = max(3, Int(ceil(route.expectedTravelTime / 60.0)))
            let bikeMin = max(4, Int(ceil((km / 16.0) * 60.0)))
            var coords = [CLLocationCoordinate2D](repeating: CLLocationCoordinate2D(), count: route.polyline.pointCount)
            route.polyline.getCoordinates(&coords, range: NSRange(location: 0, length: route.polyline.pointCount))
            self.mapboxBikeKm = km
            self.mapboxBikeMin = bikeMin
            self.mapboxMotoKm = km
            self.mapboxMotoMin = motoMin
            if !coords.isEmpty {
                self.routeCoordinates = coords
            }
        }
    }

    private func fetchProfile(profile: String, origin: CLLocationCoordinate2D, dest: CLLocationCoordinate2D) async {
        let urlStr = "https://api.mapbox.com/directions/v5/mapbox/\(profile)/\(origin.longitude),\(origin.latitude);\(dest.longitude),\(dest.latitude)?geometries=geojson&overview=full&access_token=\(mapboxToken)"
        guard let url = URL(string: urlStr) else { return }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            if let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
               let routes = json["routes"] as? [[String: Any]],
               let first = routes.first {
                let distMeters = first["distance"] as? Double ?? 0
                let durSecs = first["duration"] as? Double ?? 0
                let km = max(0.5, (distMeters / 1000.0))
                let mins = max(3, Int(ceil(durSecs / 60.0)))
                var coords: [CLLocationCoordinate2D] = []
                if let geom = first["geometry"] as? [String: Any],
                   let rawCoords = geom["coordinates"] as? [[Double]] {
                    coords = rawCoords.compactMap { pair in
                        guard pair.count >= 2 else { return nil }
                        return CLLocationCoordinate2D(latitude: pair[1], longitude: pair[0])
                    }
                }
                await MainActor.run {
                    if profile == "cycling" {
                        self.mapboxBikeKm = km
                        self.mapboxBikeMin = mins
                        if self.selectedTransportChoice == .bicycle && !coords.isEmpty {
                            self.routeCoordinates = coords
                        }
                    } else {
                        self.mapboxMotoKm = km
                        self.mapboxMotoMin = mins
                        if (self.selectedTransportChoice == .moto || self.routeCoordinates.isEmpty) && !coords.isEmpty {
                            self.routeCoordinates = coords
                        }
                    }
                }
            }
        } catch {}
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Mantém endereço padrão se GPS não estiver disponível no simulador
    }

    var availableTiers: [DeliveryTier] {
        let baseKm = selectedDestination?.distanceKm ?? 2.8
        let bikeKm = mapboxBikeKm ?? baseKm
        let motoKm = mapboxMotoKm ?? baseKm
        let bikeEta = mapboxBikeMin ?? max(4, Int((bikeKm * 2.4).rounded()))
        let motoEta = mapboxMotoMin ?? max(3, Int((motoKm * 1.6).rounded()))
        let pBike = max(7.50, 4.50 + bikeKm * 1.45 + Double(bikeEta) * 0.15)
        let fuelCostMoto = (motoKm / 35.0) * observedGasolinePrice
        let pMoto = max(10.50, 6.50 + motoKm * 1.85 + Double(motoEta) * 0.22 + fuelCostMoto)
        let now = Date()
        let fmt = DateFormatter()
        fmt.dateFormat = "HH:mm"
        let bikeArrival = fmt.string(from: now.addingTimeInterval(Double(bikeEta) * 60))
        let motoArrival = fmt.string(from: now.addingTimeInterval(Double(motoEta) * 60))

        return [
            DeliveryTier(
                id: "bike",
                name: "Entrega Bike",
                transport: .bicycle,
                etaMinutes: bikeEta,
                arrivalClock: bikeArrival,
                distanceKm: bikeKm,
                capacityLabel: "Até 8 kg",
                price: pBike,
                fuelCost: 0.0,
                isMostEconomical: true,
                icon: "bicycle",
                description: "Zero combustível · Mais econômico"
            ),
            DeliveryTier(
                id: "moto",
                name: "Entrega Moto",
                transport: .moto,
                etaMinutes: motoEta,
                arrivalClock: motoArrival,
                distanceKm: motoKm,
                capacityLabel: "Até 20 kg",
                price: pMoto,
                fuelCost: fuelCostMoto,
                isMostEconomical: false,
                icon: "motorcycle",
                description: "Entrega rápida por moto"
            )
        ]
    }

    var selectedTier: DeliveryTier {
        availableTiers.first(where: { $0.transport == selectedTransportChoice }) ?? availableTiers[0]
    }

    var currentDriverCoordinate: CLLocationCoordinate2D {
        let start = originCoordinate
        let end = selectedDestination?.coordinate ?? originCoordinate
        let lat = start.latitude + (end.latitude - start.latitude) * driverProgress
        let lon = start.longitude + (end.longitude - start.longitude) * driverProgress
        return CLLocationCoordinate2D(latitude: lat, longitude: lon)
    }

    var filteredSuggestions: [AddressSuggestion] {
        if !liveSearchResults.isEmpty { return liveSearchResults }
        let q = destinationQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        if q.isEmpty { return quickDestinations }
        return quickDestinations.filter {
            $0.title.localizedCaseInsensitiveContains(q) || $0.subtitle.localizedCaseInsensitiveContains(q)
        }
    }

    func formatCPF(_ raw: String) -> String {
        let digits = String(raw.filter(\.isNumber).prefix(11))
        var out = ""
        for (idx, ch) in digits.enumerated() {
            if idx == 3 || idx == 6 { out.append(".") }
            if idx == 9 { out.append("-") }
            out.append(ch)
        }
        return out
    }

    func isValidCPF(_ raw: String) -> Bool {
        let digits = raw.filter(\.isNumber).compactMap { Int(String($0)) }
        guard digits.count == 11 else { return false }
        if Set(digits).count == 1 { return false }

        let sum1 = (0..<9).reduce(0) { $0 + digits[$1] * (10 - $1) }
        let rem1 = (sum1 * 10) % 11
        let d1 = rem1 == 10 ? 0 : rem1
        guard d1 == digits[9] else { return false }

        let sum2 = (0..<10).reduce(0) { $0 + digits[$1] * (11 - $1) }
        let rem2 = (sum2 * 10) % 11
        let d2 = rem2 == 10 ? 0 : rem2
        return d2 == digits[10]
    }

    func selectPartnerStoreAndOrder(_ partner: PartnerStore) {
        currentStreetName = "\(partner.name) · \(partner.address)"
        originCoordinate = partner.coordinate
        showPlanDeliverySheet = true
        showToast("Retirada selecionada: \(partner.name)")
    }

    func selectDestinationAndOpenQuote(_ suggestion: AddressSuggestion) {
        selectedDestination = suggestion
        routeUnavailable = suggestion.isUnavailableArea
        confirmationCode = String(Int.random(in: 1000...9999))
        codeConfirmationInput = ""
        routeCoordinates = []
        mapboxBikeKm = nil
        mapboxBikeMin = nil
        mapboxMotoKm = nil
        mapboxMotoMin = nil
        trackingStage = .recipientInfo
        driverProgress = 0.0
        trackingTimer?.invalidate()
        showPlanDeliverySheet = false
        showQuoteMapScreen = true

        if !suggestion.isUnavailableArea {
            let orig = originCoordinate
            let dest = suggestion.coordinate
            Task { await fetchMapboxDirections(origin: orig, dest: dest) }
        }
    }

    func confirmRecipientAndContinue() {
        let name = recipientName.trimmingCharacters(in: .whitespacesAndNewlines)
        if name.count < 2 {
            showToast("Preencha o nome do cliente que vai receber.")
            return
        }
        trackingStage = .quote
    }

    func confirmDeliveryCode() {
        let entered = codeConfirmationInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if entered != confirmationCode {
            showToast("Código incorreto. Informe \(confirmationCode) para confirmar.")
            return
        }
        trackingStage = .delivered
        if !orders.isEmpty {
            let first = orders[0]
            orders[0] = DeliveryOrder(
                destinationTitle: first.destinationTitle,
                originTitle: first.originTitle,
                tierName: first.tierName,
                priceText: first.priceText,
                dateText: "Concluída agora",
                statusText: "Entregue · Cód. \(confirmationCode)"
            )
        }
        showToast("Entrega confirmada com sucesso!")
    }

    func startSearchingAndTrackingDriver() {
        guard let dest = selectedDestination else { return }
        let tier = selectedTier
        trackingStage = .searchingDriver
        driverProgress = 0.0
        assignedDriverName = selectedTransportChoice == .bicycle ? "Lucas Ferreira (Bike)" : "Rafael Costa (Moto)"
        assignedDriverPlate = selectedTransportChoice == .bicycle ? "BIKE-204" : "MOTO-881"

        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let self, self.trackingStage == .searchingDriver else { return }
            self.trackingStage = .driverAssigned
            self.orders.insert(
                DeliveryOrder(
                    destinationTitle: dest.title,
                    originTitle: self.currentStreetName,
                    tierName: tier.transport.rawValue,
                    priceText: tier.formattedPrice,
                    dateText: "Agora",
                    statusText: "Em andamento"
                ),
                at: 0
            )
            self.beginLiveDriverMovement()
        }
    }

    func cancelSearchingDriver() {
        trackingTimer?.invalidate()
        trackingStage = .quote
        driverProgress = 0.0
    }

    private func beginLiveDriverMovement() {
        trackingTimer?.invalidate()
        trackingTimer = Timer.scheduledTimer(withTimeInterval: 0.45, repeats: true) { [weak self] timer in
            Task { @MainActor in
                guard let self else {
                    timer.invalidate()
                    return
                }
                if self.driverProgress < 0.35 {
                    self.driverProgress += 0.05
                    self.trackingStage = .driverAssigned
                } else if self.driverProgress < 1.0 {
                    self.driverProgress = min(1.0, self.driverProgress + 0.05)
                    self.trackingStage = .onTheWay
                } else {
                    self.trackingStage = .awaitingCodeConfirmation
                    timer.invalidate()
                }
            }
        }
    }

    func acceptDriverJob(_ id: UUID) {
        guard let idx = driverJobs.firstIndex(where: { $0.id == id }) else { return }
        driverJobs[idx].accepted = true
        let job = driverJobs[idx]
        orders.insert(
            DeliveryOrder(
                destinationTitle: job.destinationAddress,
                originTitle: job.originAddress,
                tierName: transportType.rawValue,
                priceText: job.earningText,
                dateText: "Agora",
                statusText: "Em entrega"
            ),
            at: 0
        )
        showToast("Corrida aceita! Siga para a coleta.")
    }

    func advanceFromWelcomeSplash() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.1) { [weak self] in
            guard let self, self.flowStep == .welcomeSplash else { return }
            withAnimation(.easeInOut(duration: 0.25)) {
                self.flowStep = .main
            }
        }
    }

    func showToast(_ message: String) {
        toastMessage = message
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) { [weak self] in
            if self?.toastMessage == message {
                self?.toastMessage = nil
            }
        }
    }

    func resetToLogin() {
        trackingTimer?.invalidate()
        showQuoteMapScreen = false
        showPlanDeliverySheet = false
        agreedTerms = false
        flowStep = .loginEmail
    }
}
