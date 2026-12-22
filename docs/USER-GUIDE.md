# X for macOS: user guide

Everything the [README](../README.md) leaves out: every control, how automatic refresh decides when to wait, updates, troubleshooting, and exactly what the app stores and reports.

## Everyday controls

| Action | Control |
| --- | --- |
| Switch feed | X's own For you / Following tabs |
| For you, Following, pinned tabs | The feed menu in the middle of the toolbar, or `Option-Command-1`, `-2`, `-3`… in the order X shows them (loads Home first if needed); also listed in the **View** menu |
| Notifications, Messages, Bookmarks, Search | **Go** menu, `Command-2` to `Command-5` |
| New post | **File → New Post** (`Command-N`) |
| Refresh now | Toolbar refresh or `Command-R` |
| Stop a slow load | Toolbar stop (shown while loading) or `Command-.` |
| Pause/resume automatic refresh | Toolbar timer button (filled when on) or `Command-P` |
| Home | Toolbar home or `Command-1` |
| Back / Forward | Toolbar back/forward, trackpad swipe, `Command-[` / `Command-]` |
| Find on page | `Command-F`, then `Command-G` / `Shift-Command-G`; `Escape` closes |
| Copy or open the current page | **File → Copy Link** (`Shift-Command-C`) or **Open in Browser** (`Shift-Command-O`) |
| Save an image | Control-click it, then **Save Image to Downloads** (original size for X media) |
| Following sort default | **View → Default Following to Recent**, or Settings |
| Settings | **X → Settings…** (`Command-,`): refresh interval, keeping your place, the Recent default, hiding X's feed tabs or post box, keep on top, open at login, notifications, updates |
| Hide X's feed tabs or post box | **Settings → Layout**. With the tabs hidden, switch feeds from the toolbar menu; show them again to reach X's Following sort menu or to pin a tab. A post box with unsent text is never hidden. |
| Find a finished download | **Show in Finder** in the status strip, or later in the status strip's details |
| Why refresh is waiting | Click the status strip at the bottom of the window |
| Keep the window on top | **Window → Keep on Top** |
| Open an X link from another app | Drop it on the Dock icon, or select it and choose **Services → Open in X for macOS** |
| Report a problem | **Help → Copy Diagnostics**, then **Help → Report an Issue…** |
| Text size | `Command-+`, `Command-−`, `Command-0` (remembered between launches) |
| Full screen | `Control-Command-F` |
| Reopen a closed window | Click the Dock icon, or **Window → Show Main Window** |
| Trackpad refresh | At the top of the timeline, pull down until **Release to refresh** appears, then release |
| Mouse-wheel refresh | Reach the top and pause; keep scrolling toward the top until **Stop scrolling to refresh** appears, then stop |

With a mouse wheel, once **Stop scrolling to refresh** appears, stopping for about half a second refreshes the feed. Both coarse wheel steps and precise smooth-wheel input are supported. A scroll that starts below the top cannot become a refresh halfway through: stop at the top, then start scrolling up again. Short pulls, direction reversal, horizontal scrolling, and momentum do not trigger refresh.

Manual and pull refresh still work while automatic refresh is paused, and they do not turn it back on. Only one reload runs at a time.

The thin status strip at the bottom explains what the app is doing and when the page last refreshed. Click it for the details: what refresh is waiting for, when it last ran, and buttons to refresh, pause or open Settings. While the next refresh is counting down, it shows the time remaining; “Refreshing once you pause” means it is due but waiting for scrolling, pointer movement, or typing to stop. Automatic refresh waits during detected drafts, focused composers, dialogs, open menus, text being typed in a field such as search, actively watched or audible media, and non-Home navigation. It also suspends while the app is hidden, the window is minimized, closed, on another Space, or fully covered, and while the screen is locked or asleep. A visible window can continue refreshing while another app has focus.

Direct input in the page (scrolling, pointer movement, clicks, and keys) delays an overdue refresh until at least five seconds after it stops. While you are scrolled down the feed, a due refresh waits until you scroll back to the top or leave the page untouched for two minutes, so it does not replace what you are reading.

Video and audio start silent: sound plays only after you click or press a video's player (or, for audio such as a Space, something just before it starts), even if X remembers an earlier unmute. Muted autoplay previews alone do not pause refresh. Explicit playback, unmuting, full-screen video, and playing audio do. Closing the window pauses playing media. Reload, Home, Back, Forward, opening an X link meant for a new window, and quitting ask before discarding a detected unsent post (text, or an attached picture), and trackpad swipe navigation is disabled while one exists. Pull-to-refresh is disabled while a draft, dialog, open menu, or playing media is detected.

