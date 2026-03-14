import Foundation

class PrivilegeSetup {
    static let shared = PrivilegeSetup()
    static let sudoersPath = "/etc/sudoers.d/wifi-switcher"

    var isConfigured: Bool {
        FileManager.default.fileExists(atPath: PrivilegeSetup.sudoersPath)
    }

    /// Ask for admin password via osascript and write the sudoers entry.
    /// Returns nil on success, error message on failure.
    func setup() -> String? {
        let username = NSUserName()
        let line = "\(username) ALL=(ALL) NOPASSWD: /usr/sbin/networksetup"
        let path = PrivilegeSetup.sudoersPath

        // Build shell command to write sudoers entry
        let shellCmd = """
        printf '%s\\n' '\(line)' > \(path) && chmod 440 \(path)
        """

        // Use osascript to run with admin privileges (shows standard macOS auth dialog)
        let script = "do shell script \"\(shellCmd.replacingOccurrences(of: "\"", with: "\\\""))\" with administrator privileges"
        let result = runOsascript(script)
        return result
    }

    func teardown() -> String? {
        let path = PrivilegeSetup.sudoersPath
        let script = "do shell script \"rm -f \(path)\" with administrator privileges"
        return runOsascript(script)
    }

    private func runOsascript(_ script: String) -> String? {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        proc.arguments = ["-e", script]

        let errPipe = Pipe()
        proc.standardError = errPipe
        proc.standardOutput = Pipe()

        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return "执行失败: \(error.localizedDescription)"
        }

        if proc.terminationStatus != 0 {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errMsg = String(data: errData, encoding: .utf8) ?? "未知错误"
            // User cancelled returns -128
            if errMsg.contains("-128") || errMsg.contains("User canceled") {
                return "用户取消了授权"
            }
            return "授权失败: \(errMsg.trimmingCharacters(in: .whitespacesAndNewlines))"
        }
        return nil
    }
}
