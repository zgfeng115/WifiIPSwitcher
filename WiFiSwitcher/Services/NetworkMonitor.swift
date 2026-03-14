import Foundation
import CoreWLAN
import CoreLocation
import UserNotifications
import Combine

class NetworkMonitor: NSObject, ObservableObject, CWEventDelegate, CLLocationManagerDelegate {
    static let shared = NetworkMonitor()

    @Published var currentSSID: String? = nil
    @Published var isMonitoring: Bool = false
    @Published var cachedNetworkInfo: NetworkManager.CurrentNetworkInfo? = nil

    private var wifiClient: CWWiFiClient?
    private var locationManager: CLLocationManager?
    private var profileStore: ProfileStore?
    private var settings: AppSettings?
    private var applyTask: DispatchWorkItem?

    override init() {
        super.init()
        // Start location manager immediately so permission prompt happens early
        locationManager = CLLocationManager()
        locationManager?.delegate = self
    }

    func start(profileStore: ProfileStore, settings: AppSettings) {
        self.profileStore = profileStore
        self.settings = settings

        locationManager?.requestAlwaysAuthorization()

        setupWiFiMonitoring()
        updateCurrentSSID()
        isMonitoring = true
    }

    func stop() {
        try? wifiClient?.stopMonitoringAllEvents()
        isMonitoring = false
    }

    private func setupWiFiMonitoring() {
        wifiClient = CWWiFiClient.shared()
        wifiClient?.delegate = self
        do {
            try wifiClient?.startMonitoringEvent(with: .ssidDidChange)
        } catch {
            print("WiFi monitoring start failed: \(error)")
        }
    }

    func updateCurrentSSID() {
        let ssid = CWWiFiClient.shared().interface()?.ssid()
        DispatchQueue.main.async {
            self.currentSSID = ssid
            self.cachedNetworkInfo = nil
        }
        // 后台 prefetch 已移除 — openAddEditor 每次自己 fetch
    }

    // MARK: - CWEventDelegate

    func ssidDidChangeForWiFiInterface(withName interfaceName: String) {
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            self.updateCurrentSSID()
            self.handleSSIDChange()
        }
    }

    private func handleSSIDChange() {
        guard let settings = settings, settings.autoApply else { return }

        applyTask?.cancel()
        let task = DispatchWorkItem { [weak self] in
            self?.applyProfileForCurrentSSID()
        }
        applyTask = task
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0, execute: task)
    }

    func applyProfileForCurrentSSID() {
        guard let settings = settings, let profileStore = profileStore else { return }
        let interface = settings.networkInterface

        if let ssid = currentSSID, let profile = profileStore.profile(for: ssid) {
            let success = NetworkManager.shared.apply(profile: profile, interface: interface)
            sendNotification(ssid: ssid, profile: profile, success: success)
        } else if let ssid = currentSSID {
            let fallback = WiFiProfile(ssid: ssid, mode: settings.unknownNetworkMode)
            let success = NetworkManager.shared.apply(profile: fallback, interface: interface)
            sendNotification(ssid: ssid, profile: fallback, success: success)
        }
    }

    private func sendNotification(ssid: String, profile: WiFiProfile, success: Bool) {
        let content = UNMutableNotificationContent()
        content.title = "WiFiSwitcher"
        content.body = success
            ? "已连接 \(ssid)，切换为 \(profile.mode.rawValue)"
            : "已连接 \(ssid)，配置切换失败"
        let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    // MARK: - CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        updateCurrentSSID()
    }
}
