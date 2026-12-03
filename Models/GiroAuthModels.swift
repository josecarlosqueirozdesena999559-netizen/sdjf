import Foundation

enum GiroAccountRole: String, Codable, CaseIterable, Identifiable {
    case cyclist
    case store

    var id: String { rawValue }

    var title: String {
        switch self {
        case .cyclist: return "Ciclista"
        case .store: return "Loja ou comércio"
        }
    }

    var subtitle: String {
        switch self {
        case .cyclist: return "Faça entregas locais de bike com 100% do valor"
        case .store: return "Chame ciclistas para entregar pedidos da sua loja"
        }
    }

    var assetIconName: String {
        switch self {
        case .cyclist: return "illo_bike"
        case .store: return "illo_store"
        }
    }
}

enum GiroVerificationStatus: String, Codable, Equatable {
    case pendingAnalysis = "em_analise"
    case approved = "aprovado"
    case rejected = "reprovado"

    var label: String {
        switch self {
        case .pendingAnalysis: return "Em análise"
        case .approved: return "Aprovado"
        case .rejected: return "Reprovado"
        }
    }
}

enum GiroBikeType: String, CaseIterable, Identifiable, Codable {
    case urbana = "Bicicleta urbana"
    case mtb = "Mountain Bike (MTB)"
    case speed = "Speed / Road"
    case eletrica = "Bicicleta elétrica (E-bike)"
    case cargueira = "Cargueira / Dobrável"

    var id: String { rawValue }

    var subtitle: String {
        switch self {
        case .urbana: return "Passeio, aro 26/29 para ruas da cidade"
        case .mtb: return "Suspensão e pneus reforçados"
        case .speed: return "Leve e rápida para trechos longos"
        case .eletrica: return "Assistência elétrica no pedal"
        case .cargueira: return "Com bagageiro ou quadro compacto"
        }
    }
}

struct GiroBikeColorOption: Identifiable, Hashable {
    let name: String
    let hex: UInt32

    var id: String { name }

    static let presets: [GiroBikeColorOption] = [
        .init(name: "Preta", hex: 0x1F2421),
        .init(name: "Branca", hex: 0xF4F6F4),
        .init(name: "Prata", hex: 0x9CA3AF),
        .init(name: "Azul", hex: 0x3B82F6),
        .init(name: "Vermelha", hex: 0xEF4444),
        .init(name: "Verde", hex: 0x22C55E),
        .init(name: "Amarela", hex: 0xEAB308),
        .init(name: "Laranja", hex: 0xF97316)
    ]
}

enum GiroAuthRoute: Equatable {
    case welcome
    case loginContact
    case loginPassword
    case registerRole
    case registerStoreName
    case registerName
    case registerDocument
    case registerBikeType
    case registerBikeColor
    case registerBikePhoto
    case registerFacialPhoto
    case registerStoreAddress
    case registerContact
    case registerPassword
    case analysisPending
    case permissionLocation(isNewAccount: Bool)
    case permissionNotifications(isNewAccount: Bool)
    case storeHome
    case driverHome
}

struct GiroLocalAccount: Codable, Identifiable {
    let id: UUID
    let role: GiroAccountRole
    var name: String
    var storeName: String?
    let document: String
    var storeAddress: String?
    let contact: String
    var password: String
    let createdAt: Date
    var bikeType: String?
    var bikeColor: String?
    var bikePhotoData: Data?
    var facialPhotoData: Data?
    var verificationStatus: GiroVerificationStatus
    var rejectionReason: String?
    var blockedUntil: Date?
    var backendUserId: Int?
    var rating: Double?

    init(
        id: UUID,
        role: GiroAccountRole,
        name: String,
        storeName: String?,
        document: String,
        storeAddress: String?,
        contact: String,
        password: String,
        createdAt: Date,
        bikeType: String? = nil,
        bikeColor: String? = nil,
        bikePhotoData: Data? = nil,
        facialPhotoData: Data? = nil,
        verificationStatus: GiroVerificationStatus = .approved,
        rejectionReason: String? = nil,
        blockedUntil: Date? = nil,
        backendUserId: Int? = nil,
        rating: Double? = nil
    ) {
        self.id = id
        self.role = role
        self.name = name
        self.storeName = storeName
        self.document = document
        self.storeAddress = storeAddress
        self.contact = contact
        self.password = password
        self.createdAt = createdAt
        self.bikeType = bikeType
        self.bikeColor = bikeColor
        self.bikePhotoData = bikePhotoData
        self.facialPhotoData = facialPhotoData
        self.verificationStatus = verificationStatus
        self.rejectionReason = rejectionReason
        self.blockedUntil = blockedUntil
        self.backendUserId = backendUserId
        self.rating = rating
    }

    private enum CodingKeys: String, CodingKey {
        case id, role, name, storeName, document, storeAddress, contact, password, createdAt
        case bikeType, bikeColor, bikePhotoData, facialPhotoData, verificationStatus
        case rejectionReason, blockedUntil, backendUserId
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        role = try c.decode(GiroAccountRole.self, forKey: .role)
        name = try c.decode(String.self, forKey: .name)
        storeName = try c.decodeIfPresent(String.self, forKey: .storeName)
        document = try c.decode(String.self, forKey: .document)
        storeAddress = try c.decodeIfPresent(String.self, forKey: .storeAddress)
        contact = try c.decode(String.self, forKey: .contact)
        password = try c.decode(String.self, forKey: .password)
        createdAt = try c.decode(Date.self, forKey: .createdAt)
        bikeType = try c.decodeIfPresent(String.self, forKey: .bikeType)
        bikeColor = try c.decodeIfPresent(String.self, forKey: .bikeColor)
        bikePhotoData = try c.decodeIfPresent(Data.self, forKey: .bikePhotoData)
        facialPhotoData = try c.decodeIfPresent(Data.self, forKey: .facialPhotoData)
        verificationStatus = try c.decodeIfPresent(GiroVerificationStatus.self, forKey: .verificationStatus) ?? .approved
        rejectionReason = try c.decodeIfPresent(String.self, forKey: .rejectionReason)
        blockedUntil = try c.decodeIfPresent(Date.self, forKey: .blockedUntil)
        backendUserId = try c.decodeIfPresent(Int.self, forKey: .backendUserId)
    }
}
