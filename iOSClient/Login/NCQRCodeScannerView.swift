// SPDX-FileCopyrightText: Nextcloud GmbH
// SPDX-FileCopyrightText: 2026 CloudViet contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import AVFoundation
import SwiftUI
import UIKit

struct NCLoginQRPayload: Sendable {
    let server: URL
    let user: String
    let password: String

    static func parse(_ raw: String) -> NCLoginQRPayload? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        // 1. JSON format: {"server":"...","user":"...","password":"..."}
        if trimmed.hasPrefix("{"), let data = trimmed.data(using: .utf8),
           let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            let serverStr = (json["server"] as? String) ?? (json["url"] as? String) ?? (json["host"] as? String)
            let userStr = (json["user"] as? String) ?? (json["username"] as? String)
            let passStr = (json["password"] as? String) ?? (json["pass"] as? String) ?? (json["token"] as? String)
            if let serverStr, let url = normalizeServerURL(serverStr),
               let userStr, !userStr.isEmpty,
               let passStr, !passStr.isEmpty {
                return NCLoginQRPayload(server: url, user: userStr, password: passStr)
            }
        }

        // 2. Nextcloud / CloudViet deep link: nc://login/server:https://...&user:...&password:...
        //    or cloudviet://login/server:...&user:...&password:...
        if let range = trimmed.range(of: "login/") {
            let paramsPart = String(trimmed[range.upperBound...])
            var dict: [String: String] = [:]
            for pair in paramsPart.split(separator: "&") {
                if let colonIdx = pair.firstIndex(of: ":") {
                    let key = String(pair[..<colonIdx]).lowercased()
                    let val = String(pair[pair.index(after: colonIdx)...]).removingPercentEncoding ?? String(pair[pair.index(after: colonIdx)...])
                    dict[key] = val
                } else if let eqIdx = pair.firstIndex(of: "=") {
                    let key = String(pair[..<eqIdx]).lowercased()
                    let val = String(pair[pair.index(after: eqIdx)...]).removingPercentEncoding ?? String(pair[pair.index(after: eqIdx)...])
                    dict[key] = val
                }
            }
            if let serverStr = dict["server"] ?? dict["url"],
               let url = normalizeServerURL(serverStr),
               let user = dict["user"] ?? dict["username"], !user.isEmpty,
               let password = dict["password"] ?? dict["pass"] ?? dict["token"], !password.isEmpty {
                return NCLoginQRPayload(server: url, user: user, password: password)
            }
        }

        // 3. Standard query URL: cloudviet://login?server=...&user=...&password=...
        if let components = URLComponents(string: trimmed), let items = components.queryItems {
            let map = Dictionary(uniqueKeysWithValues: items.compactMap { item in
                item.value.map { (item.name.lowercased(), $0) }
            })
            if let serverStr = map["server"] ?? map["url"],
               let url = normalizeServerURL(serverStr),
               let user = map["user"] ?? map["username"], !user.isEmpty,
               let password = map["password"] ?? map["pass"] ?? map["token"], !password.isEmpty {
                return NCLoginQRPayload(server: url, user: user, password: password)
            }
        }

        return nil
    }

    private static func normalizeServerURL(_ value: String) -> URL? {
        var str = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if !str.lowercased().hasPrefix("http://") && !str.lowercased().hasPrefix("https://") {
            str = "https://" + str
        }
        while str.hasSuffix("/") {
            str.removeLast()
        }
        return URL(string: str)
    }
}

