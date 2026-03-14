import Foundation

class NetworkManager {
    static let shared = NetworkManager()

    @discardableResult
    func run(_ args: [String]) -> (output: String, error: String, code: Int32) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/sudo")
        proc.arguments = ["-n"] + args   // -n: non-interactive, fail if password needed

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return ("", error.localizedDescription, -1)
        }

        let out = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return (out, err, proc.terminationStatus)
    }

    @discardableResult
    func runNoSudo(_ args: [String]) -> (output: String, error: String, code: Int32) {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/networksetup")
        proc.arguments = args

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
            proc.waitUntilExit()
        } catch {
            return ("", error.localizedDescription, -1)
        }

        let out = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        return (out, err, proc.terminationStatus)
    }

    func applyDHCP(interface: String) -> Bool {
        let result = run(["/usr/sbin/networksetup", "-setdhcp", interface])
        guard result.code == 0 else { return false }
        // Clear any manually configured DNS so DHCP-assigned DNS takes effect
        run(["/usr/sbin/networksetup", "-setdnsservers", interface, "empty"])
        return true
    }

    func applyManual(profile: WiFiProfile, interface: String) -> Bool {
        guard let ip = profile.ipAddress,
              let mask = profile.subnetMask,
              let gw = profile.gateway else { return false }

        let ipResult = run(["/usr/sbin/networksetup", "-setmanual", interface, ip, mask, gw])
        guard ipResult.code == 0 else { return false }

        if profile.dnsServers.isEmpty {
            run(["/usr/sbin/networksetup", "-setdnsservers", interface, "empty"])
        } else {
            var args = ["/usr/sbin/networksetup", "-setdnsservers", interface]
            args.append(contentsOf: profile.dnsServers)
            run(args)
        }
        return true
    }

    func clearDNS(interface: String) {
        run(["/usr/sbin/networksetup", "-setdnsservers", interface, "empty"])
    }

    func listInterfaces() -> [String] {
        let result = runNoSudo(["-listallnetworkservices"])
        return result.output
            .components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && !$0.hasPrefix("*") && $0 != "An asterisk (*) denotes that a network service is disabled." }
    }

    struct CurrentNetworkInfo {
        var isDHCP: Bool = true
        var ipAddress: String = ""
        var subnetMask: String = ""
        var gateway: String = ""
        var dnsServers: [String] = []
    }

    func currentNetworkInfo(interface: String) -> CurrentNetworkInfo {
        var info = CurrentNetworkInfo()

        // Parse `networksetup -getinfo <interface>`
        let result = runNoSudo(["-getinfo", interface])
        for line in result.output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("DHCP Configuration") {
                info.isDHCP = true
            } else if trimmed.hasPrefix("Manual Configuration") {
                info.isDHCP = false
            } else if trimmed.hasPrefix("IP address:") {
                info.ipAddress = trimmed.replacingOccurrences(of: "IP address:", with: "").trimmingCharacters(in: .whitespaces)
            } else if trimmed.hasPrefix("Subnet mask:") {
                info.subnetMask = trimmed.replacingOccurrences(of: "Subnet mask:", with: "").trimmingCharacters(in: .whitespaces)
            } else if trimmed.hasPrefix("Router:") {
                info.gateway = trimmed.replacingOccurrences(of: "Router:", with: "").trimmingCharacters(in: .whitespaces)
            }
        }

        // Parse `networksetup -getdnsservers <interface>`
        let dnsResult = runNoSudo(["-getdnsservers", interface])
        let dnsLines = dnsResult.output.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty && ($0.first?.isNumber == true || $0.contains(":")) }
        info.dnsServers = dnsLines

        // Fallback: if no manual DNS, get DHCP-assigned DNS via scutil --dns (includes IPv6)
        if info.dnsServers.isEmpty, let dev = deviceName(for: interface) {
            info.dnsServers = scutilDNS(for: dev)
        }

        return info
    }

    private func deviceName(for serviceName: String) -> String? {
        let result = runNoSudo(["-listallhardwareports"])
        let lines = result.output.components(separatedBy: "\n")
        for (i, line) in lines.enumerated() {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.lowercased().hasPrefix("hardware port:") {
                let portName = trimmed
                    .replacingOccurrences(of: "Hardware Port:", with: "", options: .caseInsensitive)
                    .trimmingCharacters(in: .whitespaces)
                if portName.lowercased() == serviceName.lowercased(),
                   i + 1 < lines.count {
                    let next = lines[i + 1].trimmingCharacters(in: .whitespaces)
                    if next.lowercased().hasPrefix("device:") {
                        return next.replacingOccurrences(of: "Device:", with: "", options: .caseInsensitive)
                            .trimmingCharacters(in: .whitespaces)
                    }
                }
            }
        }
        return nil
    }

    private func scutilDNS(for device: String) -> [String] {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/sbin/scutil")
        proc.arguments = ["--dns"]
        let outPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = Pipe()
        do { try proc.run(); proc.waitUntilExit() } catch { return [] }
        let output = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""

        // Split into resolver blocks
        var blocks: [[String]] = []
        var current: [String] = []
        for line in output.components(separatedBy: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("resolver #") {
                if !current.isEmpty { blocks.append(current) }
                current = []
            } else if !trimmed.isEmpty {
                current.append(trimmed)
            }
        }
        if !current.isEmpty { blocks.append(current) }

        var servers: [String] = []
        for block in blocks {
            guard block.contains(where: { $0.contains("if_index") && $0.contains("(\(device))") }) else { continue }
            for line in block {
                guard line.hasPrefix("nameserver[") else { continue }
                // Format: nameserver[0] : 192.168.1.1  or  nameserver[0] : fe80::1%en0
                if let sep = line.range(of: " : ") {
                    var addr = String(line[sep.upperBound...]).trimmingCharacters(in: .whitespaces)
                    // Strip zone ID (e.g. %en0)
                    if let pct = addr.firstIndex(of: "%") { addr = String(addr[..<pct]) }
                    if !addr.isEmpty { servers.append(addr) }
                }
            }
        }
        // Deduplicate (scutil --dns lists same resolver in both regular and scoped sections)
        var seen = Set<String>()
        let deduped = servers.filter { seen.insert($0).inserted }
        // Sort IPv4 before IPv6 to match System Preferences display order
        let ipv4 = deduped.filter { !$0.contains(":") }
        let ipv6 = deduped.filter {  $0.contains(":") }
        return ipv4 + ipv6
    }

    func apply(profile: WiFiProfile, interface: String) -> Bool {
        switch profile.mode {
        case .dhcp:
            return applyDHCP(interface: interface)
        case .manual:
            return applyManual(profile: profile, interface: interface)
        }
    }
}
