import AppKit
import Observation
import XCTest
import WebKit
@testable import XDesktop

/// Navigation recovery, status, and resource behavior of the browser model against local fixtures.
@MainActor
final class RecoveryTests: XCTestCase {
    private var fixture: URL { Bundle.module.url(forResource: "home", withExtension: "html", subdirectory: "Fixtures")! }

    private func waitUntil(_ predicate: () -> Bool) async throws {
        for _ in 0..<150 {
            if predicate() { return }
            try await Task.sleep(for: .milliseconds(100))
        }
        XCTFail("Browser model did not reach the expected state within 15 seconds")
    }

    private func withModel(_ url: URL? = nil, attached: Bool = false, configure: (BrowserModel) -> Void = { _ in },
                           _ check: @MainActor (BrowserModel, UserDefaults) async throws -> Void) async throws {
        _ = NSApplication.shared
        let domain = "as.banast.xdesktop.recovery-tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: domain)!
        defaults.set(false, forKey: "autoRefresh")
        let model = BrowserModel(defaults: defaults, fixtureURL: url ?? fixture, windowVisible: { $0.isVisible })
        configure(model)
        var window: NSWindow?
        if attached {
            let host = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 460, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
            host.isReleasedWhenClosed = false
            host.title = "X recovery test fixture"
            host.contentView = model.webView
            host.orderBack(nil)
            model.attach(to: host)
            window = host
        } else {
            model.home()
        }
        defer { model.shutdown(); model.webView.stopLoading(); window?.close(); defaults.removePersistentDomain(forName: domain) }
        try await check(model, defaults)
    }

    private func temporaryFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("xdesktop-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: folder) }
        return folder
    }

