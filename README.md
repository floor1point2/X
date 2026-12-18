# X for macOS

A Mac app that keeps X's **For you** and **Following** feeds open in a window of their own. The feed refreshes every 2 minutes, waits while you read, write or watch, and keeps your place.

It shows the real x.com website in a native window, with a compact toolbar, keyboard shortcuts, automatic refresh, and pull-to-refresh for trackpads and mouse wheels. It's free and open source, built with Swift, SwiftUI, AppKit and WebKit.

**Unofficial:** an independent app, not made, endorsed, or supported by X Corp.

**[Download from x.floor1point2.com](https://x.floor1point2.com)** · made by [Floor 1.2](https://floor1point2.com)

## Install

1. Download X for macOS from [x.floor1point2.com](https://x.floor1point2.com).
2. Unzip it and move `X.app` to Applications.
3. Open it, and sign in to X in the window. Your browser's login isn't imported.

It needs **macOS 27 or later**, on a Mac with Apple silicon. The download is signed with Developer ID, notarized by Apple, and updates itself: it checks once a day and asks before installing (**X → Check for Updates…** checks now).

To uninstall, quit X and move it to the Trash. Use X's own sign-out first if you want to end the login.

## What it does

- **Refreshes, then waits.** Refreshes Home every 2 minutes (or 1, 5 or 10), and holds off while you're scrolled down, writing a post, watching a video, or using a menu. When X offers its own **Show N posts** button, it uses that instead of reloading.
- **Keeps your place.** If a refresh happens while you're scrolled down, the post you were reading comes back, marked **You were here**.
- **Following shows Recent.** Picks Recent each time Following opens. Turn it off with **View → Default Following to Recent**.
- **Pinned lists too.** Lists and communities pinned on Home refresh the same way, and every feed is in the toolbar's feed menu.
- **Pull to refresh** with a trackpad or mouse wheel at the top of the feed.
- **Mac controls:** Back, Forward, Home, Stop, find on page, text size, keep on top, open at login, a **Go** menu, a Dock menu, and a Dock badge and optional notifications for unread counts.
- **Protects your drafts.** Asks before a reload, a link, Back or Quit would discard a post you haven't sent.
- **A cleaner Home**, if you like: hide X's feed tabs and post box in **Settings → Layout**.

It doesn't recreate the timeline or use the X API: it's X's website in Apple's WebKit, and X controls what you see. A refresh doesn't guarantee new posts.

## Keyboard shortcuts

| Action | Keys |
| --- | --- |
| Refresh now | `⌘R` |
| Pause or resume auto-refresh | `⌘P` |
| Stop loading | `⌘.` |
| For you, Following, pinned feeds | `⌥⌘1`, `⌥⌘2`, `⌥⌘3`… |
| Home | `⌘1` |
| Notifications, Messages, Bookmarks, Search | `⌘2` to `⌘5` |
| New post | `⌘N` |
| Back · Forward | `⌘[` · `⌘]` |
| Find on page | `⌘F` |
| Copy link · Open in browser | `⇧⌘C` · `⇧⌘O` |
| Text size | `⌘+` · `⌘−` · `⌘0` |
| Settings | `⌘,` |

The [user guide](docs/USER-GUIDE.md) has every control, how refresh decides when to wait, and troubleshooting.

## Privacy

The app has no telemetry and no account of its own. Your X sign-in and website data stay in the app's own storage on your Mac. The only request the app makes itself is the daily update check. It doesn't extract credentials, save posts, or automate engagement. X's website makes its own requests and follows X's data practices. Details are in the [user guide](docs/USER-GUIDE.md#storage-and-privacy) and the [privacy page](https://x.floor1point2.com/privacy).

## Build from source

You need macOS 27 and full Xcode 27 or later (Swift 6.4).

```sh
git clone https://github.com/floor1point2/X.git
cd X
swift test
scripts/build-app.sh
open dist/X.app
```

A copy you build yourself is ad hoc signed and doesn't update itself. [DEVELOPMENT.md](docs/DEVELOPMENT.md) covers setup, troubleshooting a build, development and releases.

## Problems and limitations

Report a problem with **Help → Copy Diagnostics**, then **Help → Report an Issue…**, or [open an issue](https://github.com/floor1point2/X/issues). Diagnostics contain no addresses, account names or post content. Don't attach cookies, website data or private screenshots.

X can change its website or login rules without notice, and the app may need an update when it does. It doesn't offer offline access or multiple accounts. Google and Apple sign-in through the embedded browser may not complete; X's direct sign-in works.

[X's automation rules](https://help.x.com/en/rules-and-policies/x-automation) prohibit non-API website automation. They don't explicitly approve this app's timed reloads. The default interval is a usability choice, not a documented exemption or assurance against account enforcement. Longer intervals in Settings, and using X's own Show posts button when it's offered, mean fewer full reloads.

## License

The source code is under the [MIT license](LICENSE). It doesn't cover X's name, logo or other marks, which belong to X Corp, or the app icon artwork, which is an edit of X's logo; [NOTICE.md](NOTICE.md) lists what's excluded. If you redistribute a build, replace the icon with your own. Sparkle, the one bundled dependency, keeps its own MIT-style license.
