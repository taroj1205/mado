enum UpdatePhase {
    case checking
    case downloading(UpdateOffer, fraction: Double?)
    case found(UpdateOffer)
    case idle
    case installing(UpdateOffer)
    case message(String, detail: String)
    case preparing(UpdateOffer, fraction: Double?)
    case ready(UpdateOffer)

    var isWaiting: Bool {
        switch self {
        case .found, .ready: true
        default: false
        }
    }
}
