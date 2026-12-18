# site/

> **Back online on 2026-12-18, at x.floor1point2.com.** The site was taken down on 2026-11-13 (`1259839`) and its update feed returned on 2026-11-25. It's now public again on the Floor 1.2 studio's domain, with the Floor 1.2 bar, the studio's Google Analytics property and a privacy page. `x.banast.as`, its old address, 301-redirects here path for path (see Hosting), so installed copies from before the move still find `appcast.xml`.

The app's website, served at **x.floor1point2.com**: one page about X for macOS with a Download button, the update feed installed copies check, and the current release. It's static, with no build step: `index.html` with inline CSS and JS, `privacy.html`, `404.html`, the fonts in `fonts/`, the app icon (`icon.png` at 512 px, `icon-64.png` for the favicon and header), `_headers`, `robots.txt` and `sitemap.xml`. Only the bar (floor1point2.com) and Google Analytics load from other servers. It follows Rill's and Cue's sites (`../Rill/site/`, `../Cue/site/`).

- **Public, under the studio.** Indexed, with a sitemap, canonical and link-preview tags on `https://x.floor1point2.com/`. The footer credits Floor 1.2 and links to Blit and Rune; contact is `hello@floor1point2.com`. The studio's build forbids the personal name and domains on its sites, so keep them off these pages. **Open source:** a chip in the hero, the spec sheet's Source row and the footer's Source link point at `github.com/floor1point2/X` (MIT); the repository has to be public for those links to work.
- **The Floor 1.2 bar** is the first thing in `<body>` on every page, with `data-current="x"`. X has no entry in floor1point2.com's `apps.json` yet, so the bar doesn't list X or light it until one is added there. The header is sticky at z-index 40, the scanlines 50, both under the bar's 1000.
- **Analytics:** GA4 `G-6PEKWSV9DJ`, the Floor 1.2 property, in a commented block in each page's `<head>` (as on Blit). Events, each with `app_id: "x"`: `x_page_view`, `x_download_click` (`placement` header, hero or get), `x_source_click` (`placement` spec or footer) and the bar's `bar_click`. `privacy.html` says the site uses Google Analytics and Google may set cookies; the app itself has none.
- **CSP** (`_headers`): `script-src` adds floor1point2.com (bar.js) and googletagmanager.com (gtag.js), with `'unsafe-inline'` for the inline scripts and the bar's `onerror`; `style-src 'unsafe-inline'` for the inline styles and the bar's shadow-root styles; `font-src` floor1point2.com for the bar's font; `img-src` and `connect-src` the Google Analytics endpoints.
- **Design:** the family's look (Rill's and Cue's sites): always-dark greys, Silkscreen for labels and headings and VT323 for the rest (bundled in `fonts/` with their OFL licences), faint scanlines, pixel glyphs drawn by the page's script. The accent is the app icon's cyan, `#00EDFF`, kept for what's lit or chosen (the Download buttons, the selected tab, the You were here line); the heading has the icon's cyan and magenta split as a text shadow. The page draws the app's window in HTML and CSS, as of 0.5.0: the toolbar's capsule groups with the Following feed menu in the middle, the For you and Following tabs, placeholder posts with no real content, a You were here line, and the status strip's countdown. Update the drawing when the toolbar or status strip changes. It refreshes at zero and then every 60 seconds, and clicking the feed shows a pull. With Reduce Motion on, nothing slides, blinks or spins.
- **The icon, not X's brand.** The app icon (the user's choice, 2026-10-17) is the only artwork. It contains X's mark, so the page says plainly, near the top and in the details, that the app is independent of X Corp. Don't add X's wordmark, its blue, or screenshots of real posts.
- **Icon files:** made from `Resources/x-glitch-icon.png` by the app's own renderer, so the page and the Dock match. After changing the artwork, run:

  ```bash
  swift scripts/render-icon.swift Resources/x-glitch-icon.png /tmp/x.iconset
  cp /tmp/x.iconset/icon_256x256@2x.png site/icon.png
  cp /tmp/x.iconset/icon_32x32@2x.png site/icon-64.png
  ```
- **Copy:** literal and short, a sentence or two a card.
- **Download:** all three Download buttons (header, hero, closing) link to `downloads/X.zip` from the start, so they work even if the feed can't be read. The page reads `appcast.xml` only for the version, date, notes, size and minimum macOS. Keep a release published: with no `downloads/X.zip` the buttons lead to the 404.

Preview locally:

```bash
python3 -m http.server 8765 --directory site
```

## Hosting (one-time, in your Cloudflare account)

1. Cloudflare dashboard › Workers & Pages › Create › Pages › Connect to Git, and choose `floor1point2/X`.
2. Project name `x` (or any free name), production branch `main`, no framework preset, no build command, build output directory `site`.
3. After the first deployment, the project's Custom domains › Set up a domain › `x.floor1point2.com`. With floor1point2.com on Cloudflare DNS, Pages adds the CNAME record itself.
4. The old address: on the `banast.as` zone, a Redirect Rule (or Bulk Redirect) sends `x.banast.as/*` to `https://x.floor1point2.com/${1}` with a 301, keeping the query string. Remove `x.banast.as` from the Pages project's custom domains once the rule is in place. Keep the rule while copies built before 2026-12-18 may still be installed: their `SUFeedURL` is `https://x.banast.as/appcast.xml`.

Pages deploys on each push to `main`. A retry in Pages rebuilds that deployment's own commit, not the branch's newest: to deploy the newest, push or Create deployment. `404.html` matters: without it Pages answers any missing path, `appcast.xml` before the first release among them, with `index.html` and a 200.

## Downloads and updates

`PUBLISH=1 INSTALL=1 VERSION=… NOTES="…" scripts/release.sh` puts the notarized build here: `downloads/X-<version>-<build>.zip` (the one Sparkle updates fetch, a name of its own for each build) and `downloads/X.zip` (the Download button), and writes `appcast.xml`, the feed installed copies check once a day (`SUFeedURL`, which only release builds carry). Then it commits those and pushes `main`. Each zip is signed with Blit's EdDSA key, as Rune's and Cue's are (the release Mac's Keychain; the public half is `PUBLIC_KEY` in `scripts/release.sh`). Only the current release is kept here. `_headers` keeps the feed uncached.

Publishing makes the download public at that URL: run it with `PUBLISH=1` only when you mean to release.
