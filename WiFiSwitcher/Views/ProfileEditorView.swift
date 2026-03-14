import SwiftUI

struct ProfileEditorView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject var store: ProfileStore

    var prefillSSID: String = ""
    var existingProfile: WiFiProfile?
    @Binding var currentNetworkInfo: NetworkManager.CurrentNetworkInfo?

    @State private var ssid: String = ""
    @State private var mode: NetworkMode = .dhcp
    @State private var ipAddress: String = ""
    @State private var subnetMask: String = "255.255.255.0"
    @State private var gateway: String = ""
    @State private var dnsServers: [String] = []
    @State private var errorMessage: String = ""

    var isEditing: Bool { existingProfile != nil }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Header
            HStack {
                Text(isEditing ? "编辑网络配置" : "添加网络配置")
                    .font(.headline)
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(.plain)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)

            Divider()

            VStack(alignment: .leading, spacing: 10) {
                // SSID
                row(label: "WiFi 名称（SSID）") {
                    TextField("例如：OfficeWiFi", text: $ssid)
                        .textFieldStyle(.roundedBorder)
                        .disabled(isEditing)
                }

                Divider()

                // Mode
                row(label: "配置模式") {
                    Picker("", selection: $mode) {
                        Text("DHCP（自动获取）").tag(NetworkMode.dhcp)
                        Text("手动 IP").tag(NetworkMode.manual)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                Divider()

                // IP Address
                row(label: "IP 地址") {
                    TextField("192.168.1.100", text: $ipAddress)
                        .textFieldStyle(.roundedBorder)
                        .disabled(mode == .dhcp)
                        .foregroundColor(mode == .dhcp ? .secondary : .primary)
                }

                // Subnet Mask
                row(label: "子网掩码") {
                    TextField("255.255.255.0", text: $subnetMask)
                        .textFieldStyle(.roundedBorder)
                        .disabled(mode == .dhcp)
                        .foregroundColor(mode == .dhcp ? .secondary : .primary)
                }

                // Gateway
                row(label: "默认网关") {
                    TextField("192.168.1.1", text: $gateway)
                        .textFieldStyle(.roundedBorder)
                        .disabled(mode == .dhcp)
                        .foregroundColor(mode == .dhcp ? .secondary : .primary)
                }

                Divider()

                // DNS List（类系统设置样式）
                row(label: "DNS 服务器") {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(dnsServers.indices, id: \.self) { i in
                            HStack(spacing: 6) {
                                TextField("DNS 服务器地址", text: Binding(
                                    get: { dnsServers[i] },
                                    set: { dnsServers[i] = $0 }
                                ))
                                .textFieldStyle(.roundedBorder)
                                .disabled(mode == .dhcp)
                                .foregroundColor(mode == .dhcp ? .secondary : .primary)

                                if mode == .manual {
                                    Button {
                                        dnsServers.remove(at: i)
                                    } label: {
                                        Image(systemName: "minus.circle.fill")
                                            .foregroundColor(.red)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        if mode == .manual {
                            Button {
                                dnsServers.append("")
                            } label: {
                                HStack(spacing: 4) {
                                    Image(systemName: "plus.circle.fill")
                                        .foregroundColor(.accentColor)
                                    Text("添加服务器")
                                        .font(.subheadline)
                                }
                            }
                            .buttonStyle(.plain)
                            .padding(.top, 2)
                        }
                        if dnsServers.isEmpty && mode == .dhcp {
                            Text("自动（由 DHCP 分配）")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                    }
                }

                if !errorMessage.isEmpty {
                    Text(errorMessage)
                        .foregroundColor(.red)
                        .font(.caption)
                        .padding(.top, 2)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)

            Spacer()
            Divider()

            HStack {
                Spacer()
                Button("取消") { dismiss() }
                    .buttonStyle(.bordered)
                Button("保存") { save() }
                    .buttonStyle(.borderedProminent)
                    .disabled(ssid.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .frame(width: 440).frame(minHeight: 440)
        .onAppear { fillFromExisting() }
        .onChange(of: currentNetworkInfo?.ipAddress) { _ in
            fillFromExisting()
        }
        .overlay {
            if !isEditing && currentNetworkInfo == nil {
                VStack(spacing: 12) {
                    ProgressView()
                    Text("正在获取网络信息…")
                        .font(.subheadline)
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(.ultraThinMaterial)
            }
        }
    }

    @ViewBuilder
    private func row<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Text(label)
                .font(.subheadline)
                .foregroundColor(.primary)
                .frame(width: 110, alignment: .trailing)
            content()
        }
    }

    private func fillFromExisting() {
        if let p = existingProfile {
            ssid        = p.ssid
            mode        = p.mode
            ipAddress   = p.ipAddress   ?? ""
            subnetMask  = p.subnetMask  ?? "255.255.255.0"
            gateway     = p.gateway     ?? ""
            dnsServers  = p.dnsServers
        } else {
            // New profile — pre-fill with detected values
            ssid = prefillSSID
            if let info = currentNetworkInfo {
                mode       = info.isDHCP ? .dhcp : .manual
                ipAddress  = info.ipAddress
                subnetMask = info.subnetMask.isEmpty ? "255.255.255.0" : info.subnetMask
                gateway    = info.gateway
                dnsServers = info.dnsServers
            }
        }
    }

    private func save() {
        let trimmedSSID = ssid.trimmingCharacters(in: .whitespaces)
        guard !trimmedSSID.isEmpty else { return }

        if mode == .manual {
            guard isValidIP(ipAddress)   else { errorMessage = "IP 地址格式无效"; return }
            guard isValidIP(subnetMask)  else { errorMessage = "子网掩码格式无效"; return }
            guard isValidIP(gateway)     else { errorMessage = "网关地址格式无效"; return }
        }

        let dns = dnsServers
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var profile = existingProfile ?? WiFiProfile(ssid: trimmedSSID, mode: mode)
        profile.ssid       = trimmedSSID
        profile.mode       = mode
        profile.ipAddress  = mode == .manual ? ipAddress   : nil
        profile.subnetMask = mode == .manual ? subnetMask  : nil
        profile.gateway    = mode == .manual ? gateway     : nil
        profile.dnsServers = mode == .manual ? dns         : []

        isEditing ? store.update(profile) : store.add(profile)
        dismiss()
    }

    private func isValidIP(_ s: String) -> Bool {
        let parts = s.split(separator: ".")
        guard parts.count == 4 else { return false }
        return parts.allSatisfy { Int($0).map { $0 >= 0 && $0 <= 255 } ?? false }
    }
}