struct NCQRCodeScannerView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var languageManager = NCAppLanguageManager.shared
    @State private var manualInput = ""
    @State private var errorMessage: String?
    @State private var cameraAuthorized = AVCaptureDevice.authorizationStatus(for: .video) == .authorized

    let onScanned: (NCLoginQRPayload) -> Void

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                ZStack {
                    if cameraAuthorized {
                        QRCameraPreview { code in
                            handleScannedCode(code)
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    } else {
                        RoundedRectangle(cornerRadius: 16)
                            .fill(Color.secondary.opacity(0.15))
                            .overlay {
                                VStack(spacing: 10) {
                                    Image(systemName: "qrcode.viewfinder")
                                        .font(.system(size: 48))
                                        .foregroundStyle(Color(uiColor: NCBrandColor.shared.customer))
                                    Text(languageManager.text(
                                        vi: "Cần quyền Camera để quét mã QR đăng nhập.",
                                        en: "Camera permission is required to scan the login QR code."
                                    ))
                                    .font(.subheadline)
                                    .multilineTextAlignment(.center)
                                    .padding(.horizontal)
                                    Button(languageManager.text(vi: "Cấp quyền Camera", en: "Allow Camera")) {
                                        requestCamera()
                                    }
                                    .buttonStyle(.borderedProminent)
                                    .tint(Color(uiColor: NCBrandColor.shared.customer))
                                }
                            }
                    }

                    RoundedRectangle(cornerRadius: 16)
                        .stroke(Color(uiColor: NCBrandColor.shared.customer), lineWidth: 2)
                }
                .frame(height: 280)

                VStack(alignment: .leading, spacing: 8) {
                    Text(languageManager.text(
                        vi: "Hoặc dán chuỗi QR / liên kết đăng nhập:",
                        en: "Or paste QR string / login link:"
                    ))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.secondary)

                    HStack {
                        TextField("cloudviet://login?server=...&user=...&password=...", text: $manualInput)
                            .textFieldStyle(.roundedBorder)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        Button(languageManager.text(vi: "Áp dụng", en: "Apply")) {
                            handleScannedCode(manualInput)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Color(uiColor: NCBrandColor.shared.customer))
                        .disabled(manualInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }

                if let errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                Spacer()
            }
            .padding()
            .navigationTitle(languageManager.text(vi: "Quét mã QR", en: "Scan QR Code"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(languageManager.text(vi: "Đóng", en: "Close")) {
                        dismiss()
                    }
                }
            }
            .onAppear {
                requestCamera()
            }
        }
    }

    private func requestCamera() {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            cameraAuthorized = true
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { granted in
                Task { @MainActor in
                    cameraAuthorized = granted
                }
            }
        default:
            cameraAuthorized = false
        }
    }

    private func handleScannedCode(_ code: String) {
        if let payload = NCLoginQRPayload.parse(code) {
            errorMessage = nil
            onScanned(payload)
            dismiss()
        } else {
            errorMessage = languageManager.text(
                vi: "Mã QR không hợp lệ. Cần chứa server, tên đăng nhập và mật khẩu.",
                en: "Invalid QR code. Must contain server, username, and password."
            )
        }
    }
}

private struct QRCameraPreview: UIViewControllerRepresentable {
    let onCodeDetected: (String) -> Void

    func makeUIViewController(context: Context) -> QRCameraViewController {
        let controller = QRCameraViewController()
        controller.onCodeDetected = onCodeDetected
        return controller
    }

    func updateUIViewController(_ uiViewController: QRCameraViewController, context: Context) {}
}

private final class QRCameraViewController: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var onCodeDetected: ((String) -> Void)?
    private let captureSession = AVCaptureSession()
    private var previewLayer: AVCaptureVideoPreviewLayer?
    private var didDetect = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black

        guard let videoDevice = AVCaptureDevice.default(for: .video),
              let videoInput = try? AVCaptureDeviceInput(device: videoDevice),
              captureSession.canAddInput(videoInput) else {
            return
        }
        captureSession.addInput(videoInput)

        let metadataOutput = AVCaptureMetadataOutput()
        guard captureSession.canAddOutput(metadataOutput) else { return }
        captureSession.addOutput(metadataOutput)
        metadataOutput.setMetadataObjectsDelegate(self, queue: .main)
        metadataOutput.metadataObjectTypes = [.qr]

        let layer = AVCaptureVideoPreviewLayer(session: captureSession)
        layer.videoGravity = .resizeAspectFill
        layer.frame = view.bounds
        view.layer.addSublayer(layer)
        previewLayer = layer

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            self?.captureSession.startRunning()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        previewLayer?.frame = view.bounds
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        if captureSession.isRunning {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.captureSession.stopRunning()
            }
        }
    }

    func metadataOutput(_ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject], from connection: AVCaptureConnection) {
        guard !didDetect,
              let readable = metadataObjects.first as? AVMetadataMachineReadableCodeObject,
              let value = readable.stringValue else {
            return
        }
        didDetect = true
        onCodeDetected?(value)
    }
}
