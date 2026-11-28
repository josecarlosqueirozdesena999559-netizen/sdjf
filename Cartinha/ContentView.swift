import SwiftUI
import MapKit
import UIKit

private enum CartinhaColor {
    static let emerald = Color(red: 16/255, green: 185/255, blue: 129/255)
    static let deepGreen = Color(red: 5/255, green: 150/255, blue: 105/255)
    static let ink = Color(red: 17/255, green: 24/255, blue: 39/255)
    static let secondary = Color(red: 137/255, green: 147/255, blue: 141/255)
    static let canvas = Color(red: 245/255, green: 247/255, blue: 246/255)
    static let line = Color(red: 231/255, green: 236/255, blue: 233/255)
}

private enum AppTab: String, CaseIterable, Hashable {
    case home = "Início", map = "Mapa", messages = "Cartinhas", settings = "Ajustes"
    var symbol: String {
        switch self {
        case .home: "house"
        case .map: "map"
        case .messages: "envelope"
        case .settings: "gearshape"
        }
    }
}

private struct Letter: Identifiable {
    let id = UUID()
    let title: String
    let date: String
    let preview: String
    var state: String
    var read: Bool
}

private struct PublicMapSnapshot: Decodable {
    let deliveries: [PublicDelivery]
}

private struct PublicDelivery: Decodable, Identifiable {
    let id: String
    let progress: Double
    let status: String
    let animationSeconds: Int
    let origin: PublicRegion
    let stops: [PublicStop]
    let destination: PublicRegion
    let route: PublicRouteGeometry

    func coordinate(progressOffset: TimeInterval) -> CLLocationCoordinate2D? {
        let points = route.coordinates
        guard points.count > 1 else { return nil }
        let progress = min(1, max(0, progress + progressOffset / Double(max(animationSeconds, 1))))
        let position = progress * Double(points.count - 1)
        let index = min(points.count - 2, Int(position))
        let fraction = position - Double(index)
        let a = points[index]
        let b = points[index + 1]
        guard a.count > 1, b.count > 1 else { return nil }
        return CLLocationCoordinate2D(latitude: a[1] + (b[1] - a[1]) * fraction, longitude: a[0] + (b[0] - a[0]) * fraction)
    }
}

private struct PublicRegion: Decodable {
    let city: String
    let state: String
}

private struct PublicStop: Decodable {
    let city: String
    let state: String
    let progress: Double
}

private struct PublicRouteGeometry: Decodable {
    let coordinates: [[Double]]

    var mapCoordinates: [CLLocationCoordinate2D] {
        coordinates.compactMap { point in
            guard point.count > 1 else { return nil }
            return CLLocationCoordinate2D(latitude: point[1], longitude: point[0])
        }
    }
}

struct ContentView: View {
    @State private var selectedTab: AppTab = .home
    @State private var showCompose = false
    @State private var selectedLetter: Letter?
    @State private var storyLetter: Letter?
    @State private var notificationsOn = true
    @State private var acceptingMessages = true
    @State private var copied = false
    @State private var mapStyle: MapStyle = .standard(elevation: .flat, pointsOfInterest: .excludingAll)
    @State private var satelliteMap = false
    @State private var routeOneLine = Mapping.routeOne
    @State private var routeTwoLine = Mapping.routeTwo
    @State private var routeOnePin = Mapping.routeOne[2]
    @State private var routeTwoPin = Mapping.routeTwo[2]
    @State private var camera: MapCameraPosition = .region(Mapping.cityRegion)
    @State private var mapRegion = Mapping.cityRegion
    @State private var showMapInfo = false
    @State private var showArrival = false
    @State private var chosenAvatar = 0
    @State private var selectedMessageFilter = "Todas"
    @State private var remoteDeliveries: [PublicDelivery] = []
    @State private var mapSnapshotReceivedAt = Date()
    @State private var mapAnimationClock = Date()

    @State private var letters: [Letter] = [
        Letter(title: "Uma cartinha para você", date: "Hoje, 14:32", preview: "Só queria dizer que você tornou meus dias mais leves. Obrigado por estar por perto.", state: "Entregue", read: false),
        Letter(title: "Alguém lembrou de você", date: "Hoje, 11:08", preview: "Você tem um jeito especial de fazer qualquer lugar parecer casa.", state: "Entregue", read: false),
        Letter(title: "Uma mensagem anônima", date: "Ontem, 19:45", preview: "Torço muito por você. Continue seguindo no seu tempo.", state: "Respondida", read: true),
        Letter(title: "Uma cartinha para alegrar seu dia", date: "Ontem, 16:20", preview: "Você merece coisas bonitas, inclusive nos dias comuns.", state: "Entregue", read: true)
    ]

    var body: some View {
        ZStack(alignment: .bottom) {
            Group {
                switch selectedTab {
                case .home: homeScreen
                case .map: mapScreen
                case .messages: messagesScreen
                case .settings: settingsScreen
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            bottomBar
        }
        .background(.white)
        .preferredColorScheme(.light)
        .sheet(isPresented: $showCompose) { ComposeSheet() }
        .sheet(item: $selectedLetter) { letter in LetterDetail(letter: letter) }
        .sheet(item: $storyLetter) { letter in StoryPreviewSheet(letter: letter) }
        .alert("Sobre este mapa", isPresented: $showMapInfo) {
            Button("Entendi", role: .cancel) { }
        } message: {
            Text("As rotas são uma representação digital e aproximada. O mapa nunca mostra origem, destino ou endereço residencial exatos.")
        }
        .alert("Sua cartinha chegou!", isPresented: $showArrival) {
            Button("Abrir cartinha") { selectedTab = .messages; selectedLetter = letters.first }
            Button("Depois", role: .cancel) { }
        } message: {
            Text("Uma mensagem anônima encontrou o caminho até você.")
        }
    }

    private var homeScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 26) {
                header
                VStack(alignment: .leading, spacing: 7) {
                    Text("Um espaço só seu.")
                        .font(.system(size: 29, weight: .semibold, design: .rounded)).tracking(-0.6)
                        .foregroundStyle(CartinhaColor.ink)
                    Text("Receba palavras que encontram o caminho até você.")
                        .font(.system(size: 15)).foregroundStyle(CartinhaColor.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                linkCard
                activitySection
                journeyCard
                Button { showCompose = true } label: {
                    Label("Escrever uma cartinha", systemImage: "square.and.pencil")
                        .font(.system(size: 16, weight: .semibold))
                        .foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 56)
                        .background(CartinhaColor.emerald, in: RoundedRectangle(cornerRadius: 17))
                }
                .buttonStyle(.plain)
                Spacer(minLength: 100)
            }
            .padding(.horizontal, 22).padding(.top, 12)
        }
        .background(.white)
    }

