<design-context>
---
version: 1.1
updated: 2026-12-08
name: volty
description: "Dense dark market app: Stockbit character, Railway-style web shell, one violet, Inter, flat surfaces with soft corners."

colors:
  primary: "#6E56CF"        # filled buttons, logo, positive sector tile
  primary-text: "#BAA7FF"   # active menu/tab, links, chart lines, input focus
  primary-soft: "#291F43"   # negative sector tile, soft fills
  gain: "#0ECB81"           # price up, positive arrow
  loss: "#F6465D"           # price down, negative sentiment
  background: "#0E0E10"     # phone screens
  shell: "#070708"          # web window, sidebar and main panel
  surface: "#18181B"        # selected sidebar item, menus, dialogs
  surface-raised: "#1F1F23" # tooltips, disabled button
  text: "#EFEFF1"
  text-muted: "#ADADB8"
  border: "#2F2F35"

typography:
  family: "Inter"
  scale: [13, 15, 17, 22, 28]   # meta, body, heading, title, hero
  weights: [400, 500, 600]

spacing:
  base: 4px
  scale: [4, 8, 12, 16, 20, 24, 32, 40, 56, 72]

radius:
  default: 10px      # fields, menus, dialogs, tooltips
  button: 8px
  main-panel: 14px
  logo: circle

motion:
  tab: 150ms
  heatmap-selection: 180ms
  content: 220ms
  detail-page: 380ms
  chart-draw: 900ms
  easing: "ease-out-quart"

breakpoints:
  phone: "< 700px (bottom bar)"
  two-columns: ">= 900px (News, Movers, Simulator)"
  wide-sidebar: ">= 1100px (212px, otherwise 152px)"
---

## Rationale

A market dashboard for Indonesian retail investors, read at night when the US market is open. Dense, flat, quiet. The web view is the current focus. UI text is English.

## 1. Brand

- Sidebar shows the app mark only, no name, in `primary` (source: `app/brand/volty-mark.svg`).
- The browser tab title stays "volty".

## 2. Colour

- Dark theme only.
- Violet marks what is active, clickable or selected. An active tab is violet text, never a violet pill. The active sidebar item is violet text and icon on a neutral `surface` fill.
- Green and red only on price changes, chart lines, sentiment scores or words, and news headlines (user request, an exception to the dislike of red/green text below). No tinted chip or badge behind a word. Other figures (volatility, stop prices, risk metrics, cashtags) are white.
- Sector heatmap is the exception: violet = positive score, dark violet = negative. Never teal/red there.
- Never colour alone: keep the arrow, sign or word.

## 3. Typography

- **Inter** only (OFL), as on the Railway dashboard.
- 13 meta, 15 body and UI, 17 section heading, 22 metric figures, 28 page title and hero.
- 600 page titles and section headings; 500 labels, row titles, small figures, selected item; 400 body and every large figure (17px and up). Large numbers are never bold (user dislike).
- Tracking follows Inter's size formula (`tracking()` in `lib/theme.dart`).
- Tabular figures for numbers.

## 4. Layout

**Web (>= 700px), as on Railway**
- Sidebar sits directly on `shell`, with no border: mark, then Phosphor icon + label per page.
- Main area is one inset panel (8px margin top, right, bottom; 14px corners; 1px border), same colour as the sidebar.
- Panel order: search (left aligned, max 420px), price ticker, content (max 1400px on News, 1160px elsewhere).

**Phone (< 700px)**
- App bar, text bottom bar, "More" sheet. Search opens in a dialog.

**Pages:** News, Markets, Sectors, Movers, Watchlist, Simulator, Check, Learn, and stock detail.

**News:** title, then the sector heatmap across the full width as the filter (compact tiles, name and score), then two columns. Left: the news stream. Right: market trend, news sentiment trend, tabbed stocks panel.

## 5. Components

- **Sections** are flat, separated by a 1px rule. No card boxes.
- **Buttons:** 40px high, 8px corners, 15px medium. Primary solid violet, secondary outlined. No ripple.
- **Fields:** outlined 1px, label above. No floating labels, switches or chips. Forms at most 720px.
- **Stock lists** are tables with column headers. Sparklines are neutral grey, so a month trend never contradicts the coloured daily change beside it. The 8-hour news column shows the signed score.
- **Company logos** are circles (`assets/logos`; trademarks of their owners, used only to identify the stock).
- **News item:** two lines. Tickers, time, the signed model score in the sentiment colour, flag button; then the headline (17px, lead 22px, line height 1.45) in the same colour: green positive, red negative, white neutral. No sentiment word, arrow or chip in the list; the word lives in the score's tooltip and the correction dialog. Company and source live in tooltips.
- **Charts on News:** line trends with a faint fill to the dashed zero line (no glow), an end dot, no grid or value axis, and a floating label on hover. Other charts keep their grid, with ticks on round numbers, and one line below: values while hovering, otherwise the legend.
- **Sector heatmap:** one block split by 1px lines, no animation. On News, picking a filter dims the other tiles to 58%. On Sectors one tile is always selected, so it carries a small down arrow and nothing is dimmed. Never a border.
- **Price ticker:** frosted glass (blur 18, 50% surface, light top and bottom edge) floating over the content, on every page.
- **Search:** pages, stocks and today's news. Its suggestion panel and the ticker are the only glass surfaces (blur 22, 62% surface, 12% white edge).
- **Copy:** explain only what a number cannot say by itself. No filler subtitles. Do explain what would otherwise look like a bug: stop-loss distances capped at 25% or floored at 3%, and which close each figure is measured from (`p0_day`): the price range from the close before the forecast, with a warning when a newer price exists; stop-loss from the latest close. Internal terms such as κ go in tooltips.
- **Disclaimer:** no persistent banner; the sentence lives in Learn > Limitations. This differs from PLAN.md section 5.

