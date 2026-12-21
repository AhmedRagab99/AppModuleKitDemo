import Foundation
import ModuleKit
import NetworkingModule

/// The demo telecom server, running in-process behind `StubTransport`.
enum TelecomBackend {
    static func install(on server: StubTransport) {
        server.on(.get, "/plans") { _ in .json(plans) }
    }

    static let plans: [TelecomPlanModel] = [
        .init(id: "t-1", name: "Starter 10 GB", price: 15, dataGB: 10, minutes: 300, validityDays: 30, highlights: ["5G", "EU roaming"], systemImage: "antenna.radiowaves.left.and.right", isPopular: false),
        .init(id: "t-2", name: "Plus 50 GB", price: 30, dataGB: 50, minutes: 1_000, validityDays: 30, highlights: ["5G", "Hotspot", "EU roaming"], systemImage: "wifi", isPopular: true),
        .init(id: "t-3", name: "Unlimited", price: 55, dataGB: 999, minutes: 5_000, validityDays: 30, highlights: ["5G+", "100 GB hotspot", "Global roaming"], systemImage: "infinity", isPopular: false),
        .init(id: "t-4", name: "Travel Pass", price: 9, dataGB: 3, minutes: 60, validityDays: 7, highlights: ["150 countries", "No contract"], systemImage: "airplane", isPopular: false),
    ]
}
