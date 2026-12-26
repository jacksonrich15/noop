# NOOP Sleep for iPhone

Personal noncommercial build for iOS 17 or later. The app has its own bundle identifier and keeps the default NOOP scores. The package does not include a Watch app, a widget extension, Live Activity rendering or direct HealthKit access. This keeps the signing setup to one iPhone target.

## Install using Apple tools

1. Connect the unlocked iPhone to the Mac with a data cable and accept the Trust prompt. In Xcode Settings → Apple Accounts, add your Apple Account. Enter credentials only in Apple's UI.
2. In the prepared source folder, open **Strand.xcodeproj** and let Xcode resolve the pinned packages. Choose the **NOOPiOS** scheme and your physical iPhone as the destination.
3. In the project navigator, select the blue Strand project, then **Targets → NOOPiOS → Signing & Capabilities**. Leave automatic signing on and choose your **Personal Team**. If Xcode reports a bundle ID conflict, change the prefix in Config/BundleIdSecrets.xcconfig to a unique reverse-domain value. Keep the same ID on future builds.
4. Enable Developer Mode on the iPhone under Settings → Privacy & Security when prompted, restart, and confirm. Press **⌘R** in Xcode. If iOS asks you to trust the developer, follow the device prompt in Settings → General → VPN & Device Management.
5. With a free team, run the same project again before seven days elapse. Do not delete the app to refresh it. Back up NOOP data before changing signing methods.

For a fresh Git checkout, copy Config/BundleIdSecrets.example.xcconfig to Config/BundleIdSecrets.xcconfig, set a unique BUNDLE_ID_PREFIX, and run `xcodegen generate` before step 2. The prepared folder already includes the project and prefix.

[Apple device guide](https://developer.apple.com/documentation/xcode/running-your-app-on-simulated-or-physical-devices) · [Free provisioning limits](https://developer.apple.com/help/account/basics/about-your-developer-account)

## Install using AltStore Classic

For background refresh, follow the [official Mac setup](https://faq.altstore.io/altstore-classic/how-to-install-altstore-macos). This involves trusting a third-party signing client. Transfer **NOOP-Sleep.ipa** to Files on the iPhone, then open AltStore Classic → My Apps → + and choose the file. The local ad hoc signature only checks package integrity. AltStore must sign it for your device. Adding the upstream NOOP source instead installs the upstream app.

[Check the refresh date](https://faq.altstore.io/altstore-classic/your-altstore) in My Apps. Keep AltServer running on your Mac, enable Finder Wi-Fi sync and let the phone connect on the same network regularly. Background refresh can fail. Use Refresh All before expiry if necessary. Refresh renews this build. New fork versions must be installed separately.

## First night

1. Check the strap model and firmware in WHOOP. Sync existing data in WHOOP before switching. Keep the membership during testing. Pairing may require reconnecting the official app later. A night synced by one app may be unavailable to the other.
2. Quit the official app. Leave Bluetooth on. Allow NOOP Sleep to use Bluetooth. Choose **WHOOP 5.0 / MG** if confirmed. Tap the sensor firmly and repeatedly until it flashes blue, then use **Live → Scan & Connect**. Accept iOS pairing. A live pulse alone does not prove that history sync works.
3. Finish the first sync. Leave the phone nearby overnight with Bluetooth on and NOOP Sleep in the background. Avoid force-quitting it. Record approximate bedtime and wake time independently.
4. In the morning let the sync finish. Open **Sleep → WHOOP 5 · Sleep comparison**. Check the date and the proportion of minutes with heart rate data before interpreting the estimates. If there is no detected night, the card shows coverage for the past 12 hours. If the last scored night is older, it shows the date for that older night. A full night needs testing on your own firmware.
5. For a missing night, keep the local sleep and connection diagnostics. Review them for device identifiers and health data before sharing. Do not reset the strap or delete the app to troubleshoot a gap.

## What changed

Based on ryanbr/noop at 2a1de760. Includes [#2946](https://github.com/ryanbr/noop/pull/2946) for iOS background reconnection and log scanning, [#2849](https://github.com/ryanbr/noop/pull/2849) and [#3007](https://github.com/ryanbr/noop/pull/3007) for gap handling, and [#3002](https://github.com/ryanbr/noop/pull/3002) for the placeholder clock label. Duplicate peripheral matches now prefer the active WHOOP record. This does not migrate previously split data.

Adapted [#2823](https://github.com/ryanbr/noop/pull/2823) and [#2824](https://github.com/ryanbr/noop/pull/2824) for the 5/MG backlog and newest-page clock. This build queries backlog on each pass, checks the expected successful response layout and avoids guessing an oldest timestamp from the WHOOP 4 scan. It does not rewind the strap's history pointer, change firmware, or recover previously acknowledged records.

The optional iPhone-only comparison uses [wearable5.0 f2963c1](https://github.com/LeonardSEO/wearable5.0/blob/f2963c19c5b159f6b6a4b8ebc9b816e30aa1b870/re/score_formulas.py) and majcheradam/whoop-formulas. See StrandiOS/Resources/WearableNotices.txt and LICENSE. No changes to Android scoring, persisted NOOP scores or exports. Estimates use NOOP's selected sleep, its personal baseline and available consistency data. Debt starts at zero up to eight earlier nights back. Sleep need includes detected intervening naps and available strain. Recovery requires current HRV plus ten earlier valid HRV nights. Strain uses waking minute averages, the profile maximum, prior resting HR and eligible lifting or skiing sessions. Under 80% waking minute coverage, the comparison omits that strain adjustment. Zones use minute means. Imported records can contribute. These adaptations and the limited evidence behind the models mean results may differ from WHOOP. No new sleep-stage classifier or clinical claims.