    private var header: some View {
        HStack(spacing: 12) {
            AvatarView(index: chosenAvatar, size: 44)
            VStack(alignment: .leading, spacing: 2) {
                Text("Bom dia,").font(.system(size: 13)).foregroundStyle(CartinhaColor.secondary)
                Text("@marina.lima").font(.system(size: 15, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
            }
            Spacer()
            Button { selectedTab = .settings } label: {
                Image(systemName: "gearshape").font(.system(size: 18, weight: .medium))
                    .foregroundStyle(CartinhaColor.ink).frame(width: 44, height: 44)
                    .background(CartinhaColor.canvas, in: Circle())
            }.buttonStyle(.plain).accessibilityLabel("Configurações")
        }
        .padding(.vertical, 8)
    }

    private var linkCard: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 9) {
                Image(systemName: "link").font(.system(size: 14, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen)
                Text("SEU LINK PESSOAL").font(.system(size: 11, weight: .bold)).tracking(1.1).foregroundStyle(CartinhaColor.secondary)
                Spacer()
                Image(systemName: "lock.fill").font(.system(size: 11)).foregroundStyle(CartinhaColor.secondary)
            }
            HStack {
                Text("cartinha.app/@marina.lima").font(.system(size: 16, weight: .medium, design: .rounded)).foregroundStyle(CartinhaColor.ink).lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 5)
                Button {
                    UIPasteboard.general.string = "https://cartinha.app/@marina.lima"
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.7) { copied = false }
                } label: {
                    Image(systemName: copied ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen)
                        .frame(width: 38, height: 38).background(CartinhaColor.canvas, in: Circle())
                }.buttonStyle(.plain).accessibilityLabel("Copiar link")
            }
            HStack(spacing: 10) {
                ShareLink(item: URL(string: "https://cartinha.app/@marina.lima")!) {
                    Label("Compartilhar", systemImage: "square.and.arrow.up")
                        .font(.system(size: 14, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 46).background(CartinhaColor.emerald, in: RoundedRectangle(cornerRadius: 13))
                }
                Button { showCompose = true } label: {
                    Image(systemName: "eye").font(.system(size: 16, weight: .medium)).foregroundStyle(CartinhaColor.ink)
                        .frame(width: 48, height: 46).background(CartinhaColor.canvas, in: RoundedRectangle(cornerRadius: 13))
                }.buttonStyle(.plain).accessibilityLabel("Prévia do link público")
            }
        }
        .padding(18).background(.white, in: RoundedRectangle(cornerRadius: 21))
        .overlay(RoundedRectangle(cornerRadius: 21).stroke(CartinhaColor.line, lineWidth: 1))
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text("Seu cantinho").font(.system(size: 19, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                Spacer()
                Button("Ver cartinhas") { selectedTab = .messages }
                    .font(.system(size: 13, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen)
            }
            HStack(spacing: 10) {
                StatCard(value: "12", label: "Recebidas", symbol: "envelope.open")
                StatCard(value: "02", label: "Chegando", symbol: "paperplane")
                StatCard(value: "04", label: "Respondidas", symbol: "arrowshape.turn.up.left")
            }
        }
    }

    private var journeyCard: some View {
        Button { selectedTab = .map } label: {
            HStack(spacing: 15) {
                ZStack {
                    RoundedRectangle(cornerRadius: 15).fill(CartinhaColor.canvas).frame(width: 54, height: 54)
                    EnvelopeMark(size: 25, color: CartinhaColor.deepGreen)
                }
                VStack(alignment: .leading, spacing: 5) {
                    Text("Suas cartinhas estão viajando").font(.system(size: 15, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                    Text("Acompanhe a jornada no mapa").font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary)
                }
                Spacer(minLength: 0)
                Image(systemName: "arrow.up.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen)
            }
            .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 19))
            .overlay(RoundedRectangle(cornerRadius: 19).stroke(CartinhaColor.line, lineWidth: 1))
        }.buttonStyle(.plain)
    }

