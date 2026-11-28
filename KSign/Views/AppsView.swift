import SwiftUI
import UniformTypeIdentifiers

struct AppsView: View {
    @EnvironmentObject private var ipaManager: IPAManager
    @EnvironmentObject private var installServer: LocalInstallServer

    @State private var showFileImporter = false
    @State private var selectedIPAForSigning: IPAItem?
    @State private var exportDocument: IPADocument?
    @State private var showFileExporter = false
    @State private var errorMessage: String?

    private let ipaType = UTType(filenameExtension: "ipa") ?? .data

    var body: some View {
        NavigationView {
            List {
                if ipaManager.items.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "tray.and.arrow.down")
                            .font(.system(size: 40))
                            .foregroundColor(.secondary)
                        Text("No IPA Files Yet")
                            .font(.headline)
                        Text("Tap + to import an .ipa file from Files.")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 40)
                } else {
                    ForEach(ipaManager.items) { item in
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 6) {
                                    Text(item.appName)
                                        .font(.headline)
                                    if item.isSigned {
                                        Text("SIGNED")
                                            .font(.caption2.bold())
                                            .padding(.horizontal, 6)
                                            .padding(.vertical, 2)
                                            .background(Color.green.opacity(0.2))
                                            .foregroundColor(.green)
                                            .cornerRadius(4)
                                    }
                                }
                                Text("\(item.bundleIdentifier) • v\(item.version)")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                Text(item.formattedSize)
                                    .font(.caption2)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if item.isSigned {
                                Button("Export") {
                                    exportSignedIPA(item)
                                }
                                .buttonStyle(.bordered)
                                .controlSize(.small)
                            }
                            Button(item.isSigned ? "Install" : "Sign") {
                                if item.isSigned {
                                    installSignedIPA(item)
                                } else {
                                    selectedIPAForSigning = item
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                    .onDelete { offsets in
                        offsets.map { ipaManager.items[$0] }.forEach(ipaManager.deleteIPA)
                    }
                }
            }
            .navigationTitle("T-Sing Library")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        showFileImporter = true
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [ipaType],
                allowsMultipleSelection: false
            ) { result in
                handleImport(result)
            }
            .fileExporter(
                isPresented: $showFileExporter,
                document: exportDocument,
                contentType: ipaType,
                defaultFilename: "SignedApp.ipa"
            ) { result in
                if case .failure(let error) = result {
                    errorMessage = error.localizedDescription
                }
            }
            .sheet(item: $selectedIPAForSigning) { item in
                SigningSheetView(item: item)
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

    private func handleImport(_ result: Result<[URL], Error>) {
        do {
            guard let url = try result.get().first else { return }
            try ipaManager.importIPA(from: url)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func installSignedIPA(_ item: IPAItem) {
        do {
            let url = ipaManager.fileURL(for: item)
            try installServer.start(
                ipaURL: url,
                bundleId: item.bundleIdentifier,
                version: item.version,
                title: item.appName
            )
            installServer.triggerOTAInstall()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func exportSignedIPA(_ item: IPAItem) {
        let url = ipaManager.fileURL(for: item)
        if let data = try? Data(contentsOf: url) {
            exportDocument = IPADocument(data: data)
            showFileExporter = true
        } else {
            errorMessage = "Could not read signed IPA file."
        }
    }
}

/// Lightweight FileDocument wrapper for exporting signed `.ipa` files via the iOS Files sheet.
struct IPADocument: FileDocument {
    static var readableContentTypes: [UTType] { [UTType(filenameExtension: "ipa") ?? .data] }
    var data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
