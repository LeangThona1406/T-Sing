import Foundation

/// Represents an imported Apple Developer or Enterprise certificate pair.
struct CertificateItem: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var teamName: String
    var appIDName: String
    var expirationDate: Date?
    var p12FileName: String
    var provisionFileName: String
    var password: String
    var createdAt: Date

    var isExpired: Bool {
        guard let expirationDate else { return false }
        return expirationDate < Date()
    }
}

/// Represents an imported `.ipa` package stored in the app's library.
struct IPAItem: Identifiable, Codable, Hashable {
    let id: UUID
    var fileName: String
    var appName: String
    var bundleIdentifier: String
    var version: String
    var fileSizeBytes: Int64
    var importedAt: Date
    var isSigned: Bool

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: fileSizeBytes, countStyle: .file)
    }
}

/// User-editable options applied when signing an IPA.
struct SigningOptions {
    var customAppName: String
    var customBundleId: String
    var customVersion: String
    var certificate: CertificateItem
    var dylibURLs: [URL] = []
    var weakInject: Bool = false
    var enableDocuments: Bool = false
    var removeExtensions: Bool = false
    var removeWatchApp: Bool = false
}