    private var mapScreen: some View {
        ZStack(alignment: .top) {
            Map(position: $camera, interactionModes: [.pan, .zoom, .rotate]) {
                if remoteDeliveries.isEmpty {
                    MapPolyline(coordinates: routeOneLine).stroke(CartinhaColor.emerald, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [2, 7]))
                    MapPolyline(coordinates: routeTwoLine).stroke(Color(red: 0.27, green: 0.62, blue: 0.84), style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round, dash: [1, 7]))
                    Annotation("Cartinha a caminho", coordinate: routeOnePin, anchor: .center) { EnvelopePin(color: CartinhaColor.emerald) }
                    Annotation("Cartinha chegando", coordinate: routeTwoPin, anchor: .center) { EnvelopePin(color: Color(red: 0.27, green: 0.62, blue: 0.84)) }
                    Annotation("Região aproximada", coordinate: routeOneLine.last ?? Mapping.routeOne.last!, anchor: .bottom) {
                        HStack(spacing: 5) { Image(systemName: "mappin.and.ellipse"); Text("Região de entrega") }
                            .font(.system(size: 11, weight: .medium)).foregroundStyle(CartinhaColor.ink)
                            .padding(.horizontal, 10).padding(.vertical, 7).background(.white, in: Capsule()).shadow(color: .black.opacity(0.08), radius: 7, y: 2)
                    }
                } else {
                    ForEach(remoteDeliveries) { delivery in
                        let index = remoteDeliveries.firstIndex(where: { $0.id == delivery.id }) ?? 0
                        let routeColor = index.isMultiple(of: 2) ? CartinhaColor.emerald : Color(red: 0.27, green: 0.62, blue: 0.84)
                        MapPolyline(coordinates: delivery.route.mapCoordinates).stroke(routeColor, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round, dash: [2, 7]))
                        if let position = delivery.coordinate(progressOffset: mapAnimationClock.timeIntervalSince(mapSnapshotReceivedAt)) {
                            Annotation("\(delivery.origin.city), \(delivery.origin.state) para \(delivery.destination.city), \(delivery.destination.state)", coordinate: position, anchor: .center) {
                                EnvelopePin(color: routeColor)
                            }
                        }
                        if let end = delivery.route.mapCoordinates.last {
                            Annotation("Região aproximada · \(delivery.destination.city)", coordinate: end, anchor: .bottom) {
                                HStack(spacing: 5) { Image(systemName: "mappin.and.ellipse"); Text(delivery.destination.city) }
                                    .font(.system(size: 11, weight: .medium)).foregroundStyle(CartinhaColor.ink)
                                    .padding(.horizontal, 10).padding(.vertical, 7).background(.white, in: Capsule()).shadow(color: .black.opacity(0.08), radius: 7, y: 2)
                            }
                        }
                    }
                }
            }
            .mapStyle(mapStyle)
            .ignoresSafeArea()
            .mapControls { }
            .onMapCameraChange(frequency: .continuous) { context in mapRegion = context.region }
            VStack(spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Jornada das cartinhas").font(.system(size: 19, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                        Text(remoteDeliveries.isEmpty ? "Rotas de demonstração" : "\(remoteDeliveries.count) cartinha(s) em trânsito")
                            .font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary)
                    }
                    Spacer()
                    Button { showMapInfo = true } label: {
                        Image(systemName: "info.circle").font(.system(size: 17)).foregroundStyle(CartinhaColor.ink)
                            .frame(width: 40, height: 40).background(.white, in: Circle()).overlay(Circle().stroke(CartinhaColor.line, lineWidth: 1))
                    }.buttonStyle(.plain).accessibilityLabel("Informações sobre privacidade do mapa")
                }
                .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 19)).shadow(color: .black.opacity(0.05), radius: 12, y: 4)
                Spacer()
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(spacing: 7) { Circle().fill(CartinhaColor.emerald).frame(width: 7, height: 7); Text("A caminho") }
                        HStack(spacing: 7) { Circle().fill(Color(red: 0.27, green: 0.62, blue: 0.84)).frame(width: 7, height: 7); Text("Chegando") }
                        if let delivery = remoteDeliveries.first {
                            let elapsed = mapAnimationClock.timeIntervalSince(mapSnapshotReceivedAt)
                            let progress = min(1, delivery.progress + elapsed / Double(max(delivery.animationSeconds, 1)))
                            let currentStop = delivery.stops.last(where: { $0.progress <= progress })
                            Text(currentStop.map { "Agora: \($0.city), \($0.state)" } ?? "Saindo de \(delivery.origin.city), \(delivery.origin.state)")
                                .font(.system(size: 10, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen).padding(.top, 2)
                        }
                    }.font(.system(size: 11, weight: .medium)).foregroundStyle(CartinhaColor.ink)
                    Spacer()
                    VStack(spacing: 10) {
                        Button {
                            satelliteMap.toggle()
                            mapStyle = satelliteMap ? .imagery(elevation: .flat) : .standard(elevation: .flat, pointsOfInterest: .excludingAll)
                        } label: { Image(systemName: "map").mapControlButton() }
                        Button { changeZoom(by: 0.55) } label: { Image(systemName: "plus").mapControlButton() }
                        Button { changeZoom(by: 1.8) } label: { Image(systemName: "minus").mapControlButton() }
                        Button { camera = .region(Mapping.cityRegion) } label: { Image(systemName: "location.north.line").mapControlButton() }
                    }.buttonStyle(.plain)
                }
                .padding(15).background(.white, in: RoundedRectangle(cornerRadius: 18)).shadow(color: .black.opacity(0.05), radius: 12, y: 4)
                Text("Rotas digitais aproximadas · Localização privada").font(.system(size: 10, weight: .medium)).foregroundStyle(CartinhaColor.secondary)
                    .padding(.top, 9).padding(.bottom, 96)
            }
            .padding(.horizontal, 18).padding(.top, 10)
        }
        .task {
            await loadStreetRoutes()
            async let updates: Void = streamMapUpdates()
            async let animation: Void = tickMapAnimation()
            _ = await (updates, animation)
        }
    }

    @MainActor private func tickMapAnimation() async {
        while !Task.isCancelled {
            mapAnimationClock = Date()
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
    }

    @MainActor private func acceptMapSnapshot(_ snapshot: PublicMapSnapshot) {
        let wasEmpty = remoteDeliveries.isEmpty
        remoteDeliveries = snapshot.deliveries
        mapSnapshotReceivedAt = Date()
        if wasEmpty, !remoteDeliveries.isEmpty {
            let points = remoteDeliveries.flatMap(\.route.mapCoordinates)
            if let first = points.first {
                let latitudes = points.map(\.latitude)
                let longitudes = points.map(\.longitude)
                let minLat = latitudes.min() ?? first.latitude
                let maxLat = latitudes.max() ?? first.latitude
                let minLon = longitudes.min() ?? first.longitude
                let maxLon = longitudes.max() ?? first.longitude
                camera = .region(MKCoordinateRegion(
                    center: CLLocationCoordinate2D(latitude: (minLat + maxLat) / 2, longitude: (minLon + maxLon) / 2),
                    span: MKCoordinateSpan(latitudeDelta: max(0.025, (maxLat - minLat) * 1.35), longitudeDelta: max(0.025, (maxLon - minLon) * 1.35))
                ))
            }
        }
    }

    private func streamMapUpdates() async {
        guard let base = Bundle.main.object(forInfoDictionaryKey: "CartinhaAPIBaseURL") as? String,
              let baseURL = URL(string: base) else { return }
        let decoder = JSONDecoder()
        while !Task.isCancelled {
            do {
                let (data, _) = try await URLSession.shared.data(from: baseURL.appendingPathComponent("api/v1/map/public"))
                let snapshot = try decoder.decode(PublicMapSnapshot.self, from: data)
                await acceptMapSnapshot(snapshot)
            } catch { }

            var components = URLComponents(url: baseURL.appendingPathComponent("ws/map"), resolvingAgainstBaseURL: false)
            components?.scheme = baseURL.scheme == "https" ? "wss" : "ws"
            if let socketURL = components?.url {
                let socket = URLSession.shared.webSocketTask(with: socketURL)
                socket.resume()
                do {
                    while !Task.isCancelled {
                        let message = try await socket.receive()
                        guard case let .string(json) = message,
                              let data = json.data(using: .utf8) else { continue }
                        let snapshot = try decoder.decode(PublicMapSnapshot.self, from: data)
                        await acceptMapSnapshot(snapshot)
                    }
                } catch { }
                socket.cancel(with: .goingAway, reason: nil)
            }
            if Task.isCancelled { break }
            try? await Task.sleep(nanoseconds: 2_000_000_000)
        }
    }

    private func loadStreetRoutes() async {
        let pairs = [(Mapping.routeOne.first!, Mapping.routeOne.last!), (Mapping.routeTwo.first!, Mapping.routeTwo.last!)]
        for (index, pair) in pairs.enumerated() {
            let request = MKDirections.Request()
            request.source = MKMapItem(placemark: MKPlacemark(coordinate: pair.0))
            request.destination = MKMapItem(placemark: MKPlacemark(coordinate: pair.1))
            request.transportType = .walking
            request.requestsAlternateRoutes = false
            do {
                let response = try await MKDirections(request: request).calculate()
                guard let polyline = response.routes.first?.polyline else { continue }
                let points = polyline.points()
                let coordinates = (0..<polyline.pointCount).map { points[$0].coordinate }
                guard coordinates.count > 1 else { continue }
                await MainActor.run {
                    if index == 0 {
                        routeOneLine = coordinates
                        routeOnePin = coordinates[coordinates.count / 2]
                    } else {
                        routeTwoLine = coordinates
                        routeTwoPin = coordinates[coordinates.count / 2]
                    }
                }
            } catch {
                // Keep the neighborhood-level illustrative route if directions are unavailable.
            }
        }
    }

    private func changeZoom(by factor: Double) {
        mapRegion.span = MKCoordinateSpan(
            latitudeDelta: min(max(mapRegion.span.latitudeDelta * factor, 0.003), 0.18),
            longitudeDelta: min(max(mapRegion.span.longitudeDelta * factor, 0.003), 0.18)
        )
        camera = .region(mapRegion)
    }

    private var messagesScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Minhas cartinhas").font(.system(size: 29, weight: .semibold, design: .rounded)).tracking(-0.5).foregroundStyle(CartinhaColor.ink)
                        Text("Mensagens anônimas recebidas").font(.system(size: 14)).foregroundStyle(CartinhaColor.secondary)
                    }
                    Spacer()
                    Button { showCompose = true } label: {
                        Image(systemName: "square.and.pencil").font(.system(size: 17, weight: .medium)).foregroundStyle(CartinhaColor.deepGreen)
                            .frame(width: 44, height: 44).background(CartinhaColor.canvas, in: Circle())
                    }.buttonStyle(.plain).accessibilityLabel("Escrever cartinha")
                }.padding(.top, 12)
                HStack(spacing: 13) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 15).fill(CartinhaColor.emerald.opacity(0.11)).frame(width: 48, height: 48)
                        EnvelopeMark(size: 22, color: CartinhaColor.deepGreen)
                    }
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Uma mensagem merece ser compartilhada?").font(.system(size: 14, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                        Text("Leve sua favorita para os Stories.").font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary)
                    }
                    Spacer(minLength: 0)
                }
                .padding(14).background(CartinhaColor.canvas.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
                HStack(spacing: 8) {
                    filterChip("Todas")
                    filterChip("Não lidas")
                    filterChip("Respondidas")
                }
                VStack(spacing: 11) {
                    ForEach(filteredLetters) { letter in
                        LetterCard(letter: letter, onOpen: { openLetter(letter) }, onShare: { storyLetter = letter })
                    }
                }
                Spacer(minLength: 105)
            }.padding(.horizontal, 22)
        }.background(.white)
    }

    private var filteredLetters: [Letter] {
        switch selectedMessageFilter {
        case "Não lidas": letters.filter { !$0.read }
        case "Respondidas": letters.filter { $0.state == "Respondida" }
        default: letters
        }
    }

    private func openLetter(_ letter: Letter) {
        guard let index = letters.firstIndex(where: { $0.id == letter.id }) else {
            selectedLetter = letter
            return
        }
        letters[index].read = true
        selectedLetter = letters[index]
    }

    private func filterChip(_ title: String) -> some View {
        Button { selectedMessageFilter = title } label: {
            Text(title).font(.system(size: 12, weight: .semibold)).foregroundStyle(selectedMessageFilter == title ? CartinhaColor.deepGreen : CartinhaColor.secondary)
                .padding(.horizontal, 13).padding(.vertical, 9)
                .background(selectedMessageFilter == title ? CartinhaColor.emerald.opacity(0.10) : CartinhaColor.canvas, in: Capsule())
        }.buttonStyle(.plain)
    }

    private var settingsScreen: some View {
        ScrollView(showsIndicators: false) {
            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("Ajustes").font(.system(size: 29, weight: .semibold, design: .rounded)).tracking(-0.5).foregroundStyle(CartinhaColor.ink)
                    Text("Seu espaço, do seu jeito.").font(.system(size: 14)).foregroundStyle(CartinhaColor.secondary)
                }.padding(.top, 12)
                HStack(spacing: 14) {
                    AvatarView(index: chosenAvatar, size: 58)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Marina Lima").font(.system(size: 17, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                        Text("@marina.lima").font(.system(size: 13)).foregroundStyle(CartinhaColor.secondary)
                    }
                    Spacer()
                    Button("Editar") { chosenAvatar = (chosenAvatar + 1) % AvatarView.palette.count }
                        .font(.system(size: 13, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen)
                }.padding(16).background(CartinhaColor.canvas, in: RoundedRectangle(cornerRadius: 18))

                settingsGroup("SUA CONTA") {
                    SettingsRow(icon: "person.crop.circle", title: "Nome de usuário", detail: "@marina.lima")
                    SettingsRow(icon: "link", title: "Link pessoal", detail: "cartinha.app/@marina.lima")
                    SettingsRow(icon: "photo", title: "Avatar", detail: "Escolha sua aparência", action: { chosenAvatar = (chosenAvatar + 1) % AvatarView.palette.count })
                }
                settingsGroup("PRIVACIDADE") {
                    ToggleRow(icon: "envelope.badge", title: "Receber cartinhas", isOn: $acceptingMessages)
                    ToggleRow(icon: "bell", title: "Notificações", isOn: $notificationsOn)
                    SettingsRow(icon: "location", title: "Localização", detail: "Desativada")
                    SettingsRow(icon: "hand.raised", title: "Bloqueios e denúncias", detail: "Gerenciar")
                }
                settingsGroup("SOBRE") {
                    SettingsRow(icon: "doc.text", title: "Termos de uso", detail: "")
                    SettingsRow(icon: "lock.shield", title: "Política de privacidade", detail: "")
                }
                Text("A sua localização exata nunca aparece no mapa público.")
                    .font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary).frame(maxWidth: .infinity).multilineTextAlignment(.center)
                Spacer(minLength: 100)
            }.padding(.horizontal, 22)
        }.background(.white)
    }

    private func settingsGroup<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.system(size: 10, weight: .bold)).tracking(1.1).foregroundStyle(CartinhaColor.secondary).padding(.leading, 4)
            VStack(spacing: 0, content: content).padding(.horizontal, 13).background(.white, in: RoundedRectangle(cornerRadius: 17))
                .overlay(RoundedRectangle(cornerRadius: 17).stroke(CartinhaColor.line, lineWidth: 1))
        }
    }

    private var bottomBar: some View {
        HStack(spacing: 0) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button { withAnimation(.easeInOut(duration: 0.18)) { selectedTab = tab } } label: {
                    VStack(spacing: 5) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: selectedTab == tab ? tab.symbol + ".fill" : tab.symbol)
                                .font(.system(size: 19, weight: selectedTab == tab ? .semibold : .regular))
                                .frame(width: 34, height: 23)
                            if tab == .messages && selectedTab != .messages {
                                Circle().fill(CartinhaColor.emerald).frame(width: 7, height: 7).offset(x: -2, y: -1)
                            }
                        }
                        Text(tab.rawValue).font(.system(size: 10, weight: selectedTab == tab ? .semibold : .medium))
                    }
                    .foregroundStyle(selectedTab == tab ? CartinhaColor.deepGreen : CartinhaColor.secondary)
                    .frame(maxWidth: .infinity).contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 25)
        .background(.regularMaterial)
        .overlay(alignment: .top) { Rectangle().fill(CartinhaColor.line.opacity(0.75)).frame(height: 0.5) }
    }
}

