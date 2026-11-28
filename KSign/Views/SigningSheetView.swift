import SwiftUI
import UniformTypeIdentifiers

struct SigningSheetView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var ipaManager: IPAManager
    @EnvironmentObject private var certManager: CertificateManager
    @EnvironmentObject private var installServer: LocalInstallServer

    let item: IPAItem

    @State private var appName: String
    @State private var bundleId: String
    @State private var version: String
    @State private var selectedCert: CertificateItem?
    @State private var dylibURLs: [URL] = []
    @State private var weakInject = false
    @State private var enableDocuments = false
    @State private var removeExtensions = false
    @State private var removeWatchApp = false
    @State private var showDylibPicker = false
    @State private var isSigning = false
    @State private var errorMessage: String?

    private let dylibType = UTType(filenameExtension: "dylib") ?? .data

    init(item: IPAItem) {
        self.item = item
        _appName = State(initialValue: item.appName)
        _bundleId = State(initialValue: item.bundleIdentifier)
        _version = State(initialValue: item.version)
    }

    var body: some View {
        NavigationView {
            Form {
                Section("App Metadata") {
                    TextField("App Name", text: $appName)
                    TextField("Bundle ID", text: $bundleId)
                        .autocapitalization(.none)
                        .disableAutocorrection(true)
                    TextField("Version", text: $version)
                }

                Section("Signing Certificate") {
                    if certManager.certificates.isEmpty {
                        Text("No certificates imported. Add one in the Certificates tab.")
                            .foregroundColor(.red)
                    } else {
                        Picker("Certificate", selection: $selectedCert) {
                            ForEach(certManager.certificates) { cert in
                                Text(cert.name).tag(Optional(cert))
                            }
                        }
                    }
                }

                Section("Tweak / Dylib Injection") {
                    Button {
                        showDylibPicker = true
                    } label: {
                        Label("Add .dylib Tweak", systemImage: "plus.circle")
                    }
                    ForEach(dylibURLs, id: \.self) { url in
                        Text(url.lastPathComponent)
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .onDelete { offsets in
                        dylibURLs.remove(atOffsets: offsets)
                    }
                    Toggle("Weak Inject", isOn: $weakInject)
                }

                Section("Advanced Options") {
                    Toggle("Enable File Sharing", isOn: $enableDocuments)
                    Toggle("Remove App Extensions (PlugIns)", isOn: $removeExtensions)
                    Toggle("Remove Watch App", isOn: $removeWatchApp)
                }

                Section {
                    Button {
                        Task { await performSign() }
                    } label: {
                        HStack {
                            Spacer()
                            if isSigning {
                                ProgressView()
                            } else {
                                Text("Sign & Install")
                                    .bold()
                            }
                            Spacer()
                        }
                    }
                    .disabled(isSigning || selectedCert == nil)
                }
            }
            .navigationTitle("Sign \(item.appName)")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
            }
            .onAppear {
                if selectedCert == nil {
                    selectedCert = certManager.certificates.first
                }
            }
            .fileImporter(
                isPresented: $showDylibPicker,
                allowedContentTypes: [dylibType],
                allowsMultipleSelection: true
            ) { result in
                if let urls = try? result.get() {
                    dylibURLs.append(contentsOf: urls)
                }
            }
            .alert("Signing Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func performSign() async {
        guard let cert = selectedCert else { return }
        isSigning = true
        defer { isSigning = false }

        let options = SigningOptions(
            customAppName: appName,
            customBundleId: bundleId,
            customVersion: version,
            certificate: cert,
            dylibURLs: dylibURLs,
            weakInject: weakInject,
            enableDocuments: enableDocuments,
            removeExtensions: removeExtensions,
            removeWatchApp: removeWatchApp
        )

        do {
            let signedURL = try await ipaManager.signIPA(item, options: options, certManager: certManager)
            try installServer.start(
                ipaURL: signedURL,
                bundleId: bundleId,
                version: version,
                title: appName
            )
            installServer.triggerOTAInstall()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
