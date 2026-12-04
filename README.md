# Unspliced

**Unspliced** is a fork of [opencast](https://github.com/connlark/opencast) by Connor Larkin. Both are open source under the [MIT License](LICENSE); the fork keeps opencast's copyright notice and adds its own. Third-party licenses for code and models bundled in the app (curl, WhisperKit/Argmax OSS, swift-transformers, OpenAI Whisper) are shown in the app under Settings › About › Acknowledgements and kept in `OpenCast/Resources/Acknowledgements/`.

The rest of this README is opencast's own description. Internal names (targets, modules, bundle IDs `mk.lan.opencast*`, the `opencast://` URL scheme) keep the opencast name so upstream changes still merge cleanly.

---

<img src="Server/Website/public/brand/icon-light-192.png" alt="opencast app icon" width="96">

# the open source podcast app that skips the ads

**opencast** is a native iPhone and iPad podcast app. Your phone transcribes an episode, opencast finds the ad breaks in the transcript and skips them, and one tap undoes a skip. It is free, and it works with any RSS feed.

no account. no tracking. no ads of our own.

<p>
  <a href="https://apps.apple.com/us/app/opencast/id6766770733"><img src="Server/Website/public/badges/app-store-badge-black.svg" alt="Download opencast on the App Store" height="40"></a>
</p>

[![Apple CI](https://img.shields.io/github/actions/workflow/status/connlark/opencast/apple-ci.yml?branch=main&label=Apple%20CI&logo=apple)](https://github.com/connlark/opencast/actions/workflows/apple-ci.yml) [![Server CI](https://img.shields.io/github/actions/workflow/status/connlark/opencast/server-ci.yml?branch=main&label=Server%20CI&logo=cloudflare)](https://github.com/connlark/opencast/actions/workflows/server-ci.yml)
## why opencast

| skips the ads | yours |
| :--- | :--- |
| **Transcribed on your phone.** Download an episode and opencast transcribes it on device with Apple Speech or Whisper, then marks every promo and sponsor read on the timeline and in the transcript. | **No account, no tracking.** No opencast login, no analytics SDK, no ads of our own. Subscriptions and progress sync through your private iCloud when you turn it on. |
| **Skipped, with an undo.** High-confidence breaks skip automatically and a small red pill says "Skipped promo. Tap to undo." Borderline sponsor reads are marked, never skipped. | **Any RSS feed.** Find a show in the directory or paste its feed URL. Nothing between you and your subscriptions rearranges them. |
| **Reads the episode.** Tap-to-seek transcripts with follow-along highlighting, full-text search across everything ever said in your library, generated chapters and summaries with your own AI key (optional), and Voice Boost. | **Native throughout.** SwiftUI on iOS 27, CarPlay and Siri, Up Next, sleep timer, per-show intro and outro skip, OPML, downloads, app icons. MIT-licensed. |

![Four opencast screens: Now Playing with a skipped promo, the Sound Lab, a transcript with a flagged sponsor read, and the Library](Screenshots/readme-showcase.png)

## Privacy, plainly

opencast has no ads, tracking SDKs, or account sign-in. Subscriptions and listening progress can sync through your private iCloud database; caches and downloads remain on your device.



Read the [plain-language privacy policy](https://support.opencast.mobile/privacy) for more.

## Build from source

You will need macOS, Xcode 27 or later, Swift 6.4, and an iOS 27.1 or later simulator.

```zsh
git clone https://github.com/connlark/opencast.git
cd opencast
open opencast.xcodeproj
```

Select the `OpenCast` scheme, choose an iPhone or iPad running iOS 27.1 or later, and press Run. A simulator build does **not** require a Cloudflare deployment: RSS, the local library, playback, downloads, Voice Boost, and local persistence are all part of the app checkout.

New-episode notifications are pushed by your own deployment of [`Server/NotificationsWorker`](Server/NotificationsWorker/README.md) and [`Server/FeedPollingWorker`](Server/FeedPollingWorker/README.md). Set `NOTIFICATIONS_WORKER` (host and optional path, without `https://`) in `Config/Secrets.xcconfig`; the app registers with App Attest and APNs, which needs a physical device.

Ad detection and Chapters & Summary run on the device and call Google Gemini or OpenAI with the listener's own key from Settings › AI Services. Without one they use a built-in Gemini key: copy `Config/Secrets.xcconfig.example` to `Config/Secrets.xcconfig` (git-ignored), set `GEMINI_API_KEY`, and rebuild. The key is embedded in the built app, so restrict it to your bundle identifier in Google Cloud. Whisper models download from Hugging Face at pinned revisions and are checked against pinned hashes.

<details>
<summary><strong>Running on a physical device</strong></summary>

Use your own Apple development team and unique bundle identifiers for the app, both notification extensions, and the `OpenCastWidgets` extension. Update the iCloud container to one your team controls and enable Siri for the App ID and provisioning profile. Create an App Group owned by your team and enable it for both the app and widget. Replace `group.com.connor.opencast` in the three app entitlement files under `OpenCast/Resources/`, in `OpenCastWidgets/OpenCastWidgets.entitlements`, and in `ResumeWidgetSnapshot.appGroup` (`OpenCast/Widgets/ResumeWidgetSnapshot.swift`) with the same group identifier. CarPlay audio is granted by Apple per team; remove `com.apple.developer.carplay-audio` from the selected entitlements file if your team does not have it. Private Cloud Compute is granted per team the same way and backs transcript Recap and Ask. The entitlement files leave `com.apple.developer.private-cloud-compute` out and `OpenCastPrivateCloudCompute` in `OpenCast/Resources/Info.plist` is `false`; if your team has the capability, add the entitlement and set the key to `true` together. Without the entitlement, iOS still reports the model as available and a request crashes inside Foundation Models, so the key must never be `true` without it. While it is `false`, Recap and Ask are hidden.

</details>

## Project map

| Area | What lives there |
| --- | --- |
| [`OpenCast/`](OpenCast/) | SwiftUI app, SwiftData stores, playback and feature UI, resources, and platform integrations |
| [`OpenCastNotificationService/`](OpenCastNotificationService/) and [`OpenCastNotificationContent/`](OpenCastNotificationContent/) | Rich new-episode notification extensions |
| [`OpenCastWidgets/`](OpenCastWidgets/) | Resume-playback Home Screen widget, sharing a local snapshot with the app |
| [`OpenCastCore`](Packages/OpenCastCore/) | Podcast domain types, RSS parsing, feed identity, and directory search |
| [`OpenCastPlayback`](Packages/OpenCastPlayback/) | AVFoundation playback, remote commands, and Voice Boost integration |
| [`OpenCastTranscription`](Packages/OpenCastTranscription/) | Apple Speech and vendored WhisperKit transcription support |
| [`OpenCastVoiceBoost`](Packages/OpenCastVoiceBoost/) | Native Swift/C voice-processing library and lab tools |
| [`Server/`](Server/) | Optional Cloudflare Workers and the opencast marketing/support site |

The app is intentionally native-first: SwiftUI, Observation, SwiftData, AVFoundation, MediaPlayer, CloudKit, and first-party DSP. The Swift code uses Swift 6 strict concurrency.

## Optional services

The app no longer depends on any of the Workers in `Server/`; they remain as disabled, self-hostable templates.

| Capability | Setup guide |
| --- | --- |
| Marketing, support, and privacy site | [`Website`](Server/Website/README.md) |

## Contributing

Issues and pull requests are welcome!

Need help using the app? Visit [support.opencast.mobile](https://support.opencast.mobile). For bugs and feature ideas, [open an issue](https://github.com/connlark/opencast/issues)!

## License

opencast is available under the [MIT License](LICENSE). _Vendored components retain their own attribution and license files._
