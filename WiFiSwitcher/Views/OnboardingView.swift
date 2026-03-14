import SwiftUI
import UserNotifications

struct OnboardingView: View {
    @ObservedObject var settings: AppSettings
    var onComplete: () -> Void

    @State private var step: Int = 0
    @State private var isSettingUp: Bool = false
    @State private var errorMessage: String = ""
    @State private var setupDone: Bool = false

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "wifi.router")
                .font(.system(size: 56))
                .foregroundColor(.accentColor)

            Text("欢迎使用 WiFiSwitcher")
                .font(.title.bold())

            Text("根据 WiFi 名称自动切换网络配置（手动 IP / DHCP），无需每次手动修改。")
                .multilineTextAlignment(.center)
                .foregroundColor(.secondary)

            Divider()

            VStack(alignment: .leading, spacing: 12) {
                StepRow(number: 1, title: "位置权限", subtitle: "读取 WiFi 名称需要位置授权", done: step >= 1)
                StepRow(number: 2, title: "管理员权限", subtitle: "首次写入 sudoers 以免密切换网络配置", done: step >= 2)
                StepRow(number: 3, title: "通知权限", subtitle: "切换网络时发送系统通知", done: step >= 3)
            }
            .padding(.horizontal)

            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .foregroundColor(.red)
                    .font(.caption)
                    .multilineTextAlignment(.center)
            }

            Spacer()

            if !setupDone {
                Button(action: runSetup) {
                    if isSettingUp {
                        ProgressView().controlSize(.small)
                        Text("配置中...")
                    } else {
                        Text("开始授权配置")
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(isSettingUp)
            } else {
                Button("完成") {
                    settings.hasCompletedOnboarding = true
                    settings.save()
                    onComplete()
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
            }
        }
        .padding(32)
        .frame(width: 420, height: 460)
    }

    private func runSetup() {
        isSettingUp = true
        errorMessage = ""

        // Step 1: Location is requested by NetworkMonitor automatically, just mark done
        step = 1

        // Step 2: Privilege setup
        DispatchQueue.global().async {
            let err = PrivilegeSetup.shared.setup()
            DispatchQueue.main.async {
                if let err = err {
                    errorMessage = "管理员授权失败: \(err)"
                    isSettingUp = false
                    return
                }
                step = 2

                // Step 3: Notification permission
                UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in
                    DispatchQueue.main.async {
                        step = 3
                        setupDone = true
                        isSettingUp = false
                    }
                }
            }
        }
    }
}

struct StepRow: View {
    let number: Int
    let title: String
    let subtitle: String
    let done: Bool

    var body: some View {
        HStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(done ? Color.accentColor : Color.secondary.opacity(0.2))
                    .frame(width: 28, height: 28)
                if done {
                    Image(systemName: "checkmark")
                        .font(.caption.bold())
                        .foregroundColor(.white)
                } else {
                    Text("\(number)")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.bold())
                Text(subtitle).font(.caption).foregroundColor(.secondary)
            }
            Spacer()
        }
    }
}
