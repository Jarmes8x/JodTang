# จดตังค์ (JodTang) — Flutter / Dart Edition

แอปบันทึกรายรับ-รายจ่ายสำหรับ iOS และ Android เขียนด้วย **Dart (Flutter)** พร้อมไอคอนแอป **jod tang** และเก็บข้อมูลแบบออฟไลน์ในเครื่อง

## วิธี Build เป็นไฟล์ iOS (.ipa) โดยไม่ต้องมีเครื่อง Mac (ฟรี)

เนื่องจาก Apple กำหนดว่าการคอมไพล์แอป iOS ต้องทำบน macOS โปรเจกต์นี้จึงเตรียม **GitHub Actions (macOS Cloud Runner)** ไว้ให้แล้วใน `.github/workflows/build-ios-android.yml`:

1. สร้าง Repository ใหม่บน [GitHub](https://github.com/new) (ตั้งเป็น Private หรือ Public ก็ได้)
2. อัปโหลดไฟล์ทั้งหมดในโฟลเดอร์ `jodtang_flutter` นี้ขึ้นไปที่ branch `main`
3. ไปที่แท็บ **Actions** บน GitHub → ระบบจะเริ่ม Build ให้อัตโนมัติทั้ง **JodTang-iOS-IPA** (`.ipa`) และ **JodTang-Android-APK** (`.apk`) (หรือกดปุ่ม **Run workflow** เองได้)
4. รอประมาณ 5–8 นาที เมื่อขึ้นสีเขียว ให้ดาวน์โหลดไฟล์ `JodTang-iOS-IPA` จากส่วน **Artifacts** ด้านล่าง

### วิธีติดตั้งไฟล์ `JodTang-iOS.ipa` ลง iPhone
- **แบบฟรี (ไม่ต้องจ่ายค่า Apple Developer รายปี)**: ใช้โปรแกรม **Sideloadly** หรือ **AltStore** บน Windows เสียบสาย USB กับ iPhone แล้วลากไฟล์ `JodTang-iOS.ipa` เพื่อเซ็นชื่อด้วย Apple ID ของคุณและติดตั้งลงเครื่องได้ทันที
- **แบบขึ้น TestFlight / App Store**: ต้องมีบัญชี Apple Developer Program (\$99/ปี) และเปิดบนเครื่อง Mac (Xcode) หรือใส่ใบรับรองใน Codemagic / GitHub Secrets

## วิธีรันทดสอบบนเครื่อง (กรณีติดตั้ง Flutter SDK แล้ว)

```bash
flutter create . --platforms=ios,android
flutter pub get
dart run flutter_launcher_icons
flutter run
```