private struct EnvelopeMark: View {
    var size: CGFloat = 28
    var color: Color = CartinhaColor.emerald
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.17, style: .continuous)
                .stroke(color, style: StrokeStyle(lineWidth: max(1.8, size * 0.075), lineCap: .round, lineJoin: .round))
                .frame(width: size, height: size * 0.72)
            Path { path in
                path.move(to: CGPoint(x: size * 0.08, y: size * 0.13))
                path.addLine(to: CGPoint(x: size * 0.5, y: size * 0.47))
                path.addLine(to: CGPoint(x: size * 0.92, y: size * 0.13))
            }.stroke(color, style: StrokeStyle(lineWidth: max(1.8, size * 0.075), lineCap: .round, lineJoin: .round))
        }.frame(width: size, height: size * 0.8)
    }
}

private struct AvatarView: View {
    static let palette: [Color] = [Color(red: 0.84, green: 0.94, blue: 0.89), Color(red: 0.89, green: 0.91, blue: 0.97), Color(red: 0.98, green: 0.90, blue: 0.84), Color(red: 0.95, green: 0.88, blue: 0.92)]
    let index: Int
    let size: CGFloat
    var body: some View {
        ZStack {
            Circle().fill(Self.palette[index % Self.palette.count])
            Image(systemName: "person.fill")
                .font(.system(size: size * 0.43, weight: .regular))
                .foregroundStyle(CartinhaColor.deepGreen.opacity(0.80))
        }.frame(width: size, height: size).overlay(Circle().stroke(.white, lineWidth: 2))
            .accessibilityLabel("Avatar de Marina")
    }
}

