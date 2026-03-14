import Foundation

enum NetworkMode: String, Codable, CaseIterable {
    case dhcp = "DHCP"
    case manual = "手动 IP"
}

struct WiFiProfile: Codable, Identifiable {
    var id: UUID = UUID()
    var ssid: String
    var mode: NetworkMode
    var ipAddress: String?
    var subnetMask: String?
    var gateway: String?
    var dnsServers: [String] = []

    var displayMode: String {
        switch mode {
        case .dhcp: return "DHCP"
        case .manual: return "手动 IP · \(ipAddress ?? "")"
        }
    }
}
