//
//  SPTMTestView.swift
//  lara_testing
//
//  UI + runner for the SPTM/UAT stale-TLB probe.
//

import SwiftUI
import Combine

final class SPTMRunner: ObservableObject {
    static let shared = SPTMRunner()

    @Published var log: String = ""
    @Published var running: Bool = false

    private var didAutostart = false

    func run() {
        guard !running else { return }
        running = true
        log = ""
        DispatchQueue.global(qos: .userInitiated).async {
            sptm_test_run { line in
                let text = line ?? ""
                DispatchQueue.main.async {
                    self.log += text + "\n"
                }
            }
            DispatchQueue.main.async {
                self.running = false
            }
        }
    }

    /// Runs once, ~1s after the kernel exploit reports ready, unless disabled.
    func autostart() {
        guard !didAutostart else { return }
        didAutostart = true
        let key = "sptm.autotest"
        if UserDefaults.standard.object(forKey: key) == nil {
            UserDefaults.standard.set(true, forKey: key)
        }
        guard UserDefaults.standard.bool(forKey: key) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            self?.run()
        }
    }
}

struct SPTMTestView: View {
    @ObservedObject private var runner = SPTMRunner.shared
    @ObservedObject private var mgr = laramgr.shared

    private var logPath: String { sptm_test_log_path() }

    var body: some View {
        List {
            Section {
                Button {
                    runner.run()
                } label: {
                    HStack {
                        Text(runner.running ? "Running…" : "Run SPTM stale-TLB test")
                        Spacer()
                        if runner.running { ProgressView() }
                    }
                }
                .disabled(runner.running || !mgr.dsready)

                Button("Copy log") {
                    UIPasteboard.general.string = runner.log
                }
                .disabled(runner.log.isEmpty)

                HStack {
                    Text("log file")
                    Spacer()
                    Text((logPath as NSString).lastPathComponent)
                        .font(.caption.monospaced())
                        .foregroundColor(.secondary)
                }
            } header: {
                Text("Probe")
            } footer: {
                Text("Stage 1–2 verify KRW and the GPU write path. Stage 3 is a driver-policy probe; it cannot prove the UAT window without an EL1 call path.")
            }

            Section {
                ScrollView {
                    Text(runner.log.isEmpty ? "(not run yet)" : runner.log)
                        .font(.system(.caption, design: .monospaced))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                }
                .frame(minHeight: 280, maxHeight: 460)
            } header: {
                Text("Log")
            }
        }
        .navigationTitle("SPTM test")
        .onAppear {
            if runner.log.isEmpty && !runner.running {
                runner.run()
            }
        }
    }
}
