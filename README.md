# Exam Photos Resizer — Exam Photo & Document Resizer (Flutter)

A **100% offline, on-device** Flutter mobile app for resizing photos, signatures, thumb impressions, and documents to exact government exam and ID portal requirements — with **offline background correction**, **real DPI metadata headers**, **binary-search KB targeting**, **interactive aspect-ratio cropping**, **Kerala PSC Name & Date stamping**, **JPG / PNG / PDF output**, and an instant **English / Malayalam (`മല`) toggle**.

> **Note:** Preset specifications are editable starter defaults compiled from common Indian exam/ID guidelines. Always verify dimensions, DPI, and KB limits against the latest official notification before uploading.

## Built-in Presets (All Editable)
- **Kerala PSC (Thulasi):** Photo (`150 × 200 px`, `100 DPI`, `≤ 30 KB` JPG, Name & Date strip), Signature (`150 × 100 px`, `≤ 30 KB` JPG)
- **UPSC:** Photo (`400 × 400 px`, `20–200 KB`), Signature (`400 × 400 px`, `20–100 KB`)
- **SSC:** Photo (`3.5 × 4.5 cm` @ `200 DPI`, `20–50 KB`), Signature (`240 × 80 px`, `10–20 KB`)
- **NEET UG:** Passport (`3.5 × 4.5 cm` @ `300 DPI`, `10–200 KB`), Postcard (`4 × 6 in` @ `300 DPI`, `10–200 KB`), Signature (`140 × 60 px`, `4–30 KB`)
- **IBPS / SBI Bank:** Photo (`200 × 230 px`, `200 DPI`, `20–50 KB`), Signature (`140 × 60 px`, `200 DPI`, `10–20 KB`), Left Thumb Impression (`240 × 240 px`, `200 DPI`, `20–50 KB`)
- **Indian Passport / Visa / OCI:** `35 × 45 mm` @ `300 DPI`, `2 × 2 in` @ `300 DPI`
- **PAN Card (NSDL & UTIITSL):** Photo (`213 × 213 px`, `300 DPI`), NSDL Signature (`400 × 200 px`, `200 DPI`), UTIITSL Signature (`400 × 200 px`, `600 DPI`, B&W)
- **Document Scan:** A4 PDF (`210 × 297 mm`, `≤ 300 KB`)

## Key Technical Highlights
- **Offline Background Correction:** Border-seeded perceptual BFS flood-fill with feathered edges to replace or brighten wall backdrops (`White`, `Brighten Wall`, `Light Blue`, `Light Grey`), tap-to-sample background color, adjustable strength slider, and hold-to-compare original preview.
- **True DPI Metadata:** Writes JFIF `APP0` density tags for JPEG and `pHYs` chunks (with IEEE CRC32) for PNG, and calculates exact PDF page dimensions in points from `widthPx / dpi * 72`.
- **Target KB Compression:** Binary-searches JPEG quality (`95` down to `10`, or PDF embedded JPEG quality) so the final file fits strictly within `Max KB` while maximizing visual clarity.
- **Name & Date Strip:** Renders a sharp white bottom strip with candidate name and date (`DD-MM-YYYY`) using Flutter's `Canvas` + `TextPainter`.
- **Local Custom Presets:** Save and reuse custom presets offline via `SharedPreferences`.

## Run & Build
```bash
flutter pub get
flutter test
flutter build apk --release
```
Release APK output: `build/app/outputs/flutter-apk/app-release.apk`
