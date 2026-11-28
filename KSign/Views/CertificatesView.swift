import SwiftUI
import UniformTypeIdentifiers

struct CertificatesView: View {
    @EnvironmentObject private var certManager: CertificateManager

    @State private var showImportSheet = false
    @State private var p12URL: URL?
    @State private var provisionURL: URL?
    @State private var password = ""
    @State private var activePicker: PickerTarget?
    @State private var errorMessage: String?

    enum PickerTarget: Identifiable {
        case p12, provision
        var id: Int { hashValue }
    }

    private let p12Type = UTType(filenameExtension: "p12") ?? .data
    private let provisionType = UTType(filenameExtension: "mobileprovision") ?? .data

    var body: some View {
        NavigationView {
            List {
                if certManager.certificates.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "checkmark.seal")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("No Certificates")
                            .font(.headline)
                        Text("Add a .p12 and .mobileprovision pair to sign apps.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    ForEach(certManager.certificates) { cert in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text(cert.name)
                                    .font(.headline)
                                Spacer()
                                Text(cert.isExpired ? "Expired" : "Valid")
                                    .font(.caption.bold())
                                    .foregroundColor(cert.isExpired ? .red : .green)
                            }
                            Text("Team: \(cert.teamName)")
                                .font(.caption)
                                .foregroundColor(.secondary)
                            if let exp = cert.expirationDate {
                                Text("Expires: \(exp.formatted(date: .abbreviated, time: .omitted))")
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { certManager.certificates[$0] }.forEach(certManager.deleteCertificate)
                    }
                }
            }
            .navigationTitle("Certificates")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showImportSheet = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .sheet(isPresented: $showImportSheet) {
                NavigationView {
                    Form {
                        Section("Certificate Files") {
                            Button(p12URL?.lastPathComponent ?? "Select .p12 File") {
                                activePicker = .p12
                            }
                            Button(provisionURL?.lastPathComponent ?? "Select .mobileprovision File") {
                                activePicker = .provision
                            }
                        }

                        Section("Password") {
                            SecureField("P12 Password", text: $password)
                        }
                    }
                    .navigationTitle("Import Certificate")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showImportSheet = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") { saveCertificate() }
                                .disabled(p12URL == nil || provisionURL == nil)
                        }
                    }
                    .fileImporter(
                        isPresented: Binding(
                            get: { activePicker != nil },
                            set: { if !$0 { activePicker = nil } }
                        ),
                        allowedContentTypes: [activePicker == .p12 ? p12Type : provisionType],
                        allowsMultipleSelection: false
                    ) { result in
                        if let url = try? result.get().first {
                            if activePicker == .p12 {
                                p12URL = url
                            } else {
                                provisionURL = url
                            }
                        }
                    }
                }
            }
            .alert("Error", isPresented: Binding(
                get: { errorMessage != nil },
                set: { if !$0 { errorMessage = nil } }
            )) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(errorMessage ?? "")
            }
        }
    }

    private func saveCertificate() {
        guard let p12URL, let provisionURL else { return }
        do {
            try certManager.importCertificate(p12URL: p12URL, provisionURL: provisionURL, password: password)
            self.p12URL = nil
            self.provisionURL = nil
            self.password = ""
            showImportSheet = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
