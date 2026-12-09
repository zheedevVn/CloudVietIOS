// SPDX-FileCopyrightText: Nextcloud GmbH
// SPDX-FileCopyrightText: 2026 CloudViet contributors
// SPDX-License-Identifier: GPL-3.0-or-later

import NextcloudKit
import SwiftUI
import UIKit

/// CloudViet onboarding and login view with Vietnamese-first bilingual UI, direct login, QR scanner, and in-app sign up.
struct NCAccountSetupView: View {
    @Bindable var model: NCAccountSetupModel
    @State private var languageManager = NCAppLanguageManager.shared

    @State private var username: String = ""
    @State private var password: String = ""
    @State private var showPassword = false
    @State private var isLoggingIn = false
    @State private var errorMessage: String?

    @State private var isShowingQRScanner = false
    @State private var signUpWebURL: URL?

    private var brandColor: Color {
        Color(uiColor: NCBrandColor.shared.customer)
    }

    private var serverHostString: String {
        let host = NCBrandOptions.shared.linkLoginHost.trimmingCharacters(in: .whitespacesAndNewlines)
        return host.isEmpty ? "https://cloudviet.mmovn.space" : host
    }

    var body: some View {
        ZStack {
            if model.showsOnboarding {
                onboardingView
                    .transition(.opacity)
            } else {
                loginView
                    .transition(.opacity)
            }
        }
        .alert(NSLocalizedString("_ssl_certificate_untrusted_", comment: ""), isPresented: $model.isPresentingCertificatePrompt) {
            Button(NSLocalizedString("_yes_", comment: "")) {
                model.answer(true)
            }
            Button(NSLocalizedString("_no_", comment: "")) {
                model.answer(false)
            }
            Button(NSLocalizedString("_certificate_details_", comment: "")) {
                model.presentCertificateDetails()
            }
        } message: {
            Text(NSLocalizedString("_connect_server_anyway_", comment: ""))
        }
        .alert(NSLocalizedString("_warning_", comment: ""), isPresented: $model.isPresentingInsecureConnectionPrompt) {
            Button(NSLocalizedString("_cancel_", comment: ""), role: .cancel) {
                model.answer(false)
            }
            Button(NSLocalizedString("_continue_", comment: ""), role: .destructive) {
                model.answer(true)
            }
        } message: {
            Text(NSLocalizedString("_https_failed_try_http_", comment: ""))
        }
        .sheet(isPresented: $model.isPresentingCertificateDetails) {
            certificateDetailsView(host: model.certificateHost, title: NSLocalizedString("_certificate_view_", comment: "")) {
                model.certificateDetailsDidClose()
            }
        }
        .sheet(isPresented: $isShowingQRScanner) {
            NCQRCodeScannerView { payload in
                username = payload.user
                password = payload.password
                Task {
                    await performDirectLogin(overrideHost: payload.server)
                }
            }
        }
        .sheet(item: $signUpWebURL) { url in
            NCWebSheetView(url: url)
        }
        .onAppear {
            model.presenter?.setNeedsUpdateOfSupportedInterfaceOrientations()
        }
        .onDisappear {
            model.answer(false)
        }
    }

    // MARK: - Language Switcher