private struct StatCard: View {
    let value: String
    let label: String
    let symbol: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 16, weight: .medium)).foregroundStyle(CartinhaColor.deepGreen)
            Text(value).font(.system(size: 22, weight: .semibold, design: .rounded)).foregroundStyle(CartinhaColor.ink)
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(CartinhaColor.secondary).lineLimit(1).minimumScaleFactor(0.8)
        }.frame(maxWidth: .infinity, alignment: .leading).padding(13)
            .background(CartinhaColor.canvas.opacity(0.8), in: RoundedRectangle(cornerRadius: 16))
    }
}

private struct EnvelopePin: View {
    let color: Color
    var body: some View {
        ZStack {
            Circle().fill(color.opacity(0.13)).frame(width: 45, height: 45)
            Circle().fill(.white).frame(width: 34, height: 34).shadow(color: .black.opacity(0.13), radius: 6, y: 2)
            EnvelopeMark(size: 17, color: color)
        }
    }
}

private struct LetterCard: View {
    let letter: Letter
    let onOpen: () -> Void
    let onShare: () -> Void
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button(action: onOpen) {
                HStack(alignment: .top, spacing: 12) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 14).fill(letter.read ? CartinhaColor.canvas : CartinhaColor.emerald.opacity(0.10)).frame(width: 46, height: 46)
                        EnvelopeMark(size: 21, color: letter.read ? CartinhaColor.secondary : CartinhaColor.deepGreen)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        HStack(alignment: .firstTextBaseline) {
                            Text("Mensagem anônima").font(.system(size: 14, weight: letter.read ? .medium : .semibold)).foregroundStyle(CartinhaColor.ink).lineLimit(1)
                            Spacer(minLength: 4)
                            Text(letter.date).font(.system(size: 10)).foregroundStyle(CartinhaColor.secondary).lineLimit(1)
                        }
                        Text(letter.preview).font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary).lineLimit(2).multilineTextAlignment(.leading)
                        HStack(spacing: 5) {
                            Circle().fill(letter.state == "Entregue" || letter.state == "Respondida" ? CartinhaColor.emerald : Color.orange).frame(width: 6, height: 6)
                            Text(letter.state).font(.system(size: 10, weight: .medium)).foregroundStyle(CartinhaColor.secondary)
                            Spacer()
                            if !letter.read { Text("NOVA").font(.system(size: 9, weight: .bold)).tracking(0.7).foregroundStyle(CartinhaColor.deepGreen) }
                        }.padding(.top, 1)
                    }
                }
                .contentShape(Rectangle())
            }.buttonStyle(.plain)
            Button(action: onShare) {
                Label("Compartilhar nos Stories", systemImage: "camera")
                    .font(.system(size: 12, weight: .semibold)).foregroundStyle(CartinhaColor.deepGreen)
                    .frame(maxWidth: .infinity).frame(height: 39)
                    .background(CartinhaColor.emerald.opacity(0.08), in: RoundedRectangle(cornerRadius: 12))
            }.buttonStyle(.plain)
        }
        .padding(14).background(.white, in: RoundedRectangle(cornerRadius: 19))
        .overlay(RoundedRectangle(cornerRadius: 19).stroke(CartinhaColor.line, lineWidth: 1))
    }
}

