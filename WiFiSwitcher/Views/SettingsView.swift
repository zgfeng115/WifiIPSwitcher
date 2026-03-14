import SwiftUI
import ServiceManagement

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @State private var availableInterfaces: [String] = []
    @State private var showUninstallAlert: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("设置")
                .font(.headline)
                .padding()

            Divider()

            Form {
                Section("网络接口") {
                    Picker("接口", selection: $settings.networkInterface) {
                        ForEach(availableInterfaces, id: \.self) { iface in
                            Text(iface).tag(iface)
                        }
                    }
                    .onChange(of: settings.networkInterface, perform: { _ in settings.save() })
                }

                Section("默认行为") {
                    Picker("未知 WiFi 默认模式", selection: $settings.unknownNetworkMode) {
                        ForEach(NetworkMode.allCases, id: \.self) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .onChange(of: settings.unknownNetworkMode, perform: { _ in settings.save() })

                    Toggle("自动切换（WiFi 变化时）", isOn: $settings.autoApply)
                        .onChange(of: settings.autoApply, perform: { _ in settings.save() })
                }

                Section("系统") {
                    Toggle("登录时自动启动", isOn: $settings.launchAtLogin)
                        .onChange(of: settings.launchAtLogin, perform: { newVal in
                            setLaunchAtLogin(newVal)
                            settings.save()
                        })
                }

                Section("高级") {
                    Button("卸载辅助权限") {
                        showUninstallAlert = true
                    }
                    .foregroundColor(.red)
                }
            }
            .formStyle(.grouped)
        }
        .frame(width: 380, height: 360)
        .onAppear {
            availableInterfaces = NetworkManager.shared.listInterfaces()
            if availableInterfaces.isEmpty { availableInterfaces = ["Wi-Fi"] }
        }
        .alert("卸载辅助权限", isPresented: $showUninstallAlert) {
            Button("取消", role: .cancel) {}
            Button("卸载", role: .destructive) {
                _ = PrivilegeSetup.shared.teardown()
            }
        } message: {
            Text("将删除 /etc/sudoers.d/wifi-switcher，之后切换网络需要管理员密码。")
        }
    }

    private func setLaunchAtLogin(_ enable: Bool) {
        do {
            if enable {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            print("SMAppService error: \(error)")
        }
    }
}
