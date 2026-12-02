import Foundation
import Combine
import Network
import Darwin

struct DNSCheckResult {
    let success: Bool
    let resolver: String
    let response: String
    let latencyMilliseconds: Int
    let status: String
    let failureReasons: [String]
}

final class DNSChecker: ObservableObject {
    @Published var resolver = ""
    @Published private(set) var localIP = NetworkInfo.localIPv4()
    @Published private(set) var localDNS = "Tidak tersedia di iOS"
    @Published private(set) var isChecking = false
    @Published private(set) var result: DNSCheckResult?

    private var connection: NWConnection?
    private var timeoutWorkItem: DispatchWorkItem?
    private var hasFinished = false
    private var startNanoseconds: UInt64 = 0

    func refreshNetworkInfo() {
        localIP = NetworkInfo.localIPv4()
        // iOS does not expose the active interface's configured DNS server
        // through a public API available to ordinary App Store apps.
        localDNS = "Tidak tersedia di iOS"
    }

    func runCheck() {
        guard !isChecking else { return }

        let target = resolver.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else {
            result = DNSCheckResult(
                success: false,
                resolver: target,
                response: "",
                latencyMilliseconds: 0,
                status: "FAILED - IP Resolver belum diisi",
                failureReasons: ["Masukkan IP resolver terlebih dahulu."]
            )
            return
        }

        guard let port = NWEndpoint.Port(rawValue: 53) else { return }

        result = nil
        isChecking = true
        hasFinished = false
        startNanoseconds = DispatchTime.now().uptimeNanoseconds

        let transactionID = UInt16.random(in: 1...UInt16.max)
        let query = DNSPacket.makeTXTQuery(transactionID: transactionID)
        let nwConnection = NWConnection(
            host: NWEndpoint.Host(target),
            port: port,
            using: .udp
        )
        connection = nwConnection

        let timeout = DispatchWorkItem { [weak self, weak nwConnection] in
            guard let self, let nwConnection else { return }
            self.finish(
                connection: nwConnection,
                result: DNSCheckResult(
                    success: false,
                    resolver: target,
                    response: "",
                    latencyMilliseconds: 3000,
                    status: "FAILED - Resolver Tidak Merespon!",
                    failureReasons: [
                        "IP resolver mungkin mati atau sedang down.",
                        "Jaringan/ISP mungkin memblokir DNS eksternal pada UDP port 53.",
                        "Jaringan lambat atau tidak stabil."
                    ]
                )
            )
        }
        timeoutWorkItem = timeout
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.0, execute: timeout)

        nwConnection.stateUpdateHandler = { [weak self, weak nwConnection] state in
            guard let self, let nwConnection else { return }
            switch state {
            case .ready:
                nwConnection.send(content: query, completion: .contentProcessed { [weak self, weak nwConnection] error in
                    guard let self, let nwConnection else { return }
                    if let error {
                        let elapsed = self.elapsedMilliseconds()
                        self.finish(
                            connection: nwConnection,
                            result: DNSCheckResult(
                                success: false,
                                resolver: target,
                                response: "",
                                latencyMilliseconds: elapsed,
                                status: "FAILED - Resolver Tidak Merespon!",
                                failureReasons: [
                                    "Gagal mengirim DNS query: \(error.localizedDescription)",
                                    "Periksa IP resolver dan koneksi jaringan."
                                ]
                            )
                        )
                        return
                    }

                    nwConnection.receiveMessage { [weak self, weak nwConnection] data, _, _, error in
                        guard let self, let nwConnection else { return }
                        let elapsed = self.elapsedMilliseconds()

                        if let error {
                            self.finish(
                                connection: nwConnection,
                                result: DNSCheckResult(
                                    success: false,
                                    resolver: target,
                                    response: "",
                                    latencyMilliseconds: elapsed,
                                    status: "FAILED - Resolver Tidak Merespon!",
                                    failureReasons: [
                                        "Gagal menerima respons DNS: \(error.localizedDescription)",
                                        "Periksa apakah UDP port 53 dapat dijangkau."
                                    ]
                                )
                            )
                            return
                        }

                        guard let data,
                              let parsed = DNSPacket.parseTXTResponse(data, expectedID: transactionID),
                              !parsed.records.isEmpty else {
                            self.finish(
                                connection: nwConnection,
                                result: DNSCheckResult(
                                    success: false,
                                    resolver: target,
                                    response: "",
                                    latencyMilliseconds: elapsed,
                                    status: "FAILED - Resolver Tidak Merespon!",
                                    failureReasons: [
                                        "IP resolver mungkin mati atau sedang down.",
                                        "ISP mungkin memblokir DNS eksternal pada port 53.",
                                        "Tidak ada TXT response untuk google.com atau respons tidak valid."
                                    ]
                                )
                            )
                            return
                        }

                        // Match Bash: success is based on a non-empty dig +short TXT response.
                        let responseText = parsed.records.joined(separator: "\n")
                        self.finish(
                            connection: nwConnection,
                            result: DNSCheckResult(
                                success: true,
                                resolver: target,
                                response: responseText,
                                latencyMilliseconds: elapsed,
                                status: "AKTIF - Bisa dipakai untuk DNSTT",
                                failureReasons: []
                            )
                        )
                    }
                })

            case .failed(let error):
                let elapsed = self.elapsedMilliseconds()
                self.finish(
                    connection: nwConnection,
                    result: DNSCheckResult(
                        success: false,
                        resolver: target,
                        response: "",
                        latencyMilliseconds: elapsed,
                        status: "FAILED - Resolver Tidak Merespon!",
                        failureReasons: [
                            "Koneksi DNS gagal: \(error.localizedDescription)",
                            "IP resolver mungkin mati, port 53 terblokir, atau jaringan tidak stabil."
                        ]
                    )
                )
            case .cancelled:
                break
            default:
                break
            }
        }

