import SwiftUI

@main
struct KSignApp: App {
    @StateObject private var ipaManager = IPAManager()
    @StateObject private var certManager = CertificateManager()
    @StateObject private var installServer = LocalInstallServer()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(ipaManager)
                .environmentObject(certManager)
                .environmentObject(installServer)
        }
    }
}
