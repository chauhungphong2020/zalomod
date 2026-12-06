# Dép Lào

Bộ công cụ nhỏ cho Zalo trên iOS, viết bằng Objective-C runtime thuần (không cần Substrate/ElleKit), hỗ trợ `arm64` và `arm64e`.

© 2026 Châu Phong · MIT License
Liên hệ: Zalo 0833434322

## Tính năng

- **Vị trí giả (Fake GPS)** – chọn vị trí trên bản đồ (có tìm kiếm), nhập tọa độ, dán `lat, lon`, hoặc chọn địa điểm có sẵn.
- **Ghi âm cuộc gọi** – tự động lưu cuộc gọi thành file `.m4a` stereo (trái = micro của bạn, phải = đối phương); nghe lại, chia sẻ hoặc xóa ngay trong ứng dụng.
- **Cho phép chụp/quay màn hình** – chụp được những màn hình bị che đen khi chụp.
- **Chống thu hồi** – giữ lại tin nhắn người khác thu hồi (có nhật ký để chỉnh).
- **Nút Dép Lào** – biểu tượng nhỏ nằm cạnh biểu tượng quét mã ở màn hình chính, bấm để mở bảng điều khiển.

> Ghi âm cuộc gọi có thể cần sự đồng ý của người bên kia tùy theo nơi bạn sống. Hãy tự chịu trách nhiệm khi sử dụng.

## Build bằng GitHub Actions (không cần Mac)

1. Tạo repo mới trên GitHub, tải các file trong thư mục này lên. File `build.yml` phải nằm ở đường dẫn `.github/workflows/build.yml` (tạo bằng **Add file → Create new file**, gõ đường dẫn đó rồi dán nội dung).
2. Vào tab **Actions → Build Dep Lao → Run workflow**.
3. Khi có dấu ✅, tải `DepLao.dylib` ở mục **Releases** (hoặc ở phần Artifacts của lần chạy).
4. Dùng TrollFools (hoặc Sideloadly/ESign/Feather) để inject `DepLao.dylib` vào Zalo, thoát hẳn và mở lại Zalo.

## Build tại máy

Cần [Theos](https://theos.dev/) và iOS SDK 15+:

```bash
make FINALPACKAGE=1
# kết quả: .theos/obj/DepLao.dylib
```

## Đổi tên / tác giả

Sửa hai dòng đầu trong `LMCore.h`:

```objc
#define LM_BRAND   @"Dép Lào"
#define LM_AUTHOR  @"Châu Phong"
```

và dòng bản quyền trong `LICENSE`.

## Ghi công

- [fishhook](https://github.com/facebook/fishhook) © Facebook, Inc. (giấy phép BSD, xem `NOTICE-fishhook.txt`).
