import SwiftUI

struct ContentView: View {
    @StateObject private var checker = DNSChecker()
    @FocusState private var resolverFocused: Bool

    private let background = Color(red: 0.035, green: 0.055, blue: 0.09)
    private let panel = Color(red: 0.075, green: 0.10, blue: 0.15)
    private let accent = Color(red: 0.20, green: 0.86, blue: 0.91)

    var body: some View {
        ZStack {
            background.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    networkCard
                    resolverCard
                    if let result = checker.result {
                        resultCard(result)
                    } else {
                        idleCard
                    }
                    footer
                }
                .padding(.horizontal, 20)
                .padding(.top, 18)
                .padding(.bottom, 30)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .preferredColorScheme(.dark)
        .onAppear { checker.refreshNetworkInfo() }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 9) {
                ZStack {
                    RoundedRectangle(cornerRadius: 12)
                        .fill(accent.opacity(0.14))
                        .frame(width: 44, height: 44)
                    Image(systemName: "dot.radiowaves.left.and.right")
                        .font(.system(size: 21, weight: .semibold))
                        .foregroundStyle(accent)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("SLOW DNS")
                        .font(.system(size: 25, weight: .black, design: .rounded))
                        .tracking(1.2)
                        .foregroundStyle(.white)
                    Text("TUNNEL CHECKER  V2")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(2)
                        .foregroundStyle(accent)
                }
                Spacer()
                Text("iOS")
                    .font(.system(size: 11, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .background(accent.opacity(0.12), in: Capsule())
            }
            Text("Pemeriksaan DNS TXT melalui UDP port 53")
                .font(.system(size: 13))
                .foregroundStyle(.white.opacity(0.55))
        }
    }

    private var networkCard: some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("INFORMASI JARINGAN", icon: "wifi")
            infoRow("Local IP", checker.localIP)
            separator
            infoRow("Local DNS", checker.localDNS)
            separator
            infoRow("Target DNS", checker.resolver.isEmpty ? "Belum diisi" : checker.resolver)
        }
        .cardStyle(panel)
    }

    private var resolverCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("TARGET RESOLVER", icon: "server.rack")
            Text("IP DNS Resolver")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.62))

            HStack(spacing: 10) {
                Image(systemName: "number")
                    .foregroundStyle(accent)
                TextField("Contoh: 165.21.100.88", text: $checker.resolver)
                    .font(.system(size: 15, weight: .medium, design: .monospaced))
                    .keyboardType(.numbersAndPunctuation)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .focused($resolverFocused)
                    .submitLabel(.go)
                    .onSubmit { startCheck() }
                    .foregroundStyle(.white)
            }
            .padding(15)
            .background(background, in: RoundedRectangle(cornerRadius: 12))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(.white.opacity(0.08)))

            Button(action: startCheck) {
                HStack(spacing: 10) {
                    if checker.isChecking {
                        ProgressView().tint(background)
                    } else {
                        Image(systemName: "antenna.radiowaves.left.and.right")
                    }
                    Text(checker.isChecking ? "MENGUJI DNS..." : "MULAI TEST DNS")
                        .font(.system(size: 13, weight: .black, design: .rounded))
                        .tracking(1)
                }
                .foregroundStyle(background)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(accent, in: RoundedRectangle(cornerRadius: 12))
            }
            .disabled(checker.isChecking)
            .opacity(checker.isChecking ? 0.75 : 1)

            if checker.isChecking {
                HStack(spacing: 8) {
                    ProgressView().tint(accent).scaleEffect(0.75)
                    Text("Mengirim DNS Query (TXT) ke Port 53 • Maks. 3 detik")
                        .font(.system(size: 10, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
                }
            }
        }
        .cardStyle(panel)
    }

    private var idleCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("STATUS PENGUJIAN", icon: "waveform.path")
            HStack(spacing: 10) {
                Circle().fill(.white.opacity(0.22)).frame(width: 8, height: 8)
                Text("MENUNGGU PENGUJIAN")
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.65))
            }
            Text("Masukkan IP resolver, lalu tekan tombol Mulai Test DNS.")
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.48))
        }
        .cardStyle(panel)
    }

    private func resultCard(_ result: DNSCheckResult) -> some View {
        VStack(alignment: .leading, spacing: 15) {
            sectionTitle("HASIL PENGUJIAN", icon: "doc.text.magnifyingglass")

            HStack(spacing: 10) {
                Image(systemName: result.success ? "checkmark.circle.fill" : "xmark.octagon.fill")
                    .font(.system(size: 23))
                VStack(alignment: .leading, spacing: 3) {
                    Text(result.success ? "SUCCESS" : "FAILED")
                        .font(.system(size: 15, weight: .black, design: .rounded))
                    Text(result.status)
                        .font(.system(size: 11, weight: .medium))
                }
                Spacer()
                Text("\(result.latencyMilliseconds) ms")
                    .font(.system(size: 13, weight: .bold, design: .monospaced))
            }
            .foregroundStyle(result.success ? Color.green : Color.red)
            .padding(13)
            .background((result.success ? Color.green : Color.red).opacity(0.09), in: RoundedRectangle(cornerRadius: 12))

            infoRow("DNS Resolver", result.resolver)
            separator

            if result.success {
                VStack(alignment: .leading, spacing: 8) {
                    Text("RESPONSE")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(accent)
                    Text(result.response)
                        .font(.system(size: 12, weight: .medium, design: .monospaced))
                        .foregroundStyle(.green)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(background, in: RoundedRectangle(cornerRadius: 10))
                }
                Text("AKTIF - Bisa dipakai untuk DNSTT")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.green)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    Text("KEMUNGKINAN PENYEBAB")
                        .font(.system(size: 10, weight: .bold, design: .monospaced))
                        .tracking(1)
                        .foregroundStyle(.orange)
                    ForEach(Array(result.failureReasons.enumerated()), id: \.offset) { index, reason in
                        HStack(alignment: .top, spacing: 8) {
                            Text("\(index + 1).")
                                .foregroundStyle(.orange)
                            Text(reason)
                                .foregroundStyle(.white.opacity(0.72))
                        }
                        .font(.system(size: 11))
                    }
                }
            }

            Button {
                checker.clearResult()
            } label: {
                Text("BERSIHKAN HASIL")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(accent)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
        .cardStyle(panel)
    }

    private var footer: some View {
        VStack(spacing: 5) {
            Text("UDP 53  •  TXT QUERY  •  TIMEOUT 3s  •  1 ATTEMPT")
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.35))
            Text("SLOW DNS CHECKER V2")
                .font(.system(size: 9, weight: .bold, design: .monospaced))
                .tracking(1.5)
                .foregroundStyle(accent.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 2)
    }

    private var separator: some View {
        Rectangle().fill(.white.opacity(0.08)).frame(height: 1)
    }

    private func sectionTitle(_ title: String, icon: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(accent)
            Text(title)
                .font(.system(size: 10, weight: .black, design: .monospaced))
                .tracking(1.1)
                .foregroundStyle(accent)
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(title)
                .foregroundStyle(.white.opacity(0.48))
            Spacer(minLength: 12)
            Text(value)
                .foregroundStyle(.white.opacity(0.9))
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .font(.system(size: 12, weight: .medium, design: .monospaced))
    }

    private func startCheck() {
        resolverFocused = false
        checker.runCheck()
    }
}

private extension View {
    func cardStyle(_ color: Color) -> some View {
        padding(17)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(color, in: RoundedRectangle(cornerRadius: 17))
            .overlay(
                RoundedRectangle(cornerRadius: 17)
                    .stroke(.white.opacity(0.07), lineWidth: 1)
            )
    }
}
