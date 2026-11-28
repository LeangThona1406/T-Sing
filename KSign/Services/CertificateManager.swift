import Foundation
import Combine

/// Manages `.p12` and `.mobileprovision` files and parses provisioning profile metadata.
@MainActor
final class CertificateManager: ObservableObject {
    @Published private(set) var certificates: [CertificateItem] = []

    private let fileManager = FileManager.default
    private let metadataFileName = "certificates.json"

    var certificatesDirectory: URL {
        let docs = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Certificates", isDirectory: true)
        if !fileManager.fileExists(atPath: dir.path) {
            try? fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    init() {
        loadMetadata()
    }

    /// Imports a `.p12` and `.mobileprovision` pair into the app sandbox.
    func importCertificate(p12URL: URL, provisionURL: URL, password: String) throws {
        let id = UUID()
        let p12Name = "\(id.uuidString).p12"
        let provName = "\(id.uuidString).mobileprovision"

        let p12Dest = certificatesDirectory.appendingPathComponent(p12Name)
        let provDest = certificatesDirectory.appendingPathComponent(provName)

        try copySecurityScopedFile(from: p12URL, to: p12Dest)
        try copySecurityScopedFile(from: provisionURL, to: provDest)

        let parsed = parseMobileProvision(at: provDest)
        let item = CertificateItem(
            id: id,
            name: parsed.name ?? p12URL.deletingPathExtension().lastPathComponent,
            teamName: parsed.teamName ?? "Unknown Team",
            appIDName: parsed.appIDName ?? "Unknown App ID",
            expirationDate: parsed.expirationDate,
            p12FileName: p12Name,
            provisionFileName: provName,
            password: password,
            createdAt: Date()
        )

        certificates.insert(item, at: 0)
        saveMetadata()
    }

    func deleteCertificate(_ cert: CertificateItem) {
        let p12Path = certificatesDirectory.appendingPathComponent(cert.p12FileName)
        let provPath = certificatesDirectory.appendingPathComponent(cert.provisionFileName)
        try? fileManager.removeItem(at: p12Path)
        try? fileManager.removeItem(at: provPath)
        certificates.removeAll { $0.id == cert.id }
        saveMetadata()
    }

    func p12URL(for cert: CertificateItem) -> URL {
        certificatesDirectory.appendingPathComponent(cert.p12FileName)
    }

    func provisionURL(for cert: CertificateItem) -> URL {
        certificatesDirectory.appendingPathComponent(cert.provisionFileName)
    }

    private func copySecurityScopedFile(from source: URL, to destination: URL) throws {
        let accessed = source.startAccessingSecurityScopedResource()
        defer {
            if accessed { source.stopAccessingSecurityScopedResource() }
        }
        if fileManager.fileExists(atPath: destination.path) {
            try fileManager.removeItem(at: destination)
        }
        try fileManager.copyItem(at: source, to: destination)
    }

    /// Extracts the embedded XML plist from a `.mobileprovision` CMS container.
    private func parseMobileProvision(at url: URL) -> (name: String?, teamName: String?, appIDName: String?, expirationDate: Date?) {
        guard let data = try? Data(contentsOf: url),
              let content = String(data: data, encoding: .isoLatin1),
              let startRange = content.range(of: "<?xml"),
              let endRange = content.range(of: "</plist>") else {
            return (nil, nil, nil, nil)
        }

        let plistString = String(content[startRange.lowerBound..<endRange.upperBound])
        guard let plistData = plistString.data(using: .utf8),
              let plist = try? PropertyListSerialization.propertyList(from: plistData, format: nil) as? [String: Any] else {
            return (nil, nil, nil, nil)
        }

        return (
            name: plist["Name"] as? String,
            teamName: plist["TeamName"] as? String,
            appIDName: plist["AppIDName"] as? String,
            expirationDate: plist["ExpirationDate"] as? Date
        )
    }

    private func loadMetadata() {
        let url = certificatesDirectory.appendingPathComponent(metadataFileName)
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([CertificateItem].self, from: data) else {
            return
        }
        certificates = decoded
    }

    private func saveMetadata() {
        let url = certificatesDirectory.appendingPathComponent(metadataFileName)
        guard let data = try? JSONEncoder().encode(certificates) else { return }
        try? data.write(to: url, options: .atomic)
    }
}
