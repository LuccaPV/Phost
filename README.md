<div align="center">

<img width="140" alt="Phost Icon" src="Proj06/Phost/Assets.xcassets/AppIcon.appiconset/LogoFinalDark.jpg" />

# Phost

### Pick your best photos, one swipe at a time. 📸

Forty shots of the same sunset and no idea which one to post? Put them in a catalog, swipe through them
and let Phost help you land on the few that are actually worth keeping.

<br/>

[![Platform](https://img.shields.io/badge/platform-iOS%2018.5+-000000?style=for-the-badge&logo=apple)](https://www.apple.com/ios/)
[![Swift](https://img.shields.io/badge/Swift-5.0-FA7343?style=for-the-badge&logo=swift&logoColor=white)](https://swift.org)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-0080FF?style=for-the-badge&logo=swift&logoColor=white)](https://developer.apple.com/xcode/swiftui/)
[![SwiftData](https://img.shields.io/badge/Swift%20Data-1575F9?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/documentation/swiftdata)
[![Metal](https://img.shields.io/badge/Metal-8A8A8A?style=for-the-badge&logo=apple&logoColor=white)](https://developer.apple.com/metal/)
[![License](https://img.shields.io/badge/License-MIT-3DA639?style=for-the-badge)](LICENSE)

<br/>

<a href="https://apps.apple.com/br/app/phost/id6749024951">
  <img src="https://developer.apple.com/app-store/marketing/guidelines/images/badge-download-on-the-app-store.svg" height="56" alt="Download on the App Store"/>
</a>

</div>

---

## 📑 Table of Contents

- [About](#-about)
- [Features](#-features)
- [Screenshots](#-screenshots)
- [Tech Stack](#-tech-stack)
- [Project Structure](#-project-structure)
- [Getting Started](#-getting-started)
- [Author](#-author)
- [License](#-license)

---

## ✨ About

**Phost** is a SwiftUI iOS app for the moment right after the photoshoot, the trip or the party: your camera roll
is full of near-identical shots and you need to pick the best ones. You group them into a catalog, say how many
you want to end up with, and go through them like a deck of cards — swipe right to keep, left to let go.

When your picks are full and a new favorite shows up, Phost puts them side by side so you can decide which one stays.
Your progress is saved, so you can stop halfway and pick it up later. And Phost never copies your photos: catalogs
only point to what's already in your library. 📸

---

## 🚀 Features

| | |
|---|---|
| 🗂️ **Catalogs** | Group photos by trip, event or shoot. Start from scratch, from a selection or straight from one of your albums in Photos. |
| 👆 **Swipe to Choose** | Keep or nope each photo with a swipe. A "KEEP" / "NOPE" stamp follows your finger and you can undo the last decision. |
| 🎯 **Pick 1, 3 or 5** | Tell Phost how many photos you want and it guides the rounds until you get there. |
| ⚖️ **Side-by-side Comparison** | When your picks are full, the new photo goes head-to-head with the ones you already kept. Hold to see both bigger. |
| ⏸️ **Resumable Choices** | Leave in the middle of a round and come back right where you stopped. A gentle reminder lets you know there are photos waiting. |
| 🎨 **Custom Covers** | Use a photo, a 3-second looping video or an animated Metal shader as the catalog cover. |
| ✋ **Drag Between Catalogs** | Hold photos with one finger, navigate with the other and drop them into another catalog. |
| 📤 **Share & Save** | Send your picks to Instagram, a photo editor or AirDrop, save copies to your library or add them to an album in Photos. |
| 🌙 **Native Look** | Liquid Glass on iOS 26, Dark Mode, Dynamic Type, Reduce Motion, iPhone and iPad. Available in English and Portuguese. |
| 🔒 **Private by Design** | No account, no cloud, no copies. Everything stays on your device with SwiftData. |

---

## 📱 Screenshots

| Swipe | Compare | Count | Export | Home | Catalog |
|:---:|:---:|:---:|:---:|:---:|:---:|
| <img width="140" alt="Swipe" src="AppStoreScreenshots/en-US/iphone-6.3/01-swipe.png" /> | <img width="140" alt="Compare" src="AppStoreScreenshots/en-US/iphone-6.3/02-compare.png" /> | <img width="140" alt="Count" src="AppStoreScreenshots/en-US/iphone-6.3/03-count.png" /> | <img width="140" alt="Export" src="AppStoreScreenshots/en-US/iphone-6.3/04-export.png" /> | <img width="140" alt="Home" src="AppStoreScreenshots/en-US/iphone-6.3/05-home.png" /> | <img width="140" alt="Catalog" src="AppStoreScreenshots/en-US/iphone-6.3/06-catalog.png" /> |

---

## 🔧 Tech Stack

- **Language:** Swift 5
- **UI:** SwiftUI + Liquid Glass (iOS 26, with material fallback on older versions)
- **Persistence:** SwiftData — photos are stored only as `PHAsset` identifiers, never as copies
- **Photos:** PhotoKit + PhotosUI
- **Covers:** Metal shaders and AVFoundation (3-second muted video loops)
- **Notifications:** UserNotifications, for the local "photos waiting" reminder
- **Minimum target:** iOS 18.5 (iPhone and iPad)
- **Architecture:** MVVM — declarative views over SwiftData models, with small helpers for library access, transfers and storage.

---

## 📂 Project Structure

```
Proj06/
│
├── Phost-Info.plist                     # Extra Info.plist keys (UTType used to drag photos between catalogs)
├── Phost.xcodeproj
│
└── Phost/
    ├── PhostApp.swift                   # Entry point: sets up the SwiftData modelContainer
    ├── ContentView.swift                # Root view: schedules/cancels the reminder as the app goes to background
    ├── Localizable.xcstrings            # Strings in English and Portuguese (pt-BR)
    ├── InfoPlist.xcstrings              # Localized permission texts
    │
    ├── Models/
    │   ├── CatalogModel.swift           # @Model of the catalog: title, cover, choice target and progress
    │   ├── Photo.swift                  # @Model of a photo: PHAsset identifier + keep/nope decision
    │   └── CoverChoice.swift            # Cover type (image, animated preset or video) and how to swap it
    │
    ├── ViewModel/
    │   ├── CatalogViewModel.swift       # State of the create/edit catalog sheet
    │   ├── PhotoLibrary.swift           # Reads, exports and saves photos from the library by identifier
    │   ├── PhotoTransfer.swift          # Drag and drop of photos between catalogs
    │   ├── CoverStorage.swift           # Trims and stores the 3-second video covers
    │   ├── Reminder.swift               # Local notification for unfinished choices
    │   └── ShareSheet.swift             # System share sheet (Instagram, editors, AirDrop…)
    │
    ├── CatalogsViews/
    │   ├── YourCatalogsView.swift       # Home: grid of catalogs
    │   ├── CatalogView.swift            # Catalog card on the Home, in the style of the Photos "Albums" tab
    │   ├── InsideCatalogView.swift      # Inside a catalog: photo grid, filters, selection and export
    │   ├── SheetCatalogView.swift       # Sheet to create or edit a catalog
    │   ├── StartingPhotosSection.swift  # Where the new catalog's photos come from (picker or album)
    │   ├── CoverView.swift              # Renders the cover: photo, shader or looping video
    │   ├── PresetsView.swift            # Animated cover presets
    │   ├── Presets/CoverShaders.metal   # Metal shaders behind the animated covers
    │   ├── PhotoViewer.swift            # Full-screen photo viewer that zooms from and back to the grid
    │   ├── PhotoNotice.swift            # Quick notices on top of the screen + export flow
    │   ├── AssetImage.swift             # Loads a photo from the library by identifier
    │   │
    │   └── Choosing/
    │       ├── ChoosingView.swift       # The whole choosing flow: rounds, progress and summary
    │       ├── StartChoosingView.swift  # The swipeable card
    │       ├── KeepStanpView.swift      # "KEEP" / "NOPE" stamps
    │       ├── ChoiceCountPicker.swift  # Asks how many photos to keep (1, 3 or 5)
    │       ├── ComparisonView.swift     # New photo vs. the ones already picked
    │       ├── PicksPile.swift          # Pile of kept photos in the corner
    │       ├── IdleHints.swift          # Hints that show up when the user stays still
    │       └── ChoosingComponents.swift # Shared pieces (shadow of picked photos)
    │
    └── Assets.xcassets                  # App icon, colors and images
```

---

## 💻 Getting Started

**Requirements:** macOS with Xcode 26+ and an iOS 18.5+ simulator or device (iOS 26 to see Liquid Glass).

```bash
git clone https://github.com/LuccaPV/Phost.git
cd Phost/Proj06
open Phost.xcodeproj
```

Then hit **⌘R** in Xcode to build and run. No external dependencies — it just works.
Tip: the simulator's photo library is almost empty, so drag a few pictures into it before creating your first catalog.

---

## 👤 Author

<div align="center">

Built with care by:

<table>
  <tr>
    <td align="center" width="25%">
      <a href="https://github.com/LuccaPV"><img src="https://github.com/LuccaPV.png" width="100" alt="Lucca Pivoto"/></a>
      <br/><sub><b>Lucca Pivoto</b></sub><br/><br/>
      <a href="https://github.com/LuccaPV"><img src="https://skillicons.dev/icons?i=github" alt="GitHub"/></a>
      <a href="https://www.linkedin.com/in/luccapivoto/"><img src="https://skillicons.dev/icons?i=linkedin" alt="LinkedIn"/></a>
    </td>
  </tr>
</table>

</div>

---

## 📄 License

Released under the [MIT License](LICENSE). © 2025 Lucca Pivoto.

<div align="center">
<br/>
<sub>Made with 📸 and a lot of passion.</sub>
</div>
