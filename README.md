# CloudVietIOS

Ứng dụng lưu trữ đám mây cá nhân **CloudViet** dành cho iPhone và iPad, kết nối đồng bộ trực tiếp với **CloudViet Gateway (Web Hosting)** và kho lưu trữ bảo mật **Netlify Vault** (`cloudvietvn.netlify.app`).

---

## Kiến trúc hệ thống

```mermaid
flowchart LR
    subgraph Client["Thiết bị người dùng"]
        IOS["App CloudViet iOS\n(CloudViet.ipa)"]
        WEB["Trình duyệt Web\n(Upload / Share Gofile-style)"]
    end

    subgraph Gateway["Web Hosting (Node.js Gateway)"]
        AUTH["Xác thực Admin & Gói\nFree (1 GB) / Premium (10 GB)"]
        DAV["WebDAV & OCS API\n+ Chunked Streaming (4 MB)"]
    end

    subgraph Vault["Netlify Vault (cloudvietvn.netlify.app)"]
        EDGE["Edge Guard\nChặn 100% truy cập ngoài (403)\nWhitelist HMAC-SHA256 + IP"]
        BLOBS["Netlify Blobs\ncloudviet-chunks & cloudviet-meta"]
    end

    IOS <-->|"WebDAV / HTTPS"| DAV
    WEB <-->|"HTTPS Session"| AUTH
    AUTH <--> DAV
    DAV <-->|"X-Vault-Signature (HMAC)"| EDGE
    EDGE --> BLOBS
```

---

## Tính năng chính

- **Đồng bộ đa nền tảng:** Quản lý, tải lên và tải xuống tệp (`.ipa`, `.apk`, tài liệu, media) từ cả **App CloudViet iOS** và **Web Hosting**.
- **Bảo mật Zero-Trust tại Netlify Vault:** Mọi truy cập trực tiếp từ internet vào `https://cloudvietvn.netlify.app/api/*` đều bị Edge Function chặn (`403 Forbidden`), chỉ chấp nhận request có chữ ký HMAC-SHA256 hợp lệ từ Gateway/Admin được whitelist.
- **Hỗ trợ file lớn (Chunked Upload):** Tự động chia nhỏ tệp thành từng mảnh 4 MB để truyền qua Netlify Functions và lưu vào Netlify Blobs.
- **Quản lý dung lượng theo gói:**
  - **Free:** Tối đa `1 GB`
  - **Premium:** Tối đa `10 GB`
- **Chia sẻ tệp theo liên kết:** Tạo hoặc tắt liên kết tải xuống riêng tư kiểu Gofile / MediaFire ngay trên Web Gateway.

---

## Cấu trúc mã nguồn iOS

| Thành phần | Vai trò |
|---|---|
| `iOSClient/` | Giao diện và logic chính của ứng dụng CloudViet iOS (Swift / UIKit / SwiftUI) |
| `Brand/` | Cấu hình thương hiệu **CloudViet** (`NCBrand.swift`, `iOSClient.plist`, entitlements, launch screen) |
| `File Provider Extension/` | Tích hợp CloudViet vào ứng dụng **Files** trên iOS |
| `Share/` | Share Extension cho phép gửi tệp từ app khác lên CloudViet |
| `BackgroundUploadExtension/` | Hỗ trợ tải tệp chạy nền |
| `Widget/` | Widget hiển thị nhanh trên màn hình chính iOS |
| `.github/workflows/build-ipa.yml` | Tự động đóng gói `CloudViet.ipa` trên GitHub Actions |

---

## Build file `CloudViet.ipa` trên GitHub Private

1. Đẩy mã nguồn lên repository **Private** trên GitHub của bạn.
2. Vào tab **Actions** $\rightarrow$ chọn workflow **Build CloudViet IPA** $\rightarrow$ bấm **Run workflow** (hoặc tự động chạy khi push lên nhánh `main` / `master`).
3. Tải artifact **`CloudViet-IPA`** sau khi build hoàn tất để cài đặt lên thiết bị (qua AltStore / SideStore / TrollStore hoặc ký bằng chứng chỉ Apple Developer của bạn).

---

## Tác giả & Phát triển

- **Tác giả / Chủ sở hữu:** CloudViet Team (`ZheeDevTool`)
- **Kho lưu trữ dữ liệu:** `https://cloudvietvn.netlify.app`
- **Phiên bản:** CloudVietIOS 2026 (Private Edition)
