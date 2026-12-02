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
                    if fan.rpm < 1 {
                        HStack {
                            Text("Speed").foregroundStyle(.secondary)
                            Spacer()
                            Text("Idle") + Text(" · 0 RPM").foregroundStyle(.tertiary)
                        }
                    } else {
                        row("Speed", "\(Int(fan.rpm)) RPM")
                    }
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
                    Slider(value: rounded($monitor.fixedRPM, to: 100), in: monitor.fanMin...monitor.fanMax) { editing in
                        if !editing { monitor.applyNow() }
                    }
                case .curve:
                    row("Start", "\(Int(monitor.curveLow))°C → \(Int(monitor.fanMin)) RPM")
                    Slider(value: rounded($monitor.curveLow, to: 1), in: 40...80)
                    row("Full speed", "\(Int(monitor.curveHigh))°C → \(Int(monitor.fanMax)) RPM")
                    Slider(value: rounded($monitor.curveHigh, to: 1), in: max(monitor.curveLow + 5, 50)...100)
                    Text("Below the start temperature, macOS controls the fan.")
                        .foregroundStyle(.secondary).font(.caption)
                }

                switch monitor.helperStatus {
                case .enabled:
                    EmptyView()
                case .requiresApproval:
                    Text("In System Settings > General > Login Items, scroll down to Background App Activity and turn on FanPilot.")
                        .font(.caption).foregroundStyle(.orange)
                    Button("Open Login Items") { monitor.enableFanControl() }
                default:
                    Text("Fan control needs a small helper that runs in the background.")
                        .font(.caption).foregroundStyle(.secondary)
                    Button("Enable Fan Control") { monitor.enableFanControl() }
                }
                if let err = monitor.lastError {
                    Text(err).font(.caption).foregroundStyle(.red)
                }
            }

            Divider()
            HStack {
                Button("Uninstall…") { Uninstaller.run(monitor: monitor) }
                    .buttonStyle(.link)
                    .font(.caption)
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

    // Slider(step:) draws a tick mark for every step on macOS, so round here instead.
    private func rounded(_ value: Binding<Double>, to step: Double) -> Binding<Double> {
        Binding(
            get: { value.wrappedValue },
            set: { value.wrappedValue = ($0 / step).rounded() * step }
        )
    }

    private func temp(_ v: Double?) -> String {
        v.map { String(format: "%.1f°C", $0) } ?? "—"
    }
}
