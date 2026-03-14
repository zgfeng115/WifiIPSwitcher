import SwiftUI

struct StatusView: View {
    @ObservedObject var monitor: NetworkMonitor
    @ObservedObject var store: ProfileStore
    @ObservedObject var settings: AppSettings

    @State private var showingAddSheet = false
    @State private var freshNetworkInfo: NetworkManager.CurrentNetworkInfo? = nil
    @State private var editingProfile: WiFiProfile? = nil
    @State private var showingSettings = false
    @State private var applyStatus: String? = nil
    @State private var showClearAll = false

    var body: some View {
        VStack(spacing: 0) {
            currentStatusSection
            Divider()
            actionButtons
            Divider()
            profileListSection
            Divider()
            footerSection
        }
        .frame(width: 300)
        .sheet(isPresented: $showingAddSheet) {
            ProfileEditorView(store: store, prefillSSID: monitor.currentSSID ?? "",
                              existingProfile: nil, currentNetworkInfo: $freshNetworkInfo)
        }
        .sheet(item: $editingProfile) { profile in
            ProfileEditorView(store: store, prefillSSID: "", existingProfile: profile,
                              currentNetworkInfo: .constant(nil))
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView(settings: settings)
        }
    }

    // MARK: - Current Status

    private var currentStatusSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(monitor.currentSSID != nil ? Color.green : Color.gray)
                    .frame(width: 8, height: 8)
                Text(monitor.currentSSID != nil ? "已连接" : "未连接")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
            }
            if let ssid = monitor.currentSSID {
                Text(ssid).font(.headline)
                if let profile = store.profile(for: ssid) {
                    Text(profile.displayMode)
                        .font(.caption).foregroundColor(.secondary)
                } else {
                    Text("未配置 — 将使用 \(settings.unknownNetworkMode.rawValue)")
                        .font(.caption).foregroundColor(.orange)
                }
            } else {
                Text("无 WiFi 连接")
                    .font(.subheadline).foregroundColor(.secondary)
            }

            if let status = applyStatus {
                Text(status).font(.caption2).foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Action Buttons

    private var actionButtons: some View {
        HStack(spacing: 8) {
            Button("立即应用") { applyNow() }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(monitor.currentSSID == nil)

            Button("重新检测") { monitor.updateCurrentSSID() }
                .buttonStyle(.bordered)
                .controlSize(.small)
        }
        .padding(8)
    }

    // MARK: - Profile List

    private var profileListSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text("已配置的网络 (\(store.profiles.count))")
                    .font(.caption).foregroundColor(.secondary)
                Spacer()
                if !store.profiles.isEmpty {
                    Button("清除全部") { showClearAll = true }
                        .font(.caption)
                        .foregroundColor(.red)
                        .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
            .padding(.bottom, 4)

            if store.profiles.isEmpty {
                Text("暂无配置，点击下方添加当前网络")
                    .font(.caption).foregroundColor(.secondary)
                    .padding(.horizontal, 12).padding(.bottom, 8)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(store.profiles) { profile in
                            profileRow(profile)
                            if profile.id != store.profiles.last?.id {
                                Divider().padding(.leading, 12)
                            }
                        }
                    }
                }
                .frame(maxHeight: 180)
            }

            Divider()

            Button(action: openAddEditor) {
                Label("添加网络配置", systemImage: "plus.circle")
                    .font(.subheadline)
            }
            .buttonStyle(.plain)
            .foregroundColor(.accentColor)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
        .confirmationDialog("清除全部配置？", isPresented: $showClearAll, titleVisibility: .visible) {
            Button("清除全部", role: .destructive) {
                store.profiles.removeAll()
                store.save()
            }
            Button("取消", role: .cancel) {}
        }
    }

    private func profileRow(_ profile: WiFiProfile) -> some View {
        HStack(spacing: 8) {
            // Active indicator
            if monitor.currentSSID?.lowercased() == profile.ssid.lowercased() {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.accentColor)
                    .font(.caption)
            } else {
                Image(systemName: "circle")
                    .foregroundColor(.clear)
                    .font(.caption)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(profile.ssid).font(.subheadline).lineLimit(1)
                Text(profile.mode == .dhcp ? "DHCP" : "手动 IP · \(profile.ipAddress ?? "?")")
                    .font(.caption).foregroundColor(.secondary)
            }

            Spacer()

            // Edit button
            Button {
                editingProfile = profile
            } label: {
                Image(systemName: "pencil.circle")
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)

            // Delete button
            Button {
                store.delete(profile)
            } label: {
                Image(systemName: "minus.circle.fill")
            }
            .buttonStyle(.plain)
            .foregroundColor(.red)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .contentShape(Rectangle())
    }

    // MARK: - Footer

    private var footerSection: some View {
        HStack {
            Button { showingSettings = true } label: {
                Label("设置", systemImage: "gear").font(.caption)
            }
            .buttonStyle(.plain)

            Text(appVersion)
                .font(.caption2)
                .foregroundColor(.secondary)

            Spacer()

            Button {
                NSApplication.shared.terminate(nil)
            } label: {
                Label("退出", systemImage: "xmark.circle").font(.caption)
            }
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var appVersion: String {
        let v = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "?"
        let b = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "?"
        return "v\(v) (\(b))"
    }

    // MARK: - Actions

    private func applyNow() {
        guard let ssid = monitor.currentSSID else { return }
        let interface = settings.networkInterface
        DispatchQueue.global().async {
            let result: Bool
            if let profile = store.profile(for: ssid) {
                result = NetworkManager.shared.apply(profile: profile, interface: interface)
            } else {
                let fallback = WiFiProfile(ssid: ssid, mode: settings.unknownNetworkMode)
                result = NetworkManager.shared.apply(profile: fallback, interface: interface)
            }
            DispatchQueue.main.async {
                applyStatus = result ? "✓ 配置已应用" : "✗ 应用失败，请检查权限"
                DispatchQueue.main.asyncAfter(deadline: .now() + 3) { applyStatus = nil }
            }
        }
    }

    private func openAddEditor() {
        freshNetworkInfo = nil                         // 强制显示 loading overlay
        showingAddSheet = true
        let iface = settings.networkInterface
        DispatchQueue.global(qos: .userInitiated).async {
            let info = NetworkManager.shared.currentNetworkInfo(interface: iface)
            DispatchQueue.main.async { self.freshNetworkInfo = info }
        }
    }
}
