import AppKit
import LotRadioCore
import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section("Stream") {
                TextField("Custom stream URL", text: $model.overrideDraft, prompt: Text("Leave blank to discover automatically"))
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))
                if let overrideError = model.overrideError {
                    Text(overrideError)
                        .foregroundStyle(.red)
                        .font(.system(size: 11))
                }
                Text("If this is empty, the app reads the official website and uses the live address published there. If that fails, it falls back to a known live playlist. A custom address must be https.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Toggle("Prefer audio-only when a separate audio playlist is available", isOn: Binding(
                    get: { model.settings.preferAudioOnly },
                    set: { model.setPreferAudioOnly($0) }
                ))
                Button("Save and play") {
                    model.applySettings()
                }
                .keyboardShortcut(.defaultAction)
            }

            Section("About") {
                LabeledContent("Version", value: "0.1.0")
                if let url = model.resolved?.url {
                    LabeledContent("Using") {
                        Text(url.absoluteString)
                            .font(.system(size: 11, design: .monospaced))
                            .textSelection(.enabled)
                    }
                    LabeledContent("Source", value: sourceLabel(model.resolved?.source))
                }
                Text("This is a personal listener for The Lot Radio. Use it only for your own listening. It does not collect or send any analytics. Event and error logs stay on this Mac in ~/Library/Logs/LotRadio.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Button("Open log folder") {
                    let url = FileEventLogger.defaultDirectory()
                    try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
                    NSWorkspace.shared.open(url)
                }
                Link("Official website", destination: LotRadioDefaults.siteURL)
                Link("Terms of use", destination: URL(string: "https://www.thelotradio.com/terms-of-use")!)
            }
        }
        .formStyle(.grouped)
        .frame(width: 520, height: 460)
        .preferredColorScheme(.dark)
    }

    private func sourceLabel(_ source: StreamSource?) -> String {
        switch source {
        case .userOverride: return "Your custom URL"
        case .discovered: return "Discovered from the official site"
        case .fallback: return "Built-in fallback"
        case .none: return "Not resolved yet"
        }
    }
}