private struct SettingsRow: View {
    let icon: String
    let title: String
    let detail: String
    var action: (() -> Void)? = nil
    var body: some View {
        Button { action?() } label: {
            HStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 16)).foregroundStyle(CartinhaColor.deepGreen).frame(width: 23)
                Text(title).font(.system(size: 14, weight: .medium)).foregroundStyle(CartinhaColor.ink)
                Spacer()
                if !detail.isEmpty { Text(detail).font(.system(size: 11)).foregroundStyle(CartinhaColor.secondary).lineLimit(1) }
                Image(systemName: "chevron.right").font(.system(size: 10, weight: .semibold)).foregroundStyle(CartinhaColor.secondary.opacity(0.7))
            }.frame(minHeight: 48)
        }.buttonStyle(.plain)
    }
}

private struct ToggleRow: View {
    let icon: String
    let title: String
    @Binding var isOn: Bool
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 16)).foregroundStyle(CartinhaColor.deepGreen).frame(width: 23)
            Text(title).font(.system(size: 14, weight: .medium)).foregroundStyle(CartinhaColor.ink)
            Spacer()
            Toggle(title, isOn: $isOn).labelsHidden().tint(CartinhaColor.emerald)
        }.frame(minHeight: 51)
    }
}

private struct ComposeSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @State private var anonymous = true
    @State private var sent = false
    private let limit = 500
    var body: some View {
        NavigationStack {
            Group {
                if sent {
                    VStack(spacing: 18) {
                        ZStack {
                            Circle().fill(CartinhaColor.emerald.opacity(0.10)).frame(width: 94, height: 94)
                            EnvelopeMark(size: 43, color: CartinhaColor.deepGreen)
                        }
                        Text("Prontinho!").font(.system(size: 25, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                        Text("Sua cartinha está a caminho.").font(.system(size: 15)).foregroundStyle(CartinhaColor.secondary)
                        Button("Concluir") { dismiss() }.font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 52).background(CartinhaColor.emerald, in: RoundedRectangle(cornerRadius: 15)).padding(.top, 12)
                    }.padding(28)
                } else {
                    VStack(alignment: .leading, spacing: 20) {
                        VStack(alignment: .leading, spacing: 7) {
                            Text("Deixe uma cartinha.").font(.system(size: 27, weight: .semibold, design: .rounded)).foregroundStyle(CartinhaColor.ink)
                            Text("Escreva algo que você gostaria de dizer.").font(.system(size: 14)).foregroundStyle(CartinhaColor.secondary)
                        }.padding(.top, 15)
                        Text("PARA @MARINA.LIMA").font(.system(size: 10, weight: .bold)).tracking(1).foregroundStyle(CartinhaColor.secondary)
                        ZStack(alignment: .topLeading) {
                            if text.isEmpty { Text("Escreva sua mensagem aqui...").foregroundStyle(CartinhaColor.secondary.opacity(0.8)).padding(.horizontal, 5).padding(.vertical, 8) }
                            TextEditor(text: $text).scrollContentBackground(.hidden).frame(minHeight: 180).onChange(of: text) { _, value in if value.count > limit { text = String(value.prefix(limit)) } }
                        }
                        .padding(12).background(CartinhaColor.canvas, in: RoundedRectangle(cornerRadius: 16))
                        Text("\(text.count)/\(limit)").font(.system(size: 11)).foregroundStyle(CartinhaColor.secondary).frame(maxWidth: .infinity, alignment: .trailing).padding(.top, -16)
                        Toggle(isOn: $anonymous) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text("Enviar anonimamente").font(.system(size: 14, weight: .medium)).foregroundStyle(CartinhaColor.ink)
                                Text("Seu nome não será compartilhado.").font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary)
                            }
                        }.tint(CartinhaColor.emerald)
                        Spacer()
                        Button { withAnimation(.easeInOut) { sent = true } } label: {
                            Text("Enviar cartinha").font(.system(size: 16, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 54).background(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? CartinhaColor.emerald.opacity(0.5) : CartinhaColor.emerald, in: RoundedRectangle(cornerRadius: 16))
                        }.buttonStyle(.plain).disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }.padding(22)
                }
            }
            .background(.white)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { Button("Fechar") { dismiss() }.foregroundStyle(CartinhaColor.deepGreen) }
                ToolbarItem(placement: .principal) { HStack(spacing: 7) { EnvelopeMark(size: 16); Text("CARTINHA").font(.system(size: 12, weight: .bold)).tracking(1) }.foregroundStyle(CartinhaColor.ink) }
            }
        }.presentationDetents([.large]).presentationDragIndicator(.visible)
    }
}

