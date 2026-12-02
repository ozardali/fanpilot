import SwiftUI
import SMCKit

struct PanelView: View {
    @Bindable var monitor: Monitor

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            section("Temperature") {
                row("CPU average", temp(monitor.temps.cpuAverage))
                row("Performance cores", temp(monitor.temps.performance))
                row("Efficiency cores", temp(monitor.temps.efficiency))
                row("Hottest core", temp(monitor.temps.cpuHottest))
                row("Battery", temp(monitor.temps.battery))
            }

            ForEach(monitor.fans) { fan in
                section(monitor.fans.count > 1 ? "Fan \(fan.id + 1)" : "Fan") {
                    row("Speed", fan.rpm < 1 ? "Stopped" : "\(Int(fan.rpm)) RPM")
                    ProgressView(value: min(fan.rpm / max(fan.max, 1), 1))
                    row("Range", "\(Int(fan.min))–\(Int(fan.max)) RPM")
                    row("Control", fan.isManual ? "FanPilot (target \(Int(fan.target)))" : "macOS")
                }
            }

            section("Mode") {
                Picker("", selection: $monitor.mode) {
                    ForEach(FanMode.allCases) { Text($0.title).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                switch monitor.mode {
                case .auto:
                    Text("macOS controls the fan.").foregroundStyle(.secondary).font(.caption)
                case .fixed:
                    row("Target", "\(Int(monitor.fixedRPM)) RPM")
                    Slider(value: $monitor.fixedRPM, in: monitor.fanMin...monitor.fanMax, step: 100) { editing in
                        if !editing { monitor.applyNow() }
                    }
                case .curve:
                    row("Start", "\(Int(monitor.curveLow))°C → \(Int(monitor.fanMin)) RPM")
                    Slider(value: $monitor.curveLow, in: 40...80, step: 1)
                    row("Full speed", "\(Int(monitor.curveHigh))°C → \(Int(monitor.fanMax)) RPM")
                    Slider(value: $monitor.curveHigh, in: max(monitor.curveLow + 5, 50)...100, step: 1)
                    Text("Below the start temperature, macOS controls the fan.")
                        .foregroundStyle(.secondary).font(.caption)
                }

                if !monitor.helper.isInstalled {
                    Text("To control the fan, install the helper once:\nsudo ./scripts/install-helper.sh")
                        .font(.caption).foregroundStyle(.orange).textSelection(.enabled)
                } else if let err = monitor.lastError {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
            }

            Divider()
            HStack {
                Spacer()
                Button("Quit") { NSApplication.shared.terminate(nil) }
                    .keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 300)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            content()
        }
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer()
            Text(value).monospacedDigit()
        }
    }

    private func temp(_ v: Double?) -> String {
        v.map { String(format: "%.1f°C", $0) } ?? "—"
    }
}
