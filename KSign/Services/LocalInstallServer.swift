import Foundation
import Network
import UIKit

/// Lightweight local HTTP server using Apple's Network framework to serve
/// `manifest.plist` and signed `.ipa` files for `itms-services://` OTA installation.
@MainActor
final class LocalInstallServer: ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var port: UInt16 = 8080

    private var listener: NWListener?
    private var hostedIPAURL: URL?
    private var hostedManifestData: Data?

    func start(ipaURL: URL, bundleId: String, version: String, title: String) throws {
        stop()

        hostedIPAURL = ipaURL
        hostedManifestData = buildManifestPlist(
            ipaDownloadURL: "http://127.0.0.1:\(port)/app.ipa",
            bundleId: bundleId,
            version: version,
            title: title
        )

        let nwPort = NWEndpoint.Port(rawValue: port) ?? 8080
        let listener = try NWListener(using: .tcp, on: nwPort)
        listener.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .ready:
                    self?.isRunning = true
                case .failed, .cancelled:
                    self?.isRunning = false
                default:
                    break
                }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            Task { @MainActor in
                self?.handle(connection: connection)
            }
        }
        listener.start(queue: .global(qos: .userInitiated))
        self.listener = listener
    }

    func stop() {
        listener?.cancel()
        listener = nil
        isRunning = false
    }

    /// Triggers iOS OTA installation via `itms-services://`.
    /// Note: iOS requires HTTPS with a trusted certificate for `itms-services://` in production;
    /// local testing or TLS reverse-proxy should serve `/manifest.plist` over HTTPS.
    func triggerOTAInstall() {
        let manifestURL = "http://127.0.0.1:\(port)/manifest.plist"
        guard let encoded = manifestURL.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed),
              let url = URL(string: "itms-services://?action=download-manifest&url=\(encoded)") else {
            return
        }
        UIApplication.shared.open(url)
    }

    private func handle(connection: NWConnection) {
        connection.start(queue: .global(qos: .userInitiated))
        connection.receive(minimumIncompleteLength: 1, maximumLength: 8192) { [weak self] data, _, _, _ in
            guard let self, let data, let request = String(data: data, encoding: .utf8) else {
                connection.cancel()
                return
            }

            Task { @MainActor in
                let firstLine = request.components(separatedBy: "\r\n").first ?? ""
                if firstLine.contains("GET /manifest.plist") {
                    self.sendResponse(
                        connection: connection,
                        status: "200 OK",
                        contentType: "application/xml",
                        body: self.hostedManifestData ?? Data()
                    )
                } else if firstLine.contains("GET /app.ipa"), let ipaURL = self.hostedIPAURL,
                          let ipaData = try? Data(contentsOf: ipaURL) {
                    self.sendResponse(
                        connection: connection,
                        status: "200 OK",
                        contentType: "application/octet-stream",
                        body: ipaData
                    )
                } else {
                    self.sendResponse(
                        connection: connection,
                        status: "404 Not Found",
                        contentType: "text/plain",
                        body: Data("Not Found".utf8)
                    )
                }
            }
        }
    }

    private nonisolated func sendResponse(connection: NWConnection, status: String, contentType: String, body: Data) {
        let headers = [
            "HTTP/1.1 \(status)",
            "Content-Type: \(contentType)",
            "Content-Length: \(body.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")

        var packet = Data(headers.utf8)
        packet.append(body)
        connection.send(content: packet, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private func buildManifestPlist(ipaDownloadURL: String, bundleId: String, version: String, title: String) -> Data {
        let plist: [String: Any] = [
            "items": [
                [
                    "assets": [
                        [
                            "kind": "software-package",
                            "url": ipaDownloadURL
                        ]
                    ],
                    "metadata": [
                        "bundle-identifier": bundleId,
                        "bundle-version": version,
                        "kind": "software",
                        "title": title
                    ]
                ]
            ]
        ]
        return (try? PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)) ?? Data()
    }
}
