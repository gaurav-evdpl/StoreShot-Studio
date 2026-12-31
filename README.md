# StoreShot Studio App

StoreShot Studio is a native SwiftUI iOS app for creating polished screenshots for App Store, Google Play, and custom marketplace listings. Create multi-page screenshot sets, arrange text and visual elements on a device-sized canvas, then export finished images locally.

## Highlights

- Create, rename, duplicate, pin, search, sort, and delete screenshot projects.
- Start from professionally designed templates or a blank project.
- Choose canvas presets for iPhone, iPad, Mac App Store, Apple Watch, Android phones, and Android tablets.
- Build multi-page screenshot sets and reorder pages in the editor.
- Import images from the photo library and add text, frames, backgrounds, cards, decorations, and other elements.
- Customize solid and linear-gradient backgrounds, opacity, alignment, snapping, and guides.
- Undo and redo canvas edits.
- Render PNG or JPEG exports locally, compressed to 5 MB or less per image, save exports to Photos, and receive a local confirmation notification after saving.
- Keep project data and exports in the app sandbox; no backend is required.

## Requirements

- macOS with the latest Xcode compatible with iOS 18.6.
- iOS 18.6+ deployment target.
- An iPhone Simulator or a signed physical iPhone for running the app.

## Getting started

1. Open [StoreShotStudio.xcodeproj](StoreShotStudio.xcodeproj) in Xcode.
2. Allow Xcode to resolve the Swift package dependencies.
3. Select the `StoreShotStudio` scheme and an iPhone simulator.
4. Press **Run**.

The app uses Swift Package Manager to fetch [Lottie](https://github.com/airbnb/lottie-spm) for export animations. Xcode resolves it automatically.

### Build from Terminal

```bash
xcodebuild \
  -project StoreShotStudio.xcodeproj \
  -scheme StoreShotStudio \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  build
```

### Run tests

```bash
xcodebuild \
  -project StoreShotStudio.xcodeproj \
  -scheme StoreShotStudio \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
  test
```

If that simulator name is unavailable on your machine, choose any installed iPhone simulator in Xcode or update the destination value.

## Releases

Merging a PR into `QA`, `Staging` or `main` runs the [Release workflow](.github/workflows/release.yml).

- **Tester notes.** `scripts/release_notes.rb` collects every PR that is new in that stage (description, comments, reviews, commits and app code changes) and asks Gemini to write what is new. A build without app changes repeats the notes of the last build that had some, or writes them again when they were made without Gemini. Write anything testers should know in the PR description or as a PR comment before merging.
- **TestFlight link.** `scripts/announce_release.rb` shows the link and the notes at the top of the run page, in the run summary, and as a comment on the merged PR.

AI notes need a `GEMINI_API_KEY` repository secret. PR text and the app code diff are sent to the Gemini API, so use a key from a project with billing on: Google may use free-tier content to improve its products. When one Gemini model is busy, two others are tried. Without the secret, or when none answers within 2 minutes, notes are built from the messages of the commits that changed the app. If those have no message, QA and Staging get "Bug fixes and minor enhancements."

The App Store "What's New" text uses the first of these that is available:

1. Notes written by Gemini.
2. The description of the Staging → `main` PR.
3. The titles of the commits that changed the app. Vague ones ("updated something") and ones about internal work ("chore: …", "pipeline") are left out.
4. "We fixed some bugs and made small improvements to the app. Thank you for using it!"

Commit titles can therefore be shown to customers, so write them in plain words. The run shows a warning when they were used. Read the text in App Store Connect before you release the version.

## Project structure

```text
StoreShotStudio/
├── App/             App entry point, routing, and shared environment
├── Data/            Persistence, file storage, templates, and repositories
├── DesignSystem/    Color tokens, glass surfaces, and shared components
├── Domain/          Project, page, canvas, preset, and element models
├── Features/        Projects, templates, editor, import, export, and settings UI
├── Resources/       Animations, tab artwork, and the AppIcon asset catalog
└── Services/        Rendering, importing, exporting, notifications, undo, and thumbnails
```

## Privacy and permissions

StoreShot Studio requests Photos add-only permission only when you choose to save exported screenshots to Photos. Projects, imported assets, and exports are stored locally on the device.

## App icon

The current app icon and splash artwork are stored in the Xcode asset catalog:

`StoreShotStudio/Resources/Assets.xcassets/AppIcon.appiconset`

## License

This repository does not currently include a license file. Add one before distributing the source code publicly.
