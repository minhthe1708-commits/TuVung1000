# Hướng dẫn build file .ipa miễn phí bằng GitHub Actions (không cần máy Mac)

## Bước 1: Đưa code lên GitHub
1. Tạo tài khoản miễn phí tại https://github.com và tạo 1 **New repository** (ví dụ: `TuVung1000`).
2. Giải nén tệp `TuVung1000_iOS_Source.zip`.
3. Tải **toàn bộ các tệp và thư mục bên trong `TuVung1000_iOS/`** lên thư mục gốc của repository (đảm bảo có thư mục `.github/workflows/build-ipa.yml` và tệp `project.yml` ở ngoài cùng).

## Bước 2: Tải file .ipa từ GitHub Actions
1. Vào tab **Actions** trên GitHub -> chọn workflow **Build Unsigned iOS IPA** (nếu chưa tự chạy thì bấm **Run workflow**).
2. Chờ khoảng 3–5 phút để máy ảo Mac của GitHub tự tạo project Xcode và build xong.
3. Bấm vào lần chạy vừa hoàn thành, cuộn xuống mục **Artifacts** và tải về tệp **TuVung1000-IPA** (giải nén sẽ được `TuVung1000.ipa`).

## Bước 3: Cài lên iPhone từ Windows
1. Tải và cài **Sideloadly** (https://sideloadly.io/) và **iTunes** (bản tải trực tiếp từ Apple, không dùng bản Microsoft Store) trên Windows.
2. Cắm iPhone vào máy tính bằng cáp USB, mở Sideloadly.
3. Kéo file `TuVung1000.ipa` vào Sideloadly, nhập Apple ID của bạn và bấm **Start** để cài vào iPhone.
4. Trên iPhone, vào **Cài đặt -> Cài đặt chung -> Quản lý VPN & Thiết bị** để bấm **Tin cậy (Trust)** Apple ID của bạn trước khi mở app.