private struct StoryPreviewSheet: View {
    @Environment(\.dismiss) private var dismiss
    let letter: Letter
    @State private var renderedImage: UIImage?
    @State private var showAppIDAlert = false
    @State private var showShareSheet = false
    @State private var showInstagramMissingAlert = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Prévia do seu Story")
                    .font(.system(size: 22, weight: .semibold, design: .rounded)).foregroundStyle(CartinhaColor.ink)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Text("A mensagem aparece sem identificar quem enviou. Confira o conteúdo antes de publicar.")
                    .font(.system(size: 13)).foregroundStyle(CartinhaColor.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                StoryArtwork(letter: letter)
                    .aspectRatio(9/16, contentMode: .fit)
                    .frame(maxHeight: 480)
                    .clipShape(RoundedRectangle(cornerRadius: 22))
                    .shadow(color: .black.opacity(0.1), radius: 15, y: 6)
                Button(action: shareToInstagram) {
                    Label("Compartilhar no Instagram", systemImage: "camera")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                        .frame(maxWidth: .infinity).frame(height: 52)
                        .background(CartinhaColor.emerald, in: RoundedRectangle(cornerRadius: 15))
                }.buttonStyle(.plain)
                Text("O Instagram abre para você revisar e publicar.")
                    .font(.system(size: 11)).foregroundStyle(CartinhaColor.secondary)
                Spacer(minLength: 0)
            }
            .padding(20).background(.white)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button("Fechar") { dismiss() }.foregroundStyle(CartinhaColor.deepGreen) }
            }
            .onAppear(perform: renderArtwork)
            .alert("Configure o compartilhamento", isPresented: $showAppIDAlert) {
                Button("Compartilhar imagem") { showShareSheet = true }
                Button("Agora não", role: .cancel) { }
            } message: {
                Text("Para abrir direto nos Stories, adicione o Facebook App ID do Cartinha em FACEBOOK_APP_ID no Xcode. Sem esse ID, você ainda pode compartilhar a imagem pela folha do iOS.")
            }
            .alert("Instagram não encontrado", isPresented: $showInstagramMissingAlert) {
                Button("Compartilhar imagem") { showShareSheet = true }
                Button("Cancelar", role: .cancel) { }
            } message: {
                Text("Instale o Instagram para abrir o compositor de Stories. Você também pode compartilhar a imagem por outro app.")
            }
            .sheet(isPresented: $showShareSheet) {
                if let renderedImage { ActivityShareSheet(items: [renderedImage]) }
            }
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
    }

    @MainActor private func renderArtwork() {
        let renderer = ImageRenderer(content: StoryArtwork(letter: letter).frame(width: 360, height: 640))
        renderer.scale = 3
        renderedImage = renderer.uiImage
    }

    private func shareToInstagram() {
        guard let renderedImage,
              let imageData = renderedImage.pngData() else { return }
        let appID = Bundle.main.object(forInfoDictionaryKey: "FacebookAppID") as? String ?? ""
        guard !appID.isEmpty, !appID.contains("$") else {
            showAppIDAlert = true
            return
        }
        guard let url = URL(string: "instagram-stories://share?source_application=\(appID)"),
              UIApplication.shared.canOpenURL(url) else {
            showInstagramMissingAlert = true
            return
        }
        UIPasteboard.general.setItems(
            [["com.instagram.sharedSticker.backgroundImage": imageData]],
            options: [.expirationDate: Date().addingTimeInterval(300)]
        )
        UIApplication.shared.open(url)
    }
}

