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
  gain: "#26A69A"           # price up, positive arrow
  loss: "#EF5350"           # price down, negative arrow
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
- Teal and red only on price changes, charts and sentiment arrows. Scores, sentiment words, cashtags, volatility levels, stop prices and risk metrics are white.
- Sector heatmap is the exception: violet = positive score, dark violet = negative. Never teal/red there.
- Never colour alone: keep the arrow, sign or word.

## 3. Typography

- **Inter** only (OFL), as on the Railway dashboard.
- 13 meta, 15 body and UI, 17 section heading, 22 metric figures, 28 page title and hero.
- 600 page titles, section headings, large figures; 500 labels, row titles, small figures, selected item; 400 body.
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

**News** has two columns only. Left, first: the news stream. Right: market trend, news sentiment trend, sector heatmap, one tabbed stocks panel (Gainers, Losers, Volatile, Covered, Watchlist).

## 5. Components

- **Sections** are flat, separated by a 1px rule. No card boxes.
- **Buttons:** 40px high, 8px corners, 15px medium. Primary solid violet, secondary outlined. No ripple.
- **Fields:** outlined 1px, label above. No floating labels, switches or chips. Forms at most 720px.
- **Stock lists** are tables with column headers. Sparklines teal or red by direction.
- **Company logos** are circles (`assets/logos`; trademarks of their owners, used only to identify the stock).
- **News item:** two lines. Tickers, time, sentiment word with arrow, flag button; then the headline (17px, lead 22px). Company, source and score live in tooltips.
- **Charts:** line trends. Average price (1 month) and average news sentiment (30 days, teal above zero, red below). Values appear on hover.
- **Sector heatmap:** one block split by 1px lines. The selected sector is shown by dimming the other tiles to 58%, never with a border. On Sectors one tile is always selected.
- **Search:** pages, stocks and today's news. Its suggestion panel is the only glass surface (blur 22, 62% surface, 12% white edge).
- **Copy:** explain only what a number cannot say by itself. No filler subtitles.
- **Disclaimer:** no persistent banner; the sentence lives in Learn > Limitations. This differs from PLAN.md section 5.

## 6. Simulator 3D (web)

On wide web the whole task happens inside one three.js trading floor (`web/office3d`) of fixed height. There is no form or result panel outside it.

- **Three cameras:** Your desk (enter the order), Floor (watch the team), Result (read the wall). A click on a colleague moves to their screens.
- **Order ticket:** real HTML mapped onto your monitor. Type to add a stock; edit amounts by typing, +/- 500 or arrow keys; drag a weight sideways to move capital while the total stays; edit the total to rescale; "Split equally". No bars.
- **Your monitor** retracts into the desk when you leave it.
- **Colleagues** are robots dressed as office workers (shirt, tie, jacket, headset, ID badge, chair).
- **Their screens** show detail computed from real closing prices: watch list, price chart, correlation, market board, returns table, daily closes. No invented numbers.
- Running shows real job progress on the wall; the result appears there after at least 3s of work. The robots are decoration.
- Narrow screens, or no WebGL, use the plain form and text result.

## 7. Motion

- Positive sector tiles get a diagonal shine every 4s.
- Otherwise motion marks a change of state: content fades in, tab colour, heatmap dimming, watch star scales, detail page fades in with the logo, charts draw once.
- Switching menu pages is instant. No page-load choreography or list stagger.
- The ticker's pause button pauses the ticker and the shine.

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
- Green and red in the sector heatmap.
- A sidebar that is not dark enough, or a hard divider between sidebar and content.
- Ugly navigation icons and navigation font.

**Typography**
- A serif or any font that does not match the rest (e.g. the old "Today's News" subtitle).
- Loose tracking and uneven bold/semibold weights.

**Layout and content**
- Repetitive, boring layouts with little variety.
- A sparse, empty-looking desktop view.
- More than two panels on News, or anything placed above the news.
- Too much text in the news stream.
- The "Price changes" histogram and the "Headline mood" table.
- A persistent "not investment advice" banner.
- The app name next to the logo inside the app.
- Indonesian UI text (the app ships in English).
- Simulation results in a separate box below the 3D scene.
- A generic portfolio form beside the 3D scene.
- Choppy animation.
- Workers that do not look like employees, and monitors that show only a line chart.

**Behaviour**
- A ticker that does not move.
- Data reloading on every page change, and slow loading.

**How to work with these:** when taste is unclear, show two or three options with a preview and ask before building.

</design-context>

Use the design system above for all UI you generate.