    private var languageSwitcher: some View {
        HStack(spacing: 4) {
            ForEach(NCAppLanguage.allCases) { lang in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) {
                        languageManager.setLanguage(lang)
                    }
                } label: {
                    Text(lang.shortCode)
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(languageManager.current == lang ? Color.white : Color.white.opacity(0.18))
                        .foregroundStyle(languageManager.current == lang ? brandColor : Color.white)
                        .clipShape(Capsule())
                }
            }
        }
    }

    // MARK: - Onboarding View

    private var onboardingView: some View {
        ZStack {
            LinearGradient(
                colors: [brandColor, brandColor.opacity(0.85)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 24) {
                HStack {
                    Spacer()
                    languageSwitcher
                }
                .padding(.horizontal, 20)
                .padding(.top, 8)

                Spacer()

                Image("logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 120, height: 72)

                Text(languageManager.text(
                    vi: "Chào mừng đến với CloudViet",
                    en: "Welcome to CloudViet"
                ))
                .font(.title.bold())
                .foregroundStyle(.white)
                .multilineTextAlignment(.center)

                VStack(alignment: .leading, spacing: 14) {
                    featureRow(
                        icon: "lock.shield.fill",
                        text: languageManager.text(
                            vi: "Lưu trữ đám mây bảo mật với CloudViet Vault",
                            en: "Secure cloud storage powered by CloudViet Vault"
                        )
                    )
                    featureRow(
                        icon: "arrow.triangle.2.circlepath.circle.fill",
                        text: languageManager.text(
                            vi: "Đồng bộ ảnh, tài liệu & chia sẻ link nhanh chóng",
                            en: "Fast file sync, photo backup & link sharing"
                        )
                    )
                    featureRow(
                        icon: "qrcode.viewfinder",
                        text: languageManager.text(
                            vi: "Đăng nhập trực tiếp hoặc quét mã QR tiện lợi",
                            en: "Direct sign-in or instant QR code login"
                        )
                    )
                    featureRow(
                        icon: "globe",
                        text: languageManager.text(
                            vi: "Hỗ trợ song ngữ Tiếng Việt & English",
                            en: "Bilingual Vietnamese & English support"
                        )
                    )
                }
                .padding(20)
                .background(Color.white.opacity(0.12))
                .clipShape(RoundedRectangle(cornerRadius: 16))
                .padding(.horizontal, 20)

                Spacer()

                Button {
                    withAnimation {
                        model.finishOnboarding()
                    }
                } label: {
                    Text(languageManager.text(vi: "Bắt đầu ngay", en: "Get Started"))
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                        .background(Color.white)
                        .foregroundStyle(brandColor)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 28)
            }
        }
    }

    private func featureRow(icon: String, text: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(Color(red: 0.98, green: 0.80, blue: 0.08))
                .frame(width: 26)
            Text(text)
                .font(.subheadline)
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Login View

    private var loginView: some View {
        ZStack {
            LinearGradient(
                colors: [brandColor, brandColor.opacity(0.88)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            ScrollView {
                VStack(spacing: 20) {
                    HStack {
                        if let onCancel = model.configuration.onCancel {
                            Button {
                                onCancel()
                            } label: {
                                Text(languageManager.text(vi: "Hủy", en: "Cancel"))
                                    .font(.subheadline.weight(.semibold))
                                    .foregroundStyle(.white)
                            }
                        }
                        Spacer()
                        languageSwitcher
                    }
                    .padding(.top, 8)

                    VStack(spacing: 8) {
                        Image("logo")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 110, height: 64)

                        Text("CloudViet")
                            .font(.title.bold())
                            .foregroundStyle(.white)

                        Text(languageManager.text(
                            vi: "Đăng nhập để truy cập kho lưu trữ của bạn",
                            en: "Sign in to access your cloud storage"
                        ))
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.9))

                        HStack(spacing: 6) {
                            Image(systemName: "lock.fill")
                                .font(.caption2)
                            Text("cloudviet.mmovn.space")
                                .font(.caption.weight(.medium))
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 5)
                        .background(Color.white.opacity(0.16))
                        .foregroundStyle(.white)
                        .clipShape(Capsule())
                    }
                    .padding(.vertical, 4)

                    // Login Card
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(languageManager.text(vi: "Tên đăng nhập", en: "Username"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            TextField(languageManager.text(vi: "Nhập tên đăng nhập", en: "Enter username"), text: $username)
                                .textFieldStyle(.roundedBorder)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        VStack(alignment: .leading, spacing: 6) {
                            Text(languageManager.text(vi: "Mật khẩu", en: "Password"))
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            HStack {
                                Group {
                                    if showPassword {
                                        TextField(languageManager.text(vi: "Nhập mật khẩu", en: "Enter password"), text: $password)
                                    } else {
                                        SecureField(languageManager.text(vi: "Nhập mật khẩu", en: "Enter password"), text: $password)
                                    }
                                }
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()

                                Button {
                                    showPassword.toggle()
                                } label: {
                                    Image(systemName: showPassword ? "eye.slash" : "eye")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color(uiColor: .secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        }

                        if let errorMessage {
                            Text(errorMessage)
                                .font(.footnote)
                                .foregroundStyle(.red)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        // Primary Sign In button
                        Button {
                            Task {
                                await performDirectLogin()
                            }
                        } label: {
                            HStack {
                                if isLoggingIn {
                                    ProgressView()
                                        .tint(.white)
                                }
                                Text(isLoggingIn
                                     ? languageManager.text(vi: "Đang đăng nhập...", en: "Signing in...")
                                     : languageManager.text(vi: "Đăng nhập", en: "Sign In"))
                                .font(.headline)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 13)
                            .background(brandColor)
                            .foregroundStyle(.white)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .disabled(isLoggingIn)

                        // QR Code Login & Sign Up row
                        HStack(spacing: 10) {
                            Button {
                                isShowingQRScanner = true
                            } label: {
                                Label(
                                    languageManager.text(vi: "Quét mã QR", en: "QR Login"),
                                    systemImage: "qrcode.viewfinder"
                                )
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(brandColor.opacity(0.12))
                                .foregroundStyle(brandColor)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }

                            Button {
                                if let url = URL(string: serverHostString) {
                                    signUpWebURL = url
                                }
                            } label: {
                                Label(
                                    languageManager.text(vi: "Đăng ký", en: "Sign Up"),
                                    systemImage: "person.badge.plus"
                                )
                                .font(.subheadline.weight(.semibold))
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(brandColor.opacity(0.12))
                                .foregroundStyle(brandColor)
                                .clipShape(RoundedRectangle(cornerRadius: 10))
                            }
                        }

                        Text(languageManager.text(
                            vi: "Nếu bạn chưa có tài khoản, bấm Đăng ký để tạo tài khoản trên cloudviet.mmovn.space, sau đó nhập Tên đăng nhập & Mật khẩu ở trên.",
                            en: "If you don't have an account yet, tap Sign Up to register on cloudviet.mmovn.space, then sign in above."
                        ))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(20)
                    .background(Color(uiColor: .systemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 18))
                    .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 28)
            }
        }
        .onAppear {
            model.loginDidAppear()
        }
    }

    // MARK: - Direct Login

    private func performDirectLogin(overrideHost: URL? = nil) async {
        errorMessage = nil
        let cleanUser = username.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !cleanUser.isEmpty, !password.isEmpty else {
            errorMessage = languageManager.text(
                vi: "Vui lòng nhập đầy đủ tên đăng nhập và mật khẩu.",
                en: "Please enter both username and password."
            )
            return
        }

        guard let hostURL = overrideHost ?? URL(string: serverHostString) else {
            errorMessage = languageManager.text(vi: "Địa chỉ máy chủ không hợp lệ.", en: "Invalid server URL.")
            return
        }

        isLoggingIn = true
        defer { isLoggingIn = false }

        do {
            try await model.addAccount(host: hostURL, user: cleanUser, password: password)
        } catch let nkError as NKError {
            errorMessage = nkError.errorDescription.isEmpty
                ? languageManager.text(
                    vi: "Đăng nhập thất bại. Vui lòng kiểm tra tài khoản hoặc trạng thái duyệt.",
                    en: "Sign in failed. Please check your credentials or approval status."
                )
                : nkError.errorDescription
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Whether the setup is the root of the window or presented in it, with anything it presents on top.
    static func isShown(in window: UIWindow?) -> Bool {
        var viewController = window?.rootViewController

        while let current = viewController {
            if current is UIHostingController<NCAccountSetupView> {
                return true
            }
            viewController = current.presentedViewController
        }

        return false
    }

    /// The setup in a full screen controller, for the root of a window or to present on the tab bar.
    static func viewController(controller: NCMainTabBarController? = nil) -> UIViewController {
        let model = NCAccountSetupModel(controller: controller)
        let viewController = UIHostingController(rootView: NCAccountSetupView(model: model))

        viewController.modalPresentationStyle = .fullScreen
        viewController.view.backgroundColor = NCBrandColor.shared.customer
        model.presenter = viewController

        return viewController
    }
}

extension URL: @retroactive Identifiable {
    public var id: String { absoluteString }
}
