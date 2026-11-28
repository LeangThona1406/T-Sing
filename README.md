# KSign — iOS IPA Signer (SwiftUI)

កម្មវិធី **KSign** គឺជាគម្រោង iOS App (SwiftUI) សម្រាប់គ្រប់គ្រង និងចុះហត្ថលេខា (Sign) ឯកសារ `.ipa` ដោយប្រើ Apple Developer Certificate (`.p12` + `.mobileprovision`) ស្របច្បាប់។

## រចនាសម្ព័ន្ធគម្រោង (Project Structure)

- `project.yml` — ឯកសារកំណត់រចនាសម្ព័ន្ធសម្រាប់ **XcodeGen**
- `.github/workflows/build-ipa.yml` — GitHub Actions សម្រាប់ Build ទៅជា `KSign-unsigned.ipa` ដោយស្វ័យប្រវត្តិលើ macOS runner
- `KSign/Models/AppModels.swift` — Data models (`CertificateItem`, `IPAItem`, `SigningOptions`)
- `KSign/Services/CertificateManager.swift` — គ្រប់គ្រង `.p12` និងអានព័ត៌មាន `.mobileprovision`
- `KSign/Services/IPAManager.swift` — នាំចូល, ពន្លា, កែ `Info.plist` និងបង្ហាប់ `.ipa` ឡើងវិញដោយប្រើ `ZIPFoundation`
- `KSign/Services/LocalInstallServer.swift` — Local HTTP Server (`Network.framework`) និង `manifest.plist` សម្រាប់ `itms-services://`
- `KSign/Bridge/ZSignWrapper.mm` — Objective-C++ Bridge សម្រាប់ភ្ជាប់ជាមួយ `zsign` + `OpenSSL`
- `KSign/Views/` — ផ្ទាំង UI (`AppsView`, `CertificatesView`, `SigningSheetView`, `SettingsView`)

## របៀប Build ជា `.ipa` (ដោយមិនចាំបាច់មាន Mac ផ្ទាល់ខ្លួន)

1. បង្កើត Repository ថ្មីនៅលើ **GitHub** ហើយ Upload ឯកសារទាំងអស់ក្នុង Folder `KSign` ទៅកាន់ branch `main`។
2. ចូលទៅកាន់ផ្ទាំង **Actions** នៅលើ GitHub ហើយដំណើរការ workflow **Build KSign Unsigned IPA**។
3. ពេល Build ចប់ ទាញយក Artifact ឈ្មោះ `KSign-unsigned-ipa` ដើម្បីយកទៅ Sign ដំឡើងលើ iPhone/iPad (តាមរយៈ Sideloadly / AltStore)។

## របៀប Build នៅលើ macOS (Xcode)

```bash
brew install xcodegen
xcodegen generate
open KSign.xcodeproj
```

## ចំណាំសំខាន់សម្រាប់ការ Sign ពិតប្រាកដ (Production)

- ឯកសារ `KSign/Bridge/ZSignWrapper.mm` បច្ចុប្បន្នបានរៀបចំ Bridge និងការ Embed `embedded.mobileprovision` រួចជាស្រេច។ ដើម្បីឱ្យ App Sign Mach-O binary ពេញលេញលើទូរស័ព្ទ សូមបន្ថែម Source Code របស់ [zsign](https://github.com/zhlynn/zsign) និង `OpenSSL` ចូលក្នុង `KSign/Bridge/` រួចហៅ `ZSignAsset` / `SignFolder` នៅក្នុង `ZSignWrapper.mm`។
- សម្រាប់ការដំឡើង OTA (`itms-services://`) នៅលើ iOS ប្រព័ន្ធ iOS តម្រូវឱ្យ URL របស់ `manifest.plist` ប្រើ **HTTPS** ជាមួយវិញ្ញាបនបត្រដែលទុកចិត្ត (Trusted TLS/SSL)។