If a load fails or stalls, the app retries after about 2, 4, and then 5 minutes while automatic refresh is on and the window is visible. A load that failed for lack of a network connection retries as soon as the connection returns. If nothing has loaded yet, the window shows the problem and a **Try Again** button instead of a blank page. If X's feed does not appear, it retries the same way, and after three such loads in a row it stops and waits for you. A feed that appears late clears the error by itself. When X answers with a server error, the page you had stays in place. A web-process crash reloads once automatically; a second crash within five minutes waits for **Retry**. When the page tries to redirect to another site without a click, the status strip offers **Open in Browser** instead of following it. Clicked links the app cannot open, such as `tel:`, say so in the status strip.

The Recent default looks for X's English “Recent” and “Popular” options. If X shows them in another language or renames them, the app closes the menu it opened and the status strip asks you to choose manually; you can also turn the default off.

Confirmation questions, such as discarding a draft, appear as sheets on the window.

## Updates

A copy downloaded from x.floor1point2.com and installed in Applications checks `https://x.floor1point2.com/appcast.xml` once a day and asks before installing an update. Copies of 0.6.1 and earlier check the old address, which no longer answers: download the current version from x.floor1point2.com once, and it updates from there. **X → Check for Updates…** checks now, and **X → Check for Updates Automatically** turns the daily check off. Updates use [Sparkle](https://sparkle-project.org): each download must carry an EdDSA signature from the maintainer's key, and the app must be signed by the same Developer ID team. Quitting to install still asks first if you have an unsent post.

Debug builds, and any copy built with `scripts/build-app.sh`, carry no update feed and never show those menu items. To update one of those, see [Update a source build](DEVELOPMENT.md#update-a-source-build).

## Troubleshooting

| Symptom | What to check |
| --- | --- |
| Reopening still shows an older build | Quit every running copy and open the one you replaced. Check **X → About X** for the version. |
| Following isn't switched to Recent | Check that **View → Default Following to Recent** is on. If the status strip says it could not select Recent, X's sort menu wasn't recognized (for example, in another interface language); choose Recent from X's sort menu. |
| Automatic refresh appears stuck | Read the status strip. Return to Home, select For you or Following, scroll back to the top, and finish or close any composer, dialog, menu, or active media. Resume the timer if it is paused. Click the status strip to see what it is waiting for. |
| Your place didn't come back after a refresh | X no longer showed that post within about 15 screens of the top, so the feed returned to the top. Scrolling, clicking or typing while it searches also stops it. |
| Pull-to-refresh does nothing | Put the pointer over the timeline, reach its top, and begin a new pull after a short pause. A draft, dialog, open menu, or playing media also disables the gesture. Toolbar refresh remains available. |
| Google or Apple sign-in does not complete | Embedded-browser login can be restricted by the provider. When the sign-in window returns to X, the app closes it and reloads Home in the main window. The full OAuth flows have not been acceptance-tested; use X's direct sign-in flow if available. |
| The feed stops loading after a website change | Try the toolbar's Retry/Refresh control. The adapter may need updating if X changes its markup; automatic refresh stops when it cannot recognize the feed. |

## Storage and privacy

Each installation uses its own local WebKit website data and the account signed in on that Mac. Preferences retain the automatic-refresh setting and interval, keeping your place, the Following sort default, the two layout options, keep on top, unread notifications, selected feed, page zoom, and window geometry. Downloads started from the website are saved to your Downloads folder. The app's bundle identifier is `as.banast.xdesktop`; it identifies the application and does not connect users to the maintainer's X account.

The app does not extract credentials, save posts to a database, add telemetry, or automate engagement. Published builds make one request of their own: a daily fetch of the update feed from x.floor1point2.com, without Sparkle's optional system profile. An isolated website script reports limited UI state—booleans, a feed index, short status descriptions, whether the page is drawn dark, and the names of Home's feed tabs (including your pinned lists and communities)—to the native app. The tab names fill the feed menu; they stay in memory and are never saved or put in diagnostics. It also restores the selected feed, chooses Recent once per document when Following opens (unless you turn that off), and, when you choose **Save Image to Downloads**, returns the address of the image under the pointer. Before a reload while you are scrolled down, it returns the status number of the post at the top of the screen, so the app can bring it back; that number stays in memory and is never saved. It also uses X's own **Show N posts** button when X offers one. The Dock badge, window title and unread notifications come from the page title that WebKit already exposes to the app; a notification says only how many are unread. **Help → Copy Diagnostics** copies the app and macOS versions, settings, the adapter's flags, how timed refreshes ran (X's Show posts button or a page reload), how often keeping your place worked in each kind of feed and recent status lines, with no addresses, account names, tab names or post content. If X’s sort menu cannot be recognized, the status strip explains that you need to select Recent manually. X's website still makes its own network requests and follows X's own data practices.

The repository contains source, synthetic test fixtures, documentation, and the app's icon artwork (not covered by the license; see [NOTICE.md](../NOTICE.md)). Build output and local app bundles are excluded from Git. Do not include website-data folders, cookies, credentials, or private screenshots in bug reports.
