# Verification

What has been checked in the current source, and what still needs a person or the live site. Results for each earlier version are in this file's history: `git log -p -- docs/VERIFICATION.md`; the last full version is `git show f312b81:docs/VERIFICATION.md`.

## Current source (after 0.6.2, unreleased)

Checked on December 21, 2026, on Apple silicon with macOS 27.

- All **109 XCTest tests passed with zero failures** (74 desktop/WebKit and 35 core).
- The release build passed with warnings treated as errors, and the bundle passed `codesign --verify --deep --strict` and `plutil -lint`.
- Tests use synthetic content and nonpersistent WebKit sessions. They are evidence for the app's logic, not for X's current markup.

Changes since 0.6.2, each with a test that covers it unless noted:

- **Load recovery.** A feed that appears after the 45-second timeout clears the error and resumes refreshing. A ready feed no longer waits for a stalled image. HTTP 5xx keeps the current page and retries. An unrecognized feed is retried twice before automation stops.
- **Tab names** are cut by whole characters. Half an emoji made the app refuse every message from the page, so Home never loaded.
- **Drafts** include an attached picture with no text. The fixture imitates X's markup; see below.
- **Typing in a one-line field**, such as X's search box, holds a timed refresh back.
- **Status details** promise a retry only when one will run.
- **Copy Diagnostics** counts how often keeping the place worked, by kind of feed.
- **Sparkle 2.11.0**, from 2.10.0. No update has been installed with it yet.
- **`scripts/release.sh`** requires a newer `VERSION`, tags the release, and waits for the live feed. Its new checks were run against a throwaway repository, not a real release.

### Hidden test windows

The fixture windows sit behind others, and WebKit can stall a hidden page's timers; a gap of 8.6 seconds was measured. That made `testLateTabHydrationStillRestoresTheSavedFeed` fail now and then: the load timed out, and the app then kept the error although the feed had arrived. The app now recovers from this, and the adapter tests wait up to 20 seconds. Refresh tests still need the display awake, since a sleeping display suspends refresh as designed.

## Checked on the live site

| Check | Version | Result |
| --- | --- | --- |
| Sign-in persistence | 0.1.x | Survived quits, launches and app replacements with the same bundle identifier |
| Feed selection | 0.1.x | Five manual reloads of each feed kept the selection |
| Composer protection | 0.1.x | Focusing the composer paused refresh; leaving it empty resumed |
| Trackpad pull | 0.1.x | A physical pull showed the indicator and reloaded on release |
| Post detail and Back | 0.1.x | Refresh stopped on a post and resumed at Home |
| Following defaults to Recent | 0.2.1 | At launch, after Command-R, and after a timed refresh |
| Update through Sparkle | 0.3.0 → 0.4.0 | Offered, installed and relaunched, with the sign-in and settings kept |
| Layout options | 0.6.0 | Both hidden blocks collapsed whole; the toolbar menu read the right feed |

## Still to check by hand

**Since 0.6.2**

- Attach an image to a post on the live site, type nothing, click elsewhere, and confirm that Copy Diagnostics says `draft yes` and that Quit asks first. X's composer markup can't be read without signing in.
- The next release: the script's checks, the tag, and an update installed by Sparkle 2.11.0.

**Features not yet confirmed live**

- Keeping the place and X's Show posts button. After a few days of use, Copy Diagnostics shows whether For you usually still has the post. If it is mostly `missing`, a timed refresh should wait for the top of the feed instead.
- Pinned tabs from the menu, the Option-Command shortcuts, the Go menu's pages and the Dock menu, with the window open and closed.
- Keep on Top with Settings, About and sign-in open; open at login on a Mac that asks for approval.
- Unread notifications and clicking one; the Dock badge; Services and Dock drops.
- Sound after pressing a video or its unmute button, and Spaces audio.
- Draft confirmations, Stop, an offline launch and reconnecting, find, Save Image, and the source Gatekeeper shows for it.
- Full Google and Apple sign-in, uploads, camera, microphone and full-screen video.

**Wider coverage**

- A two-hour run with memory, energy and console inspection.
- VoiceOver, Reduce Motion, the minimum window size and several displays.
- Real sleep, lock, session switching and network loss.
- Physical mouse wheels; a Logitech MX Ergo is still pending.

The app depends on X's markup, which can change. X's automation rules do not explicitly approve timed refreshes, so the risk to an account is unresolved.