private struct StoryArtwork: View {
    let letter: Letter
    private var storyText: String {
        guard letter.preview.count > 210 else { return letter.preview }
        return String(letter.preview.prefix(207)) + "…"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                EnvelopeMark(size: 21, color: CartinhaColor.deepGreen)
                Text("CARTINHA").font(.system(size: 12, weight: .bold)).tracking(1.5).foregroundStyle(CartinhaColor.ink)
                Spacer()
                Text("ANÔNIMA").font(.system(size: 9, weight: .bold)).tracking(1).foregroundStyle(CartinhaColor.deepGreen)
                    .padding(.horizontal, 9).padding(.vertical, 6).background(.white.opacity(0.8), in: Capsule())
            }
            Spacer(minLength: 24)
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: "quote.opening").font(.system(size: 23, weight: .medium)).foregroundStyle(CartinhaColor.emerald)
                Text(storyText).font(.system(size: 22, weight: .medium, design: .rounded)).foregroundStyle(CartinhaColor.ink)
                    .lineSpacing(5).lineLimit(9).minimumScaleFactor(0.72).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Circle().fill(CartinhaColor.emerald).frame(width: 6, height: 6)
                    Text("Uma mensagem anônima").font(.system(size: 11, weight: .medium)).foregroundStyle(CartinhaColor.secondary)
                }
            }
            .padding(22).frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 24))
            Spacer(minLength: 24)
            VStack(spacing: 8) {
                Text("Quer me deixar uma cartinha?").font(.system(size: 14, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                Text("cartinha.app/@marina.lima").font(.system(size: 12, weight: .medium, design: .rounded)).foregroundStyle(CartinhaColor.deepGreen)
                Text("Palavras anônimas, com carinho.").font(.system(size: 10)).foregroundStyle(CartinhaColor.secondary).padding(.top, 4)
            }
            .frame(maxWidth: .infinity)
            .padding(.bottom, 6)
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.93, green: 0.97, blue: 0.95))
    }
}

private struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) { }
}

private struct LetterDetail: View {
    @Environment(\.dismiss) private var dismiss
    let letter: Letter
    @State private var reply = false
    var body: some View {
        NavigationStack {
            VStack(spacing: 22) {
                ZStack {
                    Circle().fill(CartinhaColor.emerald.opacity(0.10)).frame(width: 82, height: 82)
                    EnvelopeMark(size: 36, color: CartinhaColor.deepGreen)
                }.padding(.top, 25)
                VStack(spacing: 7) {
                    Text("Uma cartinha anônima").font(.system(size: 21, weight: .semibold)).foregroundStyle(CartinhaColor.ink)
                    Text(letter.date).font(.system(size: 13)).foregroundStyle(CartinhaColor.secondary)
                }
                Text(letter.preview).font(.system(size: 18, weight: .regular, design: .rounded)).foregroundStyle(CartinhaColor.ink).lineSpacing(7).multilineTextAlignment(.center)
                    .padding(22).frame(maxWidth: .infinity).background(CartinhaColor.canvas, in: RoundedRectangle(cornerRadius: 20))
                Button { reply = true } label: {
                    Label("Enviar resposta", systemImage: "arrowshape.turn.up.left")
                        .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 52).background(CartinhaColor.emerald, in: RoundedRectangle(cornerRadius: 15))
                }.buttonStyle(.plain)
                Text("A identidade de quem escreveu permanece privada.").font(.system(size: 12)).foregroundStyle(CartinhaColor.secondary).multilineTextAlignment(.center)
                Spacer()
            }.padding(.horizontal, 23).background(.white)
                .navigationTitle("Cartinha").navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Fechar") { dismiss() }.foregroundStyle(CartinhaColor.deepGreen) } }
                .sheet(isPresented: $reply) { ComposeSheet() }
        }
    }
}

private enum Mapping {
    static let cityRegion = MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: -23.5572, longitude: -46.6470), span: MKCoordinateSpan(latitudeDelta: 0.035, longitudeDelta: 0.035))
    static let routeOne = [
        CLLocationCoordinate2D(latitude: -23.5501, longitude: -46.6555),
        CLLocationCoordinate2D(latitude: -23.5524, longitude: -46.6529),
        CLLocationCoordinate2D(latitude: -23.5541, longitude: -46.6514),
        CLLocationCoordinate2D(latitude: -23.5547, longitude: -46.6475),
        CLLocationCoordinate2D(latitude: -23.5577, longitude: -46.6448),
        CLLocationCoordinate2D(latitude: -23.5595, longitude: -46.6411)
    ]
    static let routeTwo = [
        CLLocationCoordinate2D(latitude: -23.5621, longitude: -46.6515),
        CLLocationCoordinate2D(latitude: -23.5593, longitude: -46.6501),
        CLLocationCoordinate2D(latitude: -23.5572, longitude: -46.6476),
        CLLocationCoordinate2D(latitude: -23.5547, longitude: -46.6475),
        CLLocationCoordinate2D(latitude: -23.5521, longitude: -46.6445),
        CLLocationCoordinate2D(latitude: -23.5504, longitude: -46.6416)
    ]
}

private extension Image {
    func mapControlButton() -> some View {
        self.font(.system(size: 15, weight: .medium)).foregroundStyle(CartinhaColor.ink)
            .frame(width: 39, height: 39).background(.white, in: Circle())
            .overlay(Circle().stroke(CartinhaColor.line, lineWidth: 1)).shadow(color: .black.opacity(0.04), radius: 5, y: 2)
    }
}
