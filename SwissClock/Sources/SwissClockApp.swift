import AppKit
import SwiftUI

#if !SWISSCLOCK_TEST
@main
enum SwissClockApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let controller = ClockController()
        app.delegate = controller
        app.setActivationPolicy(.accessory)
        app.run()
        withExtendedLifetime(controller) {}
    }
}

#endif

struct SettingsView: View {
    @ObservedObject var controller: ClockController
    
    private func field<Value>(_ key: WritableKeyPath<ClockSettings, Value>) -> Binding<Value> {
        Binding(get: { controller.settings[keyPath: key] },
                set: { controller.set(key, $0) })
    }
    
    private var size: Binding<Double> {
        Binding(get: { controller.settings.size }, set: controller.setSize)
    }
    
    @State private var confirmReset = false
    
    var body: some View {
        TabView(selection: $controller.settingsTab) {
            Form {
                Section(L("appearance")) {
                    Picker(L("dial"), selection: field(\.dialStyle)) {
                        ForEach(ClockDial.allCases) { Text($0.title).tag($0) }
                    }
                    LabeledContent(L("size")) {
                        Slider(value: size, in: 130...720)
                            .accessibilityLabel(L("size"))
                    }
                    LabeledContent(L("opacity")) {
                        Slider(value: field(\.opacity), in: 0.15...1)
                            .accessibilityLabel(L("opacity"))
                    }
                    LabeledContent(L("rotation")) {
                        Slider(value: field(\.rotation), in: 0...((2 * .pi) - 0.001))
                            .accessibilityLabel(L("rotation"))
                    }
                    LabeledContent(L("tilt")) {
                        Slider(value: field(\.tiltMagnitude), in: 0...((2 * .pi) - 0.001))
                            .accessibilityLabel(L("tilt"))
                            .help(L("tiltDirectionHelp"))
                    }
                    Toggle(L("shadows"), isOn: field(\.shadows))
                    Toggle(L("reflections"), isOn: field(\.reflections))
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(L("appearance"), systemImage: "paintpalette") }
            .tag(ClockSettingsTab.appearance)
            
            Form {
                Section(L("time")) {
                    Toggle(L("seconds"), isOn: field(\.seconds))
                    Picker(L("secondsMode"), selection: field(\.swiss)) {
                        Text(L("swiss")).tag(true)
                        Text(L("continuous")).tag(false)
                    }
                    Picker(L("fps"), selection: field(\.fps)) {
                        ForEach([15, 30, 60], id: \.self) { Text("\($0) FPS").tag($0) }
                    }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(L("time"), systemImage: "clock") }
            .tag(ClockSettingsTab.time)
            
            AlarmSettingsView(alarm: controller.alarm)
                .tabItem { Label(L("alarm"), systemImage: "alarm") }
                .tag(ClockSettingsTab.alarm)
            
            Form {
                Section(L("desktop")) {
                    Picker(L("level"), selection: field(\.level)) {
                        ForEach(ClockLevel.allCases) { Text($0.title).tag($0) }
                    }
                    Toggle(L("allSpaces"), isOn: field(\.allSpaces))
                    Toggle(L("lockPosition"), isOn: field(\.locked))
                    Toggle(L("clickThrough"), isOn: field(\.clickThrough))
                    Text(L("clickHint")).font(.footnote).foregroundStyle(.secondary)
                }
                Section(L("general")) {
                    Toggle(L("showInDock"), isOn: field(\.showInDock))
                    Text(L("dockHint")).font(.footnote).foregroundStyle(.secondary)
                    Toggle(L("login"), isOn: Binding(get: { controller.loginEnabled }, set: controller.setLogin))
                    if !controller.loginMessage.isEmpty {
                        Text(controller.loginMessage).font(.footnote)
                        Button(L("loginOpenSettings"), action: controller.openLoginSettings)
                    }
                    Button(L("resetAll"), role: .destructive) { confirmReset = true }
                }
            }
            .formStyle(.grouped)
            .tabItem { Label(L("desktop"), systemImage: "macwindow") }
            .tag(ClockSettingsTab.desktop)
        }
        .padding()
        .frame(width: 520, height: 465)
        .confirmationDialog(L("resetAll"), isPresented: $confirmReset) {
            Button(L("resetConfirm"), role: .destructive, action: controller.resetSettings)
            Button(L("cancel"), role: .cancel) {}
        }
    }
}
