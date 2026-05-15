# PLUMM
<div align="center">

[![License: AGPL v3](https://img.shields.io/badge/License-AGPL_v3-blueviolet.svg)](https://www.gnu.org/licenses/agpl-3.0)
[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter)](https://flutter.dev)
[![GitHub Release](https://img.shields.io/github/v/release/ArtificialT800/PLUMM?color=blueviolet)](https://github.com/ArtificialT800/PLUMM/releases)

**Your music. Your way.**

Local. Private. No ads. No limits.

[Download APK](https://github.com/ArtificialT800/PLUMM/releases) &nbsp;

  <img src="screenshots/onboarding.png" alt="PLUMM - Your music. Your way." width="100%">
</div>

## What is PLUMM?

PLUMM is a local-first offline music player for Android. No accounts, no streaming, no ads, no cloud. Your music lives on your device and stays there.

Built for people who own their music and want a player that respects that.

---

## Screenshots

| Home | Now Playing | Lyrics | Artist |
|------|-------------|--------|--------|
| ![Home](screenshots/home_screen.png) | ![Now Playing](screenshots/now_playing.png) | ![Lyrics](screenshots/lyrics_screen.png) | ![Artist](screenshots/artist.png) |

---

## Features

**Playback**
- MP3 and M4A playback with background audio and lock screen controls
- Queue with drag-to-reorder, shuffle, repeat (off / all / one)
- Crossfade between songs
- Sleep timer with live countdown
- Volume control and seek bar
**Library**
- Browse by Songs, Artists, and Albums
- 6 sort options - title, artist, date added (ascending and descending)
- Real-time search across songs, artists, albums, and playlists
- Filter by custom music folders
- Tab pills hide on scroll and snap back - title always visible
- Songs under 30 seconds automatically filtered out
**Lyrics**
- Synced and plain lyrics with real-time scrolling highlight
- Embedded ID3 tag first, lrclib.net API as fallback
- Offline cache - lyrics load once, stay forever
- Live sync offset adjuster
**Playlists**
- Create, rename, delete, and reorder playlists
- Import playlists from a `.plumm` file
- 4-tier fuzzy matching handles accents, alternate titles, and remaster suffixes
- Drag-to-reorder songs, custom covers from gallery or remote URL
**WiFi Transfer**
- Transfer music wirelessly from your PC - no cables, no accounts
- Drag and drop MP3 and M4A files from any browser on the same network
- Import `.plumm` playlist files over the same connection
- Live transfer log
**Stats**
- Monthly top songs and artists
- Annual Music Wrapped with animated slides, personality tag, and shareable card
- All stats use a 5-second play threshold to filter accidental plays
**Privacy and Data**
- Zero network connections for core features
- Optional: artist photos from Deezer, lyrics from lrclib.net - both read-only
- No analytics, no tracking, no data collection of any kind
- Backup and restore your library data
- Hide songs without deleting them
- Edit song genres without touching the file
- `hasFragileUserData` - Android prompts to keep your data on uninstall
---

## Download

**Google Play** - *(coming soon)*

**APK (sideload)** - Download the latest release from the [Releases](https://github.com/ArtificialT800/PLUMM/releases) page.

---

## License

PLUMM is open source under the [GNU Affero General Public License v3.0](LICENSE).

You are free to use, modify, and distribute this software under the terms of AGPL-3.0. Any modifications or derivative works must also be released under the same license.

---

## Building from Source

For developers who want to build PLUMM locally.

### Requirements

- Flutter 3.x - [install guide](https://docs.flutter.dev/get-started/install)
- Android SDK (API level 21 minimum, API 33+ recommended)
- Java 17+
### Steps

```bash
# Clone the repo
git clone https://github.com/ArtificialT800/PLUMM.git
cd PLUMM

# Install dependencies
flutter pub get

# Run in debug mode on a connected device
flutter run

# Build release APK (unsigned)
flutter build apk --release

# Build release AAB (unsigned)
flutter build appbundle --release
```

> Release builds require a signing keystore. See the [Flutter documentation on signing](https://docs.flutter.dev/deployment/android#signing-the-app) for setup instructions.

### Permissions

PLUMM uses tiered storage permissions based on Android API level:

| Permission | API level | Purpose |
|---|---|---|
| `READ_MEDIA_AUDIO` | 33+ | Audio file discovery |
| `READ_EXTERNAL_STORAGE` | 29-32 | Audio file discovery |
| `WRITE_EXTERNAL_STORAGE` | below 29 | Legacy file writes |
| `POST_NOTIFICATIONS` | all | Playback notification |
| `INTERNET` | all | Deezer images, lrclib lyrics (optional) |
| `FOREGROUND_SERVICE` | all | Background playback |
| `WAKE_LOCK` | all | Prevent sleep during WiFi transfer |

---

<div align="center">
Made by <a href="https://www.instagram.com/artificialt800/">Arti R</a>
</div>
