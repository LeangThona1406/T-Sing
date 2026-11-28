import Foundation
import ZIPFoundation
import Combine

enum IPAServiceError: LocalizedError {
    case invalidIPAStructure
    case signingFailed(String)

    var errorDescription: String? {
        switch self {
        case .invalidIPAStructure:
            return "Could not locate Payload/*.app/Info.plist inside the IPA archive."
        case .signingFailed(let reason):
            return "Signing failed: \(reason)"
        }
    }
}

/// Manages importing, inspecting, and signing `.ipa` archives.
@MainActor
final class IPAManager: ObservableObject {
    @Published private(set) var items: [IPAItem] = []

    private let fileManager = FileManager.default
    private let metadataFileName = "ipas.json"

    var ipasDirectory: URL {
        directory(named: "IPAs")
    }

    var signedDirectory: URL {
        directory(named: "SignedIPAs")
    }

    private func directory(named name: String) -> URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent(name, isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    init() {
        loadMetadata()
    }

    /// Imports an `.ipa` file, extracts its `Info.plist` metadata, and adds it to the library.
    func importIPA(from sourceURL: URL) throws {
        let accessed = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if accessed { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let id = UUID()
        let fileName = "\(id.uuidString)_\(sourceURL.lastPathComponent)"
        let destinationURL = ipasDirectory.appendingPathComponent(fileName)

        if fileManager.fileExists(atPath: destinationURL.path) {
            try fileManager.removeItem(at: destinationURL)
        }
        try fileManager.copyItem(at: sourceURL, to: destinationURL)

        let attrs = try fileManager.attributesOfItem(atPath: destinationURL.path)
        let fileSize = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        let info = try extractInfoPlist(from: destinationURL)

        let item = IPAItem(
            id: id,
            fileName: fileName,
            appName: info.appName,
            bundleIdentifier: info.bundleId,
            version: info.version,
            fileSizeBytes: fileSize,
            importedAt: Date(),
            isSigned: false
        )

        items.insert(item, at: 0)
        saveMetadata()
    }

    /// Signs an `.ipa` using the native signing bridge and returns the signed `.ipa` URL.
    func signIPA(
        _ item: IPAItem,
        options: SigningOptions,
        certManager: CertificateManager
    ) async throws -> URL {
        let sourceIPA = fileURL(for: item)
        let outputName = "signed_\(item.id.uuidString).ipa"
        let outputIPA = signedDirectory.appendingPathComponent(outputName)

        let p12URL = certManager.p12URL(for: options.certificate)
        let provURL = certManager.provisionURL(for: options.certificate)

        let workDir = fileManager.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try fileManager.createDirectory(at: workDir, withIntermediateDirectories: true)
        defer { try? fileManager.removeItem(at: workDir) }

        // Unzip IPA to temporary workspace
        try fileManager.unzipItem(at: sourceIPA, to: workDir)

        // Update Info.plist overrides if modified by user
        let payloadDir = workDir.appendingPathComponent("Payload")
        guard let appBundle = try fileManager.contentsOfDirectory(at: payloadDir, includingPropertiesForKeys: nil)
            .first(where: { $0.pathExtension == "app" }) else {
            throw IPAServiceError.invalidIPAStructure
        }

        try updateInfoPlist(
            at: appBundle.appendingPathComponent("Info.plist"),
            appName: options.customAppName,
            bundleId: options.customBundleId,
            version: options.customVersion
        )

        // Copy any selected dylibs into a temporary folder for zsign
        var localDylibPaths: [String] = []
        for dylibURL in options.dylibURLs {
            let accessed = dylibURL.startAccessingSecurityScopedResource()
            defer { if accessed { dylibURL.stopAccessingSecurityScopedResource() } }
            let dest = workDir.appendingPathComponent(dylibURL.lastPathComponent)
            try? fileManager.removeItem(at: dest)
            try fileManager.copyItem(at: dylibURL, to: dest)
            localDylibPaths.append(dest.path)
        }

        // Invoke Objective-C++ ZSign bridge (Swift bridges NSError** methods to throwing Void)
        do {
            try ZSignWrapper.signAppBundle(
                atPath: appBundle.path,
                p12Path: p12URL.path,
                p12Password: options.certificate.password,
                provisionPath: provURL.path,
                bundleIdentifier: options.customBundleId,
                bundleVersion: options.customVersion,
                displayName: options.customAppName,
                dylibPaths: localDylibPaths,
                weakInject: options.weakInject,
                enableDocuments: options.enableDocuments,
                removeExtensions: options.removeExtensions,
                removeWatchApp: options.removeWatchApp
            )
        } catch {
            throw IPAServiceError.signingFailed(error.localizedDescription)
        }

        // Re-zip Payload into signed IPA
        if fileManager.fileExists(atPath: outputIPA.path) {
            try fileManager.removeItem(at: outputIPA)
        }
        try fileManager.zipItem(at: payloadDir, to: outputIPA, shouldKeepParent: true)

        let attrs = try fileManager.attributesOfItem(atPath: outputIPA.path)
        let signedSize = (attrs[.size] as? NSNumber)?.int64Value ?? item.fileSizeBytes

        let signedItem = IPAItem(
            id: UUID(),
            fileName: outputName,
            appName: options.customAppName,
            bundleIdentifier: options.customBundleId,
            version: options.customVersion,
            fileSizeBytes: signedSize,
            importedAt: Date(),
            isSigned: true
        )
        items.insert(signedItem, at: 0)
        saveMetadata()

        return outputIPA
    }

    func fileURL(for item: IPAItem) -> URL {
        let dir = item.isSigned ? signedDirectory : ipasDirectory
        return dir.appendingPathComponent(item.fileName)
    }

    func deleteIPA(_ item: IPAItem) {
        try? fileManager.removeItem(at: fileURL(for: item))
        items.removeAll { $0.id == item.id }
        saveMetadata()
    }

    private func extractInfoPlist(from ipaURL: URL) throws -> (appName: String, bundleId: String, version: String) {
        guard let archive = Archive(url: ipaURL, accessMode: .read) else {
            throw IPAServiceError.invalidIPAStructure
        }

        // Match Payload/<Name>.app/Info.plist
        guard let entry = archive.first(where: { entry in
            let parts = entry.path.split(separator: "/")
            return parts.count == 3 && parts[0] == "Payload" && parts[1].hasSuffix(".app") && parts[2] == "Info.plist"
        }) else {
            throw IPAServiceError.invalidIPAStructure
        }

        var plistData = Data()
        _ = try archive.extract(entry) { chunk in
            plistData.append(chunk)
        }

        guard let plist = try PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any] else {
            throw IPAServiceError.invalidIPAStructure
        }

        let name = (plist["CFBundleDisplayName"] as? String)
            ?? (plist["CFBundleName"] as? String)
            ?? ipaURL.deletingPathExtension().lastPathComponent
        let bundleId = (plist["CFBundleIdentifier"] as? String) ?? "com.unknown.app"
        let version = (plist["CFBundleShortVersionString"] as? String) ?? "1.0"

        return (name, bundleId, version)
    }

    private func updateInfoPlist(at url: URL, appName: String, bundleId: String, version: String) throws {
        let data = try Data(contentsOf: url)
        guard var plist = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            return
        }
        plist["CFBundleDisplayName"] = appName
        plist["CFBundleName"] = appName
        plist["CFBundleIdentifier"] = bundleId
        plist["CFBundleShortVersionString"] = version

        let updatedData = try PropertyListSerialization.data(fromPropertyList: plist, format: .binary, options: 0)
        try updatedData.write(to: url, options: .atomic)
    }

    private func loadMetadata() {
        let url = ipasDirectory.appendingPathComponent(metadataFileName)
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([IPAItem].self, from: data) else {
            return
        }
        items = decoded
    }

    private func saveMetadata() {
        let url = ipasDirectory.appendingPathComponent(metadataFileName)
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
