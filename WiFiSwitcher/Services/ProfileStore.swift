import Foundation
import Combine

class ProfileStore: ObservableObject {
    @Published var profiles: [WiFiProfile] = []

    private static let fileURL: URL = {
        let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("WiFiSwitcher")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("profiles.json")
    }()

    init() {
        load()
    }

    func load() {
        guard let data = try? Data(contentsOf: ProfileStore.fileURL),
              let decoded = try? JSONDecoder().decode([WiFiProfile].self, from: data) else { return }
        profiles = decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(profiles) {
            try? data.write(to: ProfileStore.fileURL)
        }
    }

    func profile(for ssid: String) -> WiFiProfile? {
        profiles.first { $0.ssid.lowercased() == ssid.lowercased() }
    }

    func add(_ profile: WiFiProfile) {
        if let idx = profiles.firstIndex(where: { $0.ssid.lowercased() == profile.ssid.lowercased() }) {
            profiles[idx] = profile
        } else {
            profiles.append(profile)
        }
        save()
    }

    func update(_ profile: WiFiProfile) {
        if let idx = profiles.firstIndex(where: { $0.id == profile.id }) {
            profiles[idx] = profile
            save()
        }
    }

    func delete(_ profile: WiFiProfile) {
        profiles.removeAll { $0.id == profile.id }
        save()
    }
}