        nwConnection.start(queue: .main)
    }

    private func elapsedMilliseconds() -> Int {
        let now = DispatchTime.now().uptimeNanoseconds
        return Int((now - startNanoseconds) / 1_000_000)
    }

    private func finish(connection nwConnection: NWConnection, result newResult: DNSCheckResult) {
        guard !hasFinished else { return }
        hasFinished = true
        timeoutWorkItem?.cancel()
        timeoutWorkItem = nil
        nwConnection.cancel()
        connection = nil
        result = newResult
        isChecking = false
    }

    func clearResult() {
        result = nil
    }

    func cancel() {
        guard isChecking, let connection else { return }
        finish(
            connection: connection,
            result: DNSCheckResult(
                success: false,
                resolver: resolver,
                response: "",
                latencyMilliseconds: elapsedMilliseconds(),
                status: "DIBATALKAN",
                failureReasons: ["Pengujian dibatalkan oleh pengguna."]
            )
        )
    }
}

enum NetworkInfo {
    static func localIPv4() -> String {
        var interfaceList: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&interfaceList) == 0, let first = interfaceList else {
            return "Tidak terdeteksi"
        }
        defer { freeifaddrs(interfaceList) }

        var current: UnsafeMutablePointer<ifaddrs>? = first
        while let item = current {
            let interface = item.pointee
            if let address = interface.ifa_addr,
               address.pointee.sa_family == UInt8(AF_INET) {
                let name = String(cString: interface.ifa_name)
                // en0 is commonly Wi-Fi; pdp_ip0 is commonly cellular.
                if name == "en0" || name == "pdp_ip0" {
                    var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let status = getnameinfo(
                        address,
                        socklen_t(address.pointee.sa_len),
                        &host,
                        socklen_t(host.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    if status == 0 {
                        return String(cString: host)
                    }
                }
            }
            current = interface.ifa_next
        }
        return "Tidak terdeteksi"
    }
}

private enum DNSPacket {
    static func makeTXTQuery(transactionID: UInt16) -> Data {
        var packet = Data()

        func appendUInt16(_ value: UInt16) {
            packet.append(UInt8((value >> 8) & 0xff))
            packet.append(UInt8(value & 0xff))
        }

        appendUInt16(transactionID)
        appendUInt16(0x0100) // Standard query, recursion desired.
        appendUInt16(1)      // QDCOUNT
        appendUInt16(0)      // ANCOUNT
        appendUInt16(0)      // NSCOUNT
        appendUInt16(0)      // ARCOUNT

        for label in "google.com".split(separator: ".") {
            packet.append(UInt8(label.utf8.count))
            packet.append(contentsOf: label.utf8)
        }
        packet.append(0)
        appendUInt16(16) // QTYPE TXT
        appendUInt16(1)  // QCLASS IN
        return packet
    }

    static func parseTXTResponse(_ data: Data, expectedID: UInt16) -> (records: [String], rcode: Int)? {
        let bytes = [UInt8](data)
        guard bytes.count >= 12 else { return nil }

        let id = word(bytes, 0)
        guard id == expectedID else { return nil }

        let flags = word(bytes, 2)
        guard (flags & 0x8000) != 0 else { return nil } // Must be a DNS response.

        let questionCount = Int(word(bytes, 4))
        let answerCount = Int(word(bytes, 6))
        var offset = 12

        for _ in 0..<questionCount {
            guard let next = skipName(bytes, from: offset),
                  next + 4 <= bytes.count else { return nil }
            offset = next + 4
        }

        var records: [String] = []
        for _ in 0..<answerCount {
            guard let nameEnd = skipName(bytes, from: offset),
                  nameEnd + 10 <= bytes.count else { return nil }
            offset = nameEnd

            let type = Int(word(bytes, offset))
            let dataLength = Int(word(bytes, offset + 8))
            offset += 10

            guard offset + dataLength <= bytes.count else { return nil }

            if type == 16 { // TXT
                let end = offset + dataLength
                var cursor = offset
                var chunks: [String] = []
                while cursor < end {
                    let length = Int(bytes[cursor])
                    cursor += 1
                    guard cursor + length <= end else { return nil }
                    chunks.append(String(decoding: bytes[cursor..<(cursor + length)], as: UTF8.self))
                    cursor += length
                }
                records.append(chunks.joined())
            }
            offset += dataLength
        }

        let rcode = Int(flags & 0x000f)
        return (records.filter { !$0.isEmpty }, rcode)
    }

    private static func word(_ bytes: [UInt8], _ offset: Int) -> UInt16 {
        (UInt16(bytes[offset]) << 8) | UInt16(bytes[offset + 1])
    }

    private static func skipName(_ bytes: [UInt8], from start: Int) -> Int? {
        var cursor = start
        var steps = 0

        while cursor < bytes.count && steps < 128 {
            let length = Int(bytes[cursor])
            if length == 0 { return cursor + 1 }
            if (length & 0xc0) == 0xc0 {
                guard cursor + 1 < bytes.count else { return nil }
                return cursor + 2
            }
            guard (length & 0xc0) == 0,
                  cursor + length + 1 <= bytes.count else { return nil }
            cursor += length + 1
            steps += 1
        }
        return nil
    }
}
