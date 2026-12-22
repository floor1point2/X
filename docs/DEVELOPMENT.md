# Building and developing X for macOS

How to build the app yourself, work on it, and publish a release. For what the app does, see the [README](../README.md) and the [user guide](USER-GUIDE.md).

## Build from source

Copies you build yourself are ad hoc signed, carry no update feed, and never update themselves. They use the same bundle identifier as the download, so they share its sign-in and preferences.

### Requirements

- A Mac with Apple silicon running **macOS 27 or later**.
- **Full Xcode 27 or later**, with Swift 6.4 and the macOS 27 SDK.
- An internet connection and your own X account for the signed-in feeds.
- Terminal for the build steps below. Git and the other required build tools are supplied by Xcode.

The one external Swift package is [Sparkle](https://sparkle-project.org) 2.11.0, which SwiftPM fetches on the first build (pinned in `Package.resolved`); it is bundled for published builds' updates and stays inactive in source builds. Node.js, Python, Homebrew, an X developer account, and a paid Apple Developer membership are not required for this local build.

### 1. Install and initialize Xcode

Install [Xcode from Apple](https://developer.apple.com/xcode/), then open it once. Complete its first-launch setup, including any required license agreement and components.

Open Terminal and check the selected tools:

```sh
xcode-select -p
swift --version
```

The Swift version must be 6.4 or later. If the selected tools point to `/Library/Developer/CommandLineTools`, or to an older Xcode, select your full Xcode installation for this Terminal session. Command Line Tools alone cannot run the tests; `swift test` then fails with `unable to resolve module dependency: 'XCTest'`.

```sh
export DEVELOPER_DIR="/Applications/Xcode.app/Contents/Developer"
swift --version
```

Adjust that path if you installed Xcode elsewhere. This setting applies only to the current shell; it does not change the Mac's global tool selection. See [Apple's command-line build guide](https://developer.apple.com/library/archive/technotes/tn2339/_index.html) for details.

### 2. Download the source

Choose a folder for your projects. For example:

```sh
mkdir -p ~/Developer
cd ~/Developer
git clone https://github.com/floor1point2/X.git
cd X
```

Run the remaining build commands from this `X` folder. You can use a different location; no particular username or checkout path is required.

### 3. Run the tests and build the app

```sh
swift test
scripts/build-app.sh
```

Wait for the tests to pass before building. The first build can take longer while Swift prepares its caches. WebKit tests run local fixtures in a logged-in macOS desktop session; they do not sign into X or use your account.

The build script compiles the release app, includes the website adapter and icon, validates the app metadata, and applies a local **ad hoc signature**. It prints the location of the finished app:

```text
dist/X.app
```

The script does not install the app or upload anything. The signature supports local use; it is not Apple Developer ID signing or notarization.

The app is built for Apple silicon only, because macOS 27 does not run on Intel Macs.

### 4. Open it and sign in

```sh
open dist/X.app
```

Sign in to X in the window, as in [Install](../README.md#install). No other person's login is included in the repository.

If macOS blocks the app as an unidentified developer, first confirm you built it from source you trust. Follow [Apple's instructions for opening an app from an unknown developer](https://support.apple.com/guide/mac-help/mh40616/mac), including the per-app **Open Anyway** option in System Settings → Privacy & Security when available. There is no need to disable Gatekeeper globally.

### 5. Keep it in Applications

The generated `X.app` is self-contained. To install it:

1. Quit X with `Command-Q`.
2. In Finder, open the repository's `dist` folder and copy `X.app` into Applications. You can use your home folder's Applications folder if you prefer a per-user installation.
3. If an app with the same name already exists, check which app it is before replacing it. Keep a backup of an earlier build if you want to be able to return to it. A source build replacing a downloaded copy keeps your sign-in and preferences, but it no longer updates itself.
4. Open the installed copy. You can then keep that copy in the Dock.

You do not need to keep Terminal open. Keep the source folder if you want to build updates. Launch the packaged `X.app`, rather than the executable under `.build`, so the app has its bundled resources and stable identity.

### Update a source build

Quit X first. Return to your source folder, then run:

```sh
git pull --ff-only
swift test
scripts/build-app.sh
```

If any step fails, stop and resolve it before replacing the installed app. Copy the new `dist/X.app` over your previous build in Finder, then open the installed copy. With the same bundle identifier, replacing the app normally preserves preferences and WebKit website data; X can still expire your login independently.

If you have local source changes and Git refuses the update, review and preserve them before retrying.

### Troubleshooting a build

| Symptom | What to check |
| --- | --- |
| Git reports “Repository not found” | Confirm the URL and that you have access. A private repository requires authorization until its owner makes it public. |
| Swift version or SDK errors | Open Xcode to finish setup, check `swift --version`, and select the intended full Xcode installation as described above. |
| `unable to resolve module dependency: 'XCTest'` | Command Line Tools are selected instead of Xcode. Set `DEVELOPER_DIR` as described in step 1, then rerun `swift test`. |
| WebKit tests cannot load fixtures | Run the tests in a logged-in macOS desktop session with full Xcode selected. The tests are not validated for headless environments. |
| The website adapter is missing | Rebuild with `scripts/build-app.sh` and launch `dist/X.app`. Copy the entire app bundle when installing. |

## Development

Open `Package.swift` in Xcode to inspect or edit the project. No separate `.xcodeproj` is required. For an app with Web Inspector enabled:

```sh
scripts/build-app.sh debug
```

For a visual test that does not use an X account, quit any running copy of the app, then run:

```sh
open dist/X.app --args --fixture "$PWD/Tests/XDesktopTests/Fixtures/home.html"
```

Fixture mode is available only in debug builds, uses nonpersistent website storage and separate preferences, and labels its window as a test. It does not validate X's current website markup. Rebuild without `debug` for normal release use.

Standard validation:

```sh
swift test
scripts/build-app.sh
codesign --verify --deep --strict dist/X.app
plutil -lint dist/X.app/Contents/Info.plist
git diff --check
```

The packaging script already treats compiler warnings as errors, bundles Sparkle in `Contents/Frameworks`, and verifies the generated signature. Tests cover refresh scheduling, gestures, URL handling, the real WebKit adapter with local fixtures, and browser-model reload behavior.

### Releasing (maintainer)

`scripts/release.sh` makes a published build. It runs the tests, then builds and signs with the team's Apple Development identity (hardened runtime, `Resources/X.entitlements`) and adds the update feed and public key to Info.plist. Next it wraps the app in an Xcode archive, and Xcode's export signs it with the team's cloud-managed Developer ID certificate, the same one Blit, Rune and Cue use. Finally it notarizes with the `blit-notary` Keychain profile, staples the ticket, and zips into `dist/release/`. It numbers each build by the time (YYYYMMDDHHMM). The comments at the top of the script list the one-time setup: Xcode signed in to the team, the notary profile, the Sparkle key and the Cloudflare Pages project.

```sh
scripts/release.sh                                                    # build, notarize, staple
INSTALL=1 scripts/release.sh                                          # …and replace /Applications/X.app
PUBLISH=1 INSTALL=1 VERSION=0.6.3 NOTES="What changed" scripts/release.sh   # …and publish it
```

`PUBLISH=1` runs only on a clean `main` that has everything `origin/main` has, and needs a `VERSION` newer than the published one. It signs the zip with the family's Sparkle key (the same as Blit, Rune and Cue), writes `site/appcast.xml` and `site/downloads/`, and sets the version in `Resources/Info.plist`, so source builds show it too. It commits those, tags the commit `v<version>`, and pushes both; Cloudflare Pages then serves `site/` at x.floor1point2.com. The script waits up to five minutes for the live feed to show the new build, and exits with an error if it doesn't. Publishing makes the download public. See [site.md](site.md) for the site and its hosting.

| Path | Purpose |
| --- | --- |
| `Sources/XCore` | Refresh scheduling, gesture recognition, and URL policy |
| `Sources/XDesktop` | Native interface, WebKit coordination, and isolated website adapter |
| `Tests` | Deterministic tests and WebKit fixture checks |
| `Resources` | App metadata, entitlements, and [icon provenance](../Resources/ICON-SOURCE.md) |
| `scripts/build-app.sh` | Local app packaging and signature verification |
| `scripts/release.sh` | Developer ID build, notarization, and publishing an update |
| `site` | The x.floor1point2.com page, update feed, and current download |
| `docs/SPEC.md` | Product behavior and acceptance criteria |
| `docs/USER-GUIDE.md` | Every control, refresh rules, troubleshooting, storage and privacy |
| `docs/site.md` | The website and its hosting |
| `docs/VERIFICATION.md` | Tested behavior and remaining acceptance work |
