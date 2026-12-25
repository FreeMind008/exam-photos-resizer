# Exam Photos Resizer — Prebuilt Android APK

Download the latest release APK directly:
- **[Exam-Photos-Resizer-v1.0.1.apk](./Exam-Photos-Resizer-v1.0.1.apk)** (`58.3 MB`)

### What's fixed in v1.0.1
- Fixed corrupted/garbled cropped image artifacts by switching both `CropScreen` and `StampRenderer` from GPU `ui.Picture.toImage()` to 100% pure-Dart CPU rendering.
- Added a **Save Location popup** when saving: **Save directly to Downloads** (via Android `MediaStore`, immediately visible in Files → Downloads & upload pickers, plus an **Open Downloads** button) or **Choose folder & name (Save As)** via the system file picker.

Source code is on the [`main`](https://github.com/FreeMind008/exam-photos-resizer) branch.
