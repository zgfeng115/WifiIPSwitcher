import Foundation
import Combine

class AppSettings: ObservableObject, Codable {
    @Published var unknownNetworkMode: NetworkMode = .dhcp
    @Published var networkInterface: String = "Wi-Fi"
    @Published var autoApply: Bool = true
    @Published var hasCompletedOnboarding: Bool = false
    @Published var launchAtLogin: Bool = false

    private static let fileURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WiFiSwitcher")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("settings.json")
    }()

    enum CodingKeys: String, CodingKey {
        case unknownNetworkMode, networkInterface, autoApply, hasCompletedOnboarding, launchAtLogin
    }

    init() {}

    required init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        unknownNetworkMode = try c.decodeIfPresent(NetworkMode.self, forKey: .unknownNetworkMode) ?? .dhcp
        networkInterface = try c.decodeIfPresent(String.self, forKey: .networkInterface) ?? "Wi-Fi"
        autoApply = try c.decodeIfPresent(Bool.self, forKey: .autoApply) ?? true
        hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
        launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? false
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(unknownNetworkMode, forKey: .unknownNetworkMode)
        try c.encode(networkInterface, forKey: .networkInterface)
        try c.encode(autoApply, forKey: .autoApply)
        try c.encode(hasCompletedOnboarding, forKey: .hasCompletedOnboarding)
        try c.encode(launchAtLogin, forKey: .launchAtLogin)
    }

    static func load() -> AppSettings {
        if let data = try? Data(contentsOf: fileURL),
           let settings = try? JSONDecoder().decode(AppSettings.self, from: data) {
            return settings
        }
        return AppSettings()
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            try? data.write(to: AppSettings.fileURL)
        }
    }
}
