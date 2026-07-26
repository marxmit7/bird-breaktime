import AppKit
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            TimingTab()
                .tabItem { Label("Timing", systemImage: "clock") }
            BirdTab()
                .tabItem { Label("Bird", systemImage: "sparkles") }
            GeneralTab()
                .tabItem { Label("General", systemImage: "gearshape") }
        }
        .frame(width: 460, height: 500)
    }
}

// MARK: - Timing

private struct TimingTab: View {
    @AppStorage(K.intervalMinutes) private var interval: Double = 30
    @AppStorage(K.durationSeconds) private var duration: Double = 20
    @AppStorage(K.snoozeMinutes) private var snooze: Double = 10

    var body: some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Remind me every")
                        Spacer()
                        Text(minuteLabel(interval)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $interval, in: 1...180, step: 1)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Break lasts")
                        Spacer()
                        Text("\(Int(duration))s").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $duration, in: 5...300, step: 5)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Snooze length")
                        Spacer()
                        Text(minuteLabel(snooze)).monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $snooze, in: 1...60, step: 1)
                }
            } header: {
                Text("Schedule")
            } footer: {
                Text("The countdown restarts after each break ends.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                Button("Preview a break now") {
                    NotificationCenter.default.post(name: .breakBirdPreview, object: nil)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func minuteLabel(_ m: Double) -> String {
        let v = Int(m)
        if v < 60 { return "\(v) min" }
        let h = v / 60, r = v % 60
        return r == 0 ? "\(h) hr" : "\(h) hr \(r) min"
    }
}

// MARK: - Bird

private struct BirdTab: View {
    @AppStorage(K.birdCount) private var count: Int = 3
    @AppStorage(K.birdSpeed) private var speed: Double = 180
    @AppStorage(K.birdScale) private var scale: Double = 1.0
    @AppStorage(K.birdColor) private var colorHex: String = "#3B3B4F"
    @AppStorage(K.dimOpacity) private var dim: Double = 0
    @AppStorage(K.allScreens) private var allScreens: Bool = true

    var body: some View {
        Form {
            Section("Flock") {
                Stepper("Birds on screen: \(count)", value: $count, in: 1...12)

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Flight speed")
                        Spacer()
                        Text("\(Int(speed)) pt/s").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $speed, in: 40...500, step: 10)
                }

                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Size")
                        Spacer()
                        Text(String(format: "%.1f×", scale))
                            .monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $scale, in: 0.5...3.0, step: 0.1)
                }

                ColorPicker("Bird colour", selection: Binding(
                    get: { Color(nsColor: NSColor.fromHex(colorHex)) },
                    set: { colorHex = NSColor($0).hexString }
                ))
            }

            Section {
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text("Dim the screen behind")
                        Spacer()
                        Text("\(Int(dim * 100))%").monospacedDigit().foregroundStyle(.secondary)
                    }
                    Slider(value: $dim, in: 0...0.85, step: 0.05)
                }
                Toggle("Show on all displays", isOn: $allScreens)
            } header: {
                Text("Screen")
            } footer: {
                Text("The overlay never blocks clicks — you can keep working through it.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }
}

// MARK: - General

private struct GeneralTab: View {
    @AppStorage(K.message) private var message: String = ""
    @AppStorage(K.showMessage) private var showMessage: Bool = true
    @AppStorage(K.showCountdown) private var showCountdown: Bool = true
    @AppStorage(K.soundEnabled) private var soundEnabled: Bool = true
    @AppStorage(K.soundName) private var soundName: String = "Glass"
    @AppStorage(K.launchAtLogin) private var launchAtLogin: Bool = false

    private let sounds = ["Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero",
                          "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"]

    var body: some View {
        Form {
            Section("Message") {
                Toggle("Show a message", isOn: $showMessage)
                TextField("Reminder text", text: $message, axis: .vertical)
                    .lineLimit(1...4)
                    .disabled(!showMessage)
                Toggle("Show countdown", isOn: $showCountdown)
                    .disabled(!showMessage)
            }

            Section("Sound") {
                Toggle("Play a sound when the break starts", isOn: $soundEnabled)
                HStack {
                    Picker("Sound", selection: $soundName) {
                        ForEach(sounds, id: \.self) { Text($0).tag($0) }
                    }
                    .disabled(!soundEnabled)
                    Button("Test") { NSSound(named: NSSound.Name(soundName))?.play() }
                        .disabled(!soundEnabled)
                }
            }

            Section {
                Toggle("Launch BreakBird at login", isOn: $launchAtLogin)
            } header: {
                Text("Startup")
            } footer: {
                Text("Move BreakBird.app to your Applications folder before enabling this, "
                     + "so macOS can find it again after a restart.")
                    .font(.caption).foregroundStyle(.secondary)
            }

            Section {
                HStack {
                    Text("BreakBird").font(.headline)
                    Spacer()
                    Button("Quit BreakBird") { NSApp.terminate(nil) }
                }
            }
        }
        .formStyle(.grouped)
    }
}