    func testBackBetweenNonHomeRoutesSettlesWithoutAFullLoad() async throws {
        try await withModel(attached: true) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            _ = try await model.webView.evaluateJavaScript("history.pushState(null, '', '#detail'); document.documentElement.dataset.xDesktopFixture='false'; history.pushState(null, '', '#detail2'); true")
            try await waitUntil { !model.page.home }
            model.back()
            XCTAssertTrue(model.loading)
            try await waitUntil { !model.loading && model.page.reason == "Open Home to auto-refresh" }
            XCTAssertEqual(model.webView.url?.fragment, "detail")
            XCTAssertFalse(model.page.home)
            XCTAssertNil(model.errorMessage)
        }
    }

    func testRetryAfterFailedFirstLoadLoadsHome() async throws {
        let target = try temporaryFolder().appendingPathComponent("home.html")
        try await withModel(target) { model, _ in
            try await waitUntil { model.errorMessage != nil }
            XCTAssertNil(model.webView.url, "A failed first load leaves nothing committed to reload")
            try FileManager.default.copyItem(at: fixture, to: target)
            model.refresh()
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertNil(model.errorMessage)
        }
    }

    /// The fixture with one edit, in a folder of its own.
    private func variant(replacing target: String, with replacement: String) throws -> URL {
        let html = try String(contentsOf: fixture, encoding: .utf8)
        XCTAssertTrue(html.contains(target))
        let file = try temporaryFolder().appendingPathComponent("home.html")
        try html.replacingOccurrences(of: target, with: replacement).write(to: file, atomically: true, encoding: .utf8)
        return file
    }

    func testLoadTimeoutRetriesAndGivesUpOnlyAfterSeveralUnrecognizedFeeds() async throws {
        let folder = try temporaryFolder()
        let cases = [("<!doctype html><title>Stalled</title><main></main>", false),
                     ("<!doctype html><html data-x-desktop-fixture=\"true\"><main data-testid=\"primaryColumn\"></main></html>", true)]
        for (html, unrecognized) in cases {
            let target = folder.appendingPathComponent(UUID().uuidString).appendingPathComponent("home.html")
            try FileManager.default.createDirectory(at: target.deletingLastPathComponent(), withIntermediateDirectories: true)
            try html.write(to: target, atomically: true, encoding: .utf8)
            try await withModel(target, attached: true, configure: { $0.loadTimeout = 1.5 }) { model, _ in
                for attempt in 1...3 {
                    try await waitUntil { model.errorMessage != nil }
                    XCTAssertFalse(model.loading)
                    let manual = unrecognized && attempt == 3
                    XCTAssertEqual(model.schedule.manualRetryRequired, manual, "attempt \(attempt)")
                    XCTAssertEqual(model.schedule.retryAt != nil, !manual)
                    if attempt < 3 {
                        model.refresh()
                        try await waitUntil { model.loading }
                    }
                }
            }
        }
    }

    func testAFeedThatAppearsAfterTheTimeoutClearsTheError() async throws {
        let target = try variant(replacing: "window.fixture = {", with: """
            window.lateTabs = document.querySelector('[role=tablist]'); window.lateTabs.remove(); window.fixture = {
            """)
        try await withModel(target, attached: true, configure: { $0.loadTimeout = 1.5 }) { model, defaults in
            try await waitUntil { model.errorMessage != nil }
            XCTAssertNil(model.lastRefresh)
            _ = try await model.webView.evaluateJavaScript("document.querySelector('main').prepend(window.lateTabs); true")
            try await waitUntil { model.errorMessage == nil }
            XCTAssertTrue(model.page.ready)
            XCTAssertNil(model.schedule.retryAt)
            XCTAssertEqual(model.schedule.failures, 0)
            XCTAssertNotNil(model.lastRefresh)
            model.toggleAutomatic()
            try await waitUntil { model.nextRefresh != nil }
        }
    }

    func testAReadyFeedDoesNotWaitForAStalledImage() async throws {
        // A listener that never answers: connections open, and the image never arrives.
        let listener = socket(AF_INET, SOCK_STREAM, 0)
        defer { Darwin.close(listener) }
        var address = sockaddr_in()
        address.sin_family = sa_family_t(AF_INET)
        address.sin_addr.s_addr = inet_addr("127.0.0.1")
        var length = socklen_t(MemoryLayout<sockaddr_in>.size)
        withUnsafeMutablePointer(to: &address) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                XCTAssertEqual(Darwin.bind(listener, $0, length), 0)
                XCTAssertEqual(Darwin.listen(listener, 8), 0)
                XCTAssertEqual(Darwin.getsockname(listener, $0, &length), 0)
            }
        }
        let port = UInt16(bigEndian: address.sin_port)
        let target = try variant(replacing: "<div id=\"composer\">", with: "<img src=\"http://127.0.0.1:\(port)/stalled.png\"><div id=\"composer\">")
        try await withModel(target, attached: true) { model, defaults in
            defaults.set(1, forKey: "selectedFeed")
            model.home()
            try await waitUntil { !model.loading && model.page.ready && model.page.selected == 1 }
            XCTAssertTrue(model.webView.isLoading, "The image is still outstanding")
            XCTAssertNil(model.errorMessage)
        }
    }

    func testServerErrorsKeepThePageAndRetry() async throws {
        try await withModel(attached: true) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            let answer = { (status: Int) in
                HTTPURLResponse(url: URL(string: "https://x.com/home")!, statusCode: status, httpVersion: nil, headerFields: nil)!
            }
            XCTAssertFalse(model.refuses(answer(200)))
            XCTAssertFalse(model.refuses(answer(404)))
            XCTAssertNil(model.errorMessage)
            for (status, manual) in [(503, false), (429, true)] {
                XCTAssertTrue(model.refuses(answer(status)))
                XCTAssertEqual(model.schedule.manualRetryRequired, manual)
                XCTAssertEqual(model.schedule.retryAt != nil, !manual)
                // A cancelled load is not a refresh, however ready the page it left behind is.
                try await Task.sleep(for: .milliseconds(400))
                XCTAssertNotNil(model.errorMessage)
            }
        }
    }

    func testRetryIsPromisedOnlyWhenOneWillRun() async throws {
        let missing = try temporaryFolder().appendingPathComponent("home.html")
        try await withModel(missing, attached: true) { model, _ in
            try await waitUntil { model.errorMessage != nil }
            XCTAssertFalse(model.refreshDetails.contains { $0.hasPrefix("The app retries") }, "Auto-refresh is paused")
            XCTAssertTrue(model.refreshDetails.contains("Choose Retry or Refresh to continue."))
            model.toggleAutomatic()
            XCTAssertTrue(model.refreshDetails.contains { $0.hasPrefix("The app retries in ") })
        }
    }

    func testAListNamedWithManyEmojiStillLoads() async throws {
        let name = "a" + String(repeating: "😀", count: 44)
        let target = try variant(replacing: "Following</button></div>",
                                 with: "Following</button><button role=\"tab\" aria-selected=\"false\">\(name)</button></div>")
        try await withModel(target) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertEqual(model.feedTabs.last, String(name.prefix(40)))
        }
    }

    func testScriptRedirectAwayFromXOffersBrowser() async throws {
        try await withModel { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            _ = try await model.webView.evaluateJavaScript("location.href = 'https://example.invalid/path'; true")
            try await waitUntil { model.notice != nil }
            XCTAssertEqual(model.notice?.action, .openInBrowser(URL(string: "https://example.invalid/path")!))
            XCTAssertEqual(model.status, "Blocked a redirect to example.invalid.")
            XCTAssertTrue(model.page.ready, "The current page stays in place")
        }
    }

    func testSignInPageExplainsWhatToDo() async throws {
        try await withModel { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            model.toggleAutomatic()
            _ = try await model.webView.evaluateJavaScript("document.documentElement.dataset.xDesktopFixture='signin'; true")
            try await waitUntil { model.status == "Sign in to load your feeds" }
        }
    }

    func testDraftBlocksSwipeNavigationUntilResolved() async throws {
        try await withModel { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertTrue(model.webView.allowsBackForwardNavigationGestures)
            _ = try await model.webView.evaluateJavaScript("fixture.draft(); true")
            try await waitUntil { model.page.draft }
            XCTAssertFalse(model.webView.allowsBackForwardNavigationGestures)
            _ = try await model.webView.evaluateJavaScript("fixture.clearDraft(); true")
            try await waitUntil { !model.page.draft }
            XCTAssertTrue(model.webView.allowsBackForwardNavigationGestures)
        }
    }

    func testPinnedTabIsNotOverriddenByFeedRestoration() async throws {
        try await withModel { model, defaults in
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertEqual(defaults.object(forKey: "selectedFeed") as? Int, 0)
            _ = try await model.webView.evaluateJavaScript("var extra=document.createElement('button'); extra.role='tab'; extra.textContent='List'; document.querySelector('[role=tablist]').append(extra); document.querySelectorAll('[role=tab]').forEach(tab => tab.setAttribute('aria-selected','false')); extra.setAttribute('aria-selected','true'); true")
            try await waitUntil { model.page.otherTab }
            XCTAssertNil(defaults.object(forKey: "selectedFeed"))
            // Pinned tabs now refresh like the two feeds; the saved feed stays X's to remember.
            try await waitUntil { model.page.ready && model.feedLabel == "List" }
            XCTAssertEqual(model.page.reason, "")
            XCTAssertNil(defaults.object(forKey: "selectedFeed"))
        }
    }

    func testFeedMenuListsPinnedTabsAndSelectsThem() async throws {
        try await withModel { model, defaults in
            try await waitUntil { !model.loading && model.page.ready }
            _ = try await model.webView.evaluateJavaScript("""
                var extra=document.createElement('button'); extra.role='tab'; extra.setAttribute('aria-selected','false');
                extra.textContent='Secret list'; document.querySelector('[role=tablist]').append(extra);
                extra.addEventListener('click', () => {
                  document.querySelectorAll('[role=tab]').forEach(tab => tab.setAttribute('aria-selected', String(tab === extra)));
                }); true
                """)
            try await waitUntil { model.feedTabs == ["For you", "Following", "Secret list"] }
            XCTAssertEqual(model.selectedTab, 0)
            model.selectFeed(2)
            try await waitUntil { model.selectedTab == 2 && model.feedLabel == "Secret list" }
            // Choosing the selected tab again does nothing; a click there would open X's sort menu.
            let clicks = "window.tabClicks"
            _ = try await model.webView.evaluateJavaScript("window.tabClicks=0; extra.addEventListener('click', () => window.tabClicks++); true")
            model.selectFeed(2)
            try await Task.sleep(for: .milliseconds(400))
            let count = try await model.webView.evaluateJavaScript(clicks) as? Int
            XCTAssertEqual(count, 0)
            model.selectFeed(0)
            try await waitUntil { model.selectedTab == 0 && model.feedLabel == "For you" }
            let report = model.diagnostics(updates: "not in this build")
            XCTAssertTrue(report.contains("Timed refreshes this session: 0 by X's Show posts button, 0 by page reload; last: none yet"), report)
            XCTAssertTrue(report.contains("feed tabs seen: 3"), report)
            XCTAssertFalse(report.contains("Secret list"), "Tab names stay out of the report")
            XCTAssertNil(defaults.object(forKey: "feedTabs"))
        }
    }

    func testLayoutOptionsPersistAndReachNewDocuments() async throws {
        try await withModel { model, defaults in
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertFalse(model.hidesTabs)
            XCTAssertFalse(model.hidesComposer)
            let height = "Math.round(document.querySelector('[role=tablist]').getBoundingClientRect().height)"
            model.toggleHidesTabs()
            model.toggleHidesComposer()
            XCTAssertTrue(defaults.bool(forKey: "hideFeedTabs"))
            XCTAssertTrue(defaults.bool(forKey: "hideComposer"))
            var collapsed = false
            for _ in 0..<50 where !collapsed {
                try await Task.sleep(for: .milliseconds(100))
                collapsed = try await model.webView.evaluateJavaScript(height) as? Int == 0
            }
            XCTAssertTrue(collapsed)
            // A reload starts a new document, which must come up with the tabs already collapsed.
            let previous = model.lastRefresh
            model.refresh()
            try await waitUntil { model.lastRefresh != previous && !model.loading }
            let afterReload = try await model.webView.evaluateJavaScript(height) as? Int
            XCTAssertEqual(afterReload, 0)
            XCTAssertEqual(model.feedLabel, "For you")
            model.toggleHidesTabs()
            XCTAssertFalse(defaults.bool(forKey: "hideFeedTabs"))
        }
    }

    func testZoomStepsPersist() async throws {
        try await withModel { model, defaults in
            model.zoomIn(); model.zoomIn()
            XCTAssertEqual(model.pageZoom, 1.25)
            XCTAssertEqual(model.webView.pageZoom, 1.25)
            model.zoomOut(); model.zoomOut(); model.zoomOut()
            XCTAssertEqual(model.pageZoom, 0.9)
            let reopened = BrowserModel(defaults: defaults, fixtureURL: fixture)
            XCTAssertEqual(reopened.webView.pageZoom, 0.9)
            reopened.shutdown()
            model.resetZoom()
            XCTAssertEqual(defaults.double(forKey: "pageZoom"), 1)
        }
    }

    func testLateTabHydrationStillRestoresTheSavedFeed() async throws {
        let target = try temporaryFolder().appendingPathComponent("home.html")
        let html = try String(contentsOf: fixture, encoding: .utf8).replacingOccurrences(
            of: "tabs.forEach((tab, index) => tab.addEventListener('click', () => choose(index))); choose(0);",
            with: "const hydratedAt = Date.now() + 1500; tabs.forEach((tab, index) => tab.addEventListener('click', () => { if (Date.now() >= hydratedAt) choose(index); })); choose(0);")
        XCTAssertTrue(html.contains("hydratedAt"))
        try html.write(to: target, atomically: true, encoding: .utf8)
        try await withModel(target, attached: true, configure: { $0.loadTimeout = 8 }) { model, defaults in
            defaults.set(1, forKey: "selectedFeed")
            model.home()
            try await waitUntil { !model.loading && model.page.ready && model.page.selected == 1 }
            XCTAssertNil(model.errorMessage)
            XCTAssertEqual(defaults.object(forKey: "selectedFeed") as? Int, 1)
        }
    }

    func testStopEndsAStalledLoadWithoutAnError() async throws {
        let target = try temporaryFolder().appendingPathComponent("home.html")
        try "<!doctype html><html data-x-desktop-fixture=\"true\"><main data-testid=\"primaryColumn\"></main></html>"
            .write(to: target, atomically: true, encoding: .utf8)
        try await withModel(target, attached: true) { model, _ in
            try await waitUntil { model.loading && model.hasContent }
            model.stop()
            XCTAssertFalse(model.loading)
            XCTAssertFalse(model.schedule.loading)
            XCTAssertNil(model.errorMessage)
        }
    }

    func testCountdownAppearsOnlyWhileAutomaticRefreshCounts() async throws {
        try await withModel(attached: true) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertNil(model.nextRefresh, "Paused auto-refresh has nothing to count down")
            model.toggleAutomatic()
            try await waitUntil { model.nextRefresh != nil }
            let remaining = model.nextRefresh!.timeIntervalSinceNow
            XCTAssertTrue((110...121).contains(remaining), "\(remaining)")
            model.toggleAutomatic()
            try await waitUntil { model.nextRefresh == nil }
        }
    }

    func testUnsupportedLinkSchemeExplainsItself() async throws {
        try await withModel { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            _ = try await model.webView.evaluateJavaScript("var a=document.createElement('a'); a.href='tel:5551234'; document.body.append(a); a.click(); true")
            try await waitUntil { model.notice != nil }
            XCTAssertEqual(model.status, "This app can't open tel: links.")
        }
    }

    func testSavedFilesAreMarkedAsDownloaded() async throws {
        let folder = try temporaryFolder()
        try await withModel(configure: { $0.downloadsFolder = folder }) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            // WebKit downloads data URLs, not file URLs; the saved name is WebKit's suggestion.
            try XCTUnwrap((model.webView as? XWebView)?.saveImage)(URL(string: "data:audio/wav;base64,UklGRg==")!)
            try await waitUntil { model.status.hasPrefix("Downloaded ") }
            let name = try XCTUnwrap(FileManager.default.contentsOfDirectory(atPath: folder.path).first)
            let saved = folder.appendingPathComponent(name)
            let quarantine = try XCTUnwrap(saved.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties,
                                           "Gatekeeper checks a saved file before it opens")
            XCTAssertEqual(quarantine[kLSQuarantineTypeKey as String] as? String, kLSQuarantineTypeWebDownload as String)
            XCTAssertEqual(quarantine[kLSQuarantineAgentNameKey as String] as? String, "X")
            XCTAssertNil(quarantine[kLSQuarantineDataURLKey as String], "Only web addresses are recorded as the source")
        }
    }

    func testAnUnquarantinedDownloadIsQuarantined() throws {
        let file = try temporaryFolder().appendingPathComponent("photo.jpg")
        try Data("x".utf8).write(to: file)
        XCTAssertNil(try file.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties)
        let source = URL(string: "https://pbs.twimg.com/media/example?format=jpg&name=orig")!
        BrowserModel.markDownloaded(file, from: source)
        let quarantine = try XCTUnwrap(file.resourceValues(forKeys: [.quarantinePropertiesKey]).quarantineProperties)
        XCTAssertEqual(quarantine[kLSQuarantineTypeKey as String] as? String, kLSQuarantineTypeWebDownload as String)
        XCTAssertEqual(quarantine[kLSQuarantineAgentNameKey as String] as? String, "X")
        // The source address goes to the quarantine events database, which a test can't rely on reading.
    }

    func testEmbeddedFrameDialogsNameTheirSiteOrStaySilent() throws {
        let own = try XCTUnwrap(BrowserModel.dialog("Leave this page?", isMainFrame: true, host: "x.com"))
        XCTAssertEqual(own.messageText, "Leave this page?")
        XCTAssertEqual(own.informativeText, "")
        let embedded = try XCTUnwrap(BrowserModel.dialog("Your session expired.", isMainFrame: false, host: "cards.example"))
        XCTAssertEqual(embedded.messageText, "An embedded page from cards.example says:")
        XCTAssertEqual(embedded.informativeText, "Your session expired.")
        XCTAssertNil(BrowserModel.dialog("Your session expired.", isMainFrame: false, host: ""),
                     "A sandboxed or data: frame has no site to name")
    }

    func testFollowingRecentPreferencePersists() async throws {
        try await withModel { model, defaults in
            XCTAssertTrue(model.followingRecent)
            model.toggleFollowingRecent()
            XCTAssertFalse(model.followingRecent)
            let reopened = BrowserModel(defaults: defaults, fixtureURL: fixture)
            XCTAssertFalse(reopened.followingRecent)
            reopened.shutdown()
        }
    }

    private func scrollTop(_ model: BrowserModel) async throws -> Double {
        try await model.webView.evaluateJavaScript("document.scrollingElement.scrollTop") as? Double ?? -1
    }

    func testTimedRefreshUsesXsShowPostsButtonInsteadOfReloading() async throws {
        try await withModel(attached: true) { model, _ in
            var said: [String] = []
            model.announce = { said.append($0) }
            try await waitUntil { !model.loading && model.page.ready }
            model.toggleAutomatic()
            _ = try await model.webView.evaluateJavaScript("window.sameDocument=true; var pill=document.createElement('div'); pill.role='button'; pill.textContent='Show 3 posts'; pill.onclick=()=>{ document.body.dataset.shown=1; pill.remove() }; document.querySelector('main').prepend(pill); true")
            try await Task.sleep(for: .milliseconds(1200))
            let previous = model.lastRefresh
            model.refresh(manual: false, requiresAutomatic: true)
            try await waitUntil { model.lastRefresh != previous }
            let kept = try await model.webView.evaluateJavaScript("window.sameDocument === true && document.body.dataset.shown === '1'") as? Bool
            XCTAssertEqual(kept, true, "The pill was used and the document was not reloaded")
            XCTAssertFalse(model.loading)
            XCTAssertTrue(said.contains("New posts shown"))
        }
    }

    func testManualRefreshKeepsThePlaceWhenScrolledDown() async throws {
        try await withModel(attached: true) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            _ = try await model.webView.evaluateJavaScript("window.scrollTo(0, 800); true")
            try await waitUntil { !model.page.feedTop }
            let previous = model.lastRefresh
            model.refresh()
            try await waitUntil { model.lastRefresh != previous && !model.loading }
            for _ in 0..<50 {
                if try await scrollTop(model) >= 400 { break }
                try await Task.sleep(for: .milliseconds(100))
            }
            let top = try await scrollTop(model)
            XCTAssertGreaterThan(top, 400, "The reload came back to the post that was at the top of the screen")
            try await waitUntil { model.diagnostics(updates: "").contains("Keeping place: For you: restored 1") }
        }
    }

    func testKeepingThePlaceCanBeTurnedOff() async throws {
        try await withModel(attached: true) { model, defaults in
            try await waitUntil { !model.loading && model.page.ready }
            model.toggleKeepsPlace()
            XCTAssertFalse(defaults.bool(forKey: "keepPlace"))
            _ = try await model.webView.evaluateJavaScript("window.scrollTo(0, 800); true")
            try await waitUntil { !model.page.feedTop }
            let previous = model.lastRefresh
            model.refresh()
            try await waitUntil { model.lastRefresh != previous && !model.loading }
            try await Task.sleep(for: .milliseconds(600))
            let top = try await scrollTop(model)
            XCTAssertEqual(top, 0)
        }
    }

    func testRefreshIntervalIsWordedAndPersists() async throws {
        try await withModel(attached: true) { model, defaults in
            try await waitUntil { !model.loading && model.page.ready }
            model.toggleAutomatic()
            try await waitUntil { model.status.hasPrefix("Auto-refresh every 2 minutes") }
            model.setRefreshInterval(300)
            try await waitUntil { model.status.hasPrefix("Auto-refresh every 5 minutes") }
            let remaining = try XCTUnwrap(model.nextRefresh).timeIntervalSinceNow
            XCTAssertTrue((290...301).contains(remaining), "\(remaining)")
            XCTAssertEqual(defaults.double(forKey: "refreshInterval"), 300)
            let reopened = BrowserModel(defaults: defaults, fixtureURL: fixture)
            XCTAssertEqual(reopened.refreshInterval, 300)
            reopened.shutdown()
            defaults.set(7, forKey: "refreshInterval")
            let invalid = BrowserModel(defaults: defaults, fixtureURL: fixture)
            XCTAssertEqual(invalid.refreshInterval, 120, "A stored value outside the choices falls back to two minutes")
            invalid.shutdown()
        }
    }

    func testFeedLabelDetailsAndDiagnostics() async throws {
        try await withModel(attached: true) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            XCTAssertEqual(model.feedLabel, "For you")
            XCTAssertTrue(model.refreshDetails.contains { $0.hasPrefix("Automatic refresh is paused") })
            model.selectFeed(1)
            try await waitUntil { model.feedLabel == "Following" }
            let report = model.diagnostics(updates: "not in this build")
            XCTAssertTrue(report.hasPrefix("X for macOS "), report)
            XCTAssertTrue(report.contains("Page: home yes, recognized yes, ready yes, feed Following"), report)
            XCTAssertTrue(report.contains("Updates: not in this build"))
            XCTAssertFalse(report.contains("file:"), "No addresses in the report")
            XCTAssertFalse(report.contains("/status/"))
            model.open(URL(string: "https://example.com/")!)
            XCTAssertEqual(model.status, "Only x.com links open in this app.")
        }
    }

    func testIdleModelDoesNotInvalidateTheInterface() async throws {
        try await withModel(attached: true) { model, _ in
            try await waitUntil { !model.loading && model.page.ready }
            try await Task.sleep(for: .seconds(1))
            // Everything the window's views read. Observations yields the current value first.
            let changes = Counter()
            let watch = Task {
                for await _ in Observations({
                    (model.status, model.loading, model.canGoBack, model.canGoForward, model.autoRefresh,
                     model.pullDistance, model.pullArmed, model.pullUsesWheel, model.errorMessage, model.lastRefresh,
                     model.notice, model.pageZoom, model.hasContent, model.nextRefresh, model.followingRecent,
                     model.pageTitle, model.findVisible, model.findRequest, model.findMissing, model.findQuery)
                }) { changes.value += 1 }
            }
            try await Task.sleep(for: .seconds(3))
            watch.cancel()
            XCTAssertGreaterThanOrEqual(changes.value, 1, "Observations reports the current state first")
            XCTAssertLessThan(changes.value - 1, 3, "An idle window should not republish unchanged state")
        }
    }
}

@MainActor
private final class Counter {
    var value = 0
}