## 6. Simulator 3D

The whole task happens inside one three.js trading floor (`web/office3d`) of fixed height. There is no form or result panel outside it.

- **Three cameras:** Your desk (enter the order), Floor (watch the team), Result (read the wall). A click on a colleague moves to their screens.
- **Order ticket:** real HTML mapped onto your monitor. Type to add a stock; edit amounts by typing, +/- 500 or arrow keys; drag a weight sideways to move capital while the total stays; edit the total to rescale; "Split equally". No bars.
- **Your monitor** retracts into the desk when you leave it.
- **Colleagues** are robots dressed as office workers (shirt, tie, jacket, headset, ID badge, chair).
- **Their screens** show detail computed from real closing prices: watch list, price chart, correlation, market board, returns table, daily closes. No invented numbers.
- Running shows real job progress on the wall; the result appears there after at least 3s of work. The robots are decoration.
- **Result screen** replays the scenario range day by day (`web/office3d/result.js`), then counts up the end metrics and lists risk contribution with logos. Move across the chart (or use left/right arrows) to read any day; "Replay" runs it again. Metrics that only exist for the last day are dimmed while reading another day: never invent daily values. Reduced motion shows the finished screen.
- **Phones (web under 600px and the Android app):** the same floor with a tall monitor and a tall wall screen; the ticket uses two lines per stock and bigger touch targets; slide a finger to read a day.
- **iOS app:** the same ticket and result screen drawn flat (`flat.js`), with no 3D and no animation.
- **Android and iOS** load `web/office3d` in a WebView from a server on 127.0.0.1 inside the app. Change the scene once and every platform follows.
- The plain Flutter form and text result are only the fallback when the scene cannot load.

## 7. Motion

- No looping decoration on the data pages.
- Otherwise motion marks a change of state: content fades in, tab colour, heatmap dimming, watch star scales, detail page fades in with the logo, charts draw once.
- Switching menu pages is instant. No page-load choreography or list stagger.
- The ticker's pause button pauses the ticker.

## 8. Accessibility

- Body text at least 4.5:1. Visible focus: 2px light ring on buttons, violet border on fields.
- Reduced motion stops transitions, shine and the 3D animation; the ticker runs until paused.

## 9. What the user does not like

Check this list before proposing any change. Each line is something the user rejected.

**Look**
- Anything that reads as "vibecoded": generic components, tacky or neon colour.
- Progress bars and gauge meters.
- Many rounded card boxes.
- Corners that are too sharp.
- A purple background on the active button or tab.
- A border around the selected heatmap tile.
- A purple that is too bright (`#9146FF`), or one too dull to catch the eye.
- Bright red and green text all over the screen; violet-only text felt washed out.
- Muted or purplish reds (wine, brick). The chosen pair is the Binance one: `#F6465D` and `#0ECB81` (picked from a comparison board, 2026-12-08).
- Green and red in the sector heatmap.
- A sidebar that is not dark enough, or a hard divider between sidebar and content.
- Ugly navigation icons and navigation font.

- Generic or vibecoded touches: tinted word chips, decorative glow and shine, odd axis numbers, rows of repeated "Add X" links, two stacked search boxes.

**Typography**
- Large bold numbers.
- A serif or any font that does not match the rest (e.g. the old "Today's News" subtitle).
- Loose tracking and uneven bold/semibold weights.

**Layout and content**
- Repetitive, boring layouts with little variety.
- A sparse, empty-looking desktop view.
- More than two columns on News.
- Having to scroll down to pick a sector filter and back up to read the result.
- Sentiment words that do not stand out; large sector tiles used as a filter.
- Too much text in the news stream.
- The "Price changes" histogram and the "Headline mood" table.
- A persistent "not investment advice" banner.
- The app name next to the logo inside the app.
- Indonesian UI text (the app ships in English).
- Simulation results in a separate box below the 3D scene.
- A generic portfolio form beside the 3D scene.
- Choppy animation.
- A static, poster-like result screen.
- Workers that do not look like employees, and monitors that show only a line chart.

**Behaviour**
- A ticker that does not move.
- Data reloading on every page change, and slow loading.

**How to work with these:** when taste is unclear, show two or three options with a preview and ask before building.

</design-context>

Use the design system above for all UI you generate.
