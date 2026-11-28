import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var installServer: LocalInstallServer

    var body: some View {
        NavigationView {
            Form {
                Section("Local OTA Server") {
                    HStack {
                        Text("Status")
                        Spacer()
                        Text(installServer.isRunning ? "Running (:\(installServer.port))" : "Stopped")
                            .foregroundColor(installServer.isRunning ? .green : .secondary)
                    }
                    if installServer.isRunning {
                        Button("Stop Server", role: .destructive) {
                            installServer.stop()
                        }
                    }
                }

                Section("About T-Sing") {
                    HStack {
                        Text("Version")
                        Spacer()
                        Text("1.0.0")
                            .foregroundColor(.secondary)
                    }
                    Text("T-Sing is your personal iOS IPA signing app built with SwiftUI, ZIPFoundation, and Network.framework.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Settings")
        }
    }
}
