<design-context>
---
version: 1.1
updated: 2026-12-08
name: volty
description: "Dense dark market app: Stockbit character, Railway-style web shell, one violet, Inter, flat surfaces with soft corners."

colors:
  primary: "#5E35B1"        # filled buttons, logo, positive sector tile
  primary-text: "#9D7BEA"   # active menu/tab, links, chart lines, input focus
  primary-soft: "#201540"   # negative sector tile, soft fills
  gain: "#1E5645"           # fills: sector tiles, candle bodies, volume and bars (same as the sector heatmap)
  loss: "#7C3440"           # fills for losses
  gain-text: "#55C4A2"      # text, arrows, lines and wicks on dark; same hue as gain, lighter (>= 4.5:1)
  loss-text: "#E7556E"      # same for losses (5.0:1 on surface, 4.6:1 on raised); more saturated than a pale pink on purpose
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
  weights: [400, 450, 500]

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
  content: 220ms
  page-change: instant
  chart-draw: 900ms
  easing: "ease-out-quart"

breakpoints:
  phone: "< 700px (bottom bar)"
  two-columns: ">= 900px (Home cards, Markets movers, Simulator)"
  wide-sidebar: ">= 1100px (212px, otherwise 152px)"
---

## Rationale

A market dashboard for Indonesian retail investors, read at night when the US market is open. Dense, flat, quiet. The web view is the current focus. UI text is English.

## 1. Brand

- Sidebar shows the app mark in `primary` (source: `app/brand/volty-mark.svg`, drawn by `AppMark`) and the name "volty" beside it, set as `wordmark_style` in `lib/theme.dart`: Inter at 20 px, the display cut (opsz 32), weight 380, tracking -3.0% (option C, Light, in `app/brand/index.html`; the other options stay there as the record). The wordmark sits 1.75 px above the box centre so its x-height is centred on the mark. Logo files: `volty-mark.svg`, `volty-app-icon*.svg`, `volty-logo*.svg`, `volty-wordmark.svg`, plus `wordmarks/` and `lockups/` per option. Web icons (`web/favicon.png`, `web/icons/*`) are rendered from the same mark; the maskable ones are full-bleed with the bird inside the safe zone.
- The browser tab title stays "volty".

## 2. Colour

- Dark theme only.
- Violet marks what is active, clickable or selected. An active tab is violet text, never a violet pill. The active sidebar item is violet text and icon on a neutral `surface` fill.
- Green and red only on price changes, chart lines, sentiment scores or words, and news headlines (user request, an exception to the dislike of red/green text below). No tinted chip or badge behind a word. Other figures (volatility, stop prices, risk metrics, cashtags) are white.
- Sector heatmap: muted green `#1E5645` for a positive score, muted red `#7C3440` for negative, neutral `surface` with no news, violet `primary` only for the selected tile (user decision; replaces the older violet/dark-violet rule). Arrow and signed score stay, and the selected tile has a small check, so colour is never alone.
- Never colour alone: keep the arrow, sign or word.

## 3. Typography

- **Inter** only (OFL), as on the Railway dashboard.
- 13 meta, 15 body and UI, 17 section heading, 22 metric figures, 28 page title and hero.
- Light titles (user chose option C): 450 page titles, stock title and lead headline; 500 section headings, labels, row titles, tabs and selected items; 400 body, normal headlines and every large figure. Nothing at 600 or more; large numbers are never bold.
- Tracking follows Inter's size formula (`tracking()` in `lib/theme.dart`).
- Tabular figures for numbers.

## 4. Layout

**Web (>= 700px), as on Railway**
- Sidebar sits directly on `shell`, with no border: mark, then Phosphor icon + label per page.
- Main area is one inset panel (8px margin top, right, bottom; 14px corners; 1px border), same colour as the sidebar.
- Panel order: search (left aligned, max 420px), price ticker, content (max 1400px on News, 1160px elsewhere).

**Phone (< 700px)**
- No app bar: the ticker is at the top, the page title sits under it with the search button beside it (the stock page puts back on its own row above the name, and search after the star). Bottom bar with icons only (Phosphor; names stay as tooltips and screen-reader labels) and a plain solid "More" sheet with the same icons (the user rejected glass there). The bar has no fill or line of its own: content scrolls behind it under a true progressive blur that starts at nothing 48px above the icons and grows downwards (web: stacked CSS backdrop-filter layers with gradient masks; app: thin stepped layers), with only a light tint (at most 55%) so the blur stays visible. Search opens in a dialog.

**Pages:** Home, Markets, News, Sectors, Watchlist, Simulator, Check, Learn, and stock detail. Movers has no page or menu item: it is the second tab of Markets and `/movers` redirects there. Phone bottom bar: Home, Markets, Watchlist, Simulator, More (News, Sectors, Check and Learn live under More). Home is `/`; `/practice` and unknown paths open Home.

**News:** title "News", then a search field (left aligned, max 420 px; matches headline text, ticker symbol or company name over the whole database, newest first, 2+ characters, debounced; while a query is active the results replace the day view and the date bar and heatmap are hidden), then one compact left-aligned date bar (previous, a calendar button showing the day such as "Thu, 10 Dec 2026", next, "Today", small text, and below it a muted note of what a sentiment day covers; only days that have news are selectable in the calendar), the sector heatmap as the filter (the heatmap exists for the latest day only; other days use a sector chip filter), sentiment tabs, a glass sort menu and the headline stream, paginated 20 per page with "Showing a-b of n", Previous/Next and page numbers. Every headline in the database is reachable through the calendar. The market and sentiment graphs and the stocks panel are not on this page: the graphs live on Home. Live updates apply only to the latest day.

## 5. Components

- **Sections** are flat, separated by spacing. No card boxes and no horizontal rules between sections, rows or list items (user dislike). The only lines: the main panel outline, fields, and chart grids.
- **Buttons:** 40px high, 8px corners, 15px medium. Primary solid violet, secondary outlined. No ripple.
- **Fields:** outlined 1px, label above. No floating labels, switches or chips. Forms at most 720px.
- **Stock lists** are tables with column headers. Sparklines are neutral grey, so a month trend never contradicts the coloured daily change beside it. The 8-hour news column shows the signed score.
- **Watchlist star:** filled yellow `#FFC83D` when watched, grey outline otherwise (user decision).
- **Company logos** are circles (`assets/logos`; trademarks of their owners, used only to identify the stock).
- **News item:** two lines. Tickers, time, the signed model score in the sentiment colour, flag button; then the headline (17px, lead 22px, line height 1.45) in the same colour: green positive, red negative, white neutral. No sentiment word, arrow or chip in the list; the word lives in the score's tooltip and the correction dialog. Company and source live in tooltips.
- **Charts on News:** line trends with a faint fill to the dashed zero line (no glow), an end dot, no grid or value axis, and a floating label on hover. Other charts keep their grid, with ticks on round numbers, and one line below: values while hovering, otherwise the legend.
- **Sector heatmap:** one block split by 1px lines, no dimming, never a border. Selection is the violet fill. Tiles are laid out as a treemap, like puzzle pieces (user request): area follows the strength of the score (absolute value, with a floor so zero stays readable). The block is full width and 200px high on News (250px on phones). Positive tiles get a shine that sweeps every few seconds (user request); it stops with reduced motion or the ticker's pause button.
- **Price ticker:** frosted glass (blur 18, 50% surface, light top and bottom edge) floating over the content, on every page.
- **Search:** pages, stocks and today's news. Glass (`GlassSurface` in `lib/widgets/glass.dart`: surface at 62% with a blurred backdrop and a thin white edge, the same as the day news popup) is used on every dropdown menu: the search suggestions, the News sort menu (`GlassMenuButton`, own overlay, because Flutter's `MenuAnchor` panel shows no blur on web) and the stock picker (`TickerField`, a `RawAutocomplete`, because Flutter's `DropdownMenu` panel cannot be wrapped; two lines per stock, ticker over company name, since the list is only as wide as its field), plus the price ticker, the day news popup and the phone bottom bar. The phone More drawer is glass too (a bottom sheet with a transparent panel and a `GlassSurface` with rounded top corners, own drag handle). Dialogs stay solid. New dropdowns and sheets must use `GlassSurface`.
- **Copy:** explain only what a number cannot say by itself. No filler subtitles. Do explain what would otherwise look like a bug: stop-loss distances capped at 25% or floored at 3%, and which close each figure is measured from (`p0_day`): the price range from the close before the forecast, with a warning when a newer price exists; stop-loss from the latest close. Internal terms such as κ go in tooltips.
- **Disclaimer:** no persistent banner; the sentence lives in Learn > Limitations. This differs from PLAN.md section 5.

### Stock detail

Wide (900px and up): on the left one large price chart with the forecast band, then 30-day sentiment, then volatility; on the right a panel with tabs News, Price range, Stop-loss. Narrow: chart first, then tabs. Trading is part of the page flow like in a broker app: Buy (primary) and Sell (secondary, disabled with a hint when no shares are held) sit in the header on wide screens and in a sticky bar above the bottom navigation on phones; they open the order ticket. A **Your position** card (shares, average cost, live value, unrealized P/L with arrow) and **Open orders** with Cancel appear only when they apply. Stop-loss "Set as stop order" opens the ticket with sell, stop, the stop price and the whole position.

- **Price chart** (`lib/widgets/price_chart.dart`, own CustomPainter): candlesticks (rising hollow, falling filled) with volume, 1W/1M/3M (plus 1D, see below), MA 20/50, crosshair with price and date tags, OHLC legend that follows it, wheel or pinch zoom, drag pan, double click reset, keyboard arrows.
- **1D chart** (`lib/widgets/intraday_chart.dart`, default tab): live 5-minute IEX candles of the latest session on a fixed 09:30-16:00 New York axis (missing bars stay empty: IEX makes no bar for an interval without trades), with the h = 1 range as two bands (80% darker, 95% paler) around a dashed "Previous close" line; the "Likely range" toggle hides the bands so the candles fill the axis. The legend shows the day so far, marked provisional. A footer states the source ("IEX 5-minute bars, last bar from 10:15 New York") and that IEX volume is a small share of the market. The other tabs (1W to 3M, same ranges as the price chart) open the daily candles and never contain IEX bars. The tab also sets the forecast horizon of the band: 1D = 1 day, 1W = 5, 1M = 21, 3M = 63 trading days; it stays in sync with "Time ahead" in the Price range tab. Only this widget listens to price events; the page itself does not reload on them.
- **Live prices**: the ticker tape, Markets, Watchlist and Home rows and the "Last price" figure use the last IEX bar and the change against the previous close (outside market hours: the last session, labelled "last session 8 Dec"). The tape ends with "IEX · 09:40 NY". Sparklines stay daily. The 3D Simulator keeps using daily closes only.
- **Home** (`/`, `lib/features/home.dart`): the dashboard of a broker app, portfolio first. No page title: a small "Total portfolio" label, then the total in the hero size (this is the title), then profit/loss since the start with arrow, signed amount and percent, then "Active balance" in small muted text; Buy and Sell buttons; and one small line (invested, market status, IEX note). The "virtual money, for education, not investment advice" disclaimer is no longer on Home (owner decision); it stays inside the order ticket. An allocation donut sits beside the figures (below them in a narrow column; inside its slot the legend goes under the donut when it is under 280 px wide). Then the Portfolio panel (positions with per-row Sell and "Simulate these positions" which opens the Simulator with up to 10 holdings, largest first; waiting orders and recent trades as tabs when they exist), then small preview cards of other pages, each with a "See all" link: Markets (top 3 gainers and losers, live), Watchlist, Sector sentiment (the heatmap, tapping a sector opens Sectors), the two graphs "Market, past month" and "News sentiment, 30 days" (with the day-news hover popup), and Latest news (3 headlines). From 900 px Home is two independent columns (3:2) that both start at the top: the left column holds the hero, Portfolio, Markets and Watchlist, and the right column holds the compact Sector sentiment heatmap, the two graphs and Latest news. The hero is part of the left column (it is not a full-width row), so the height of the cards on the right never opens a gap above Portfolio. Below 900 px everything is one column in the same order. Never more than two columns. Values follow live prices and the page reloads on `account:{token}` signals. A new account shows the 100,000 balance and "Buy your first stock". There is no "today's P/L" because no start-of-day portfolio value exists.
- **Home details:** on wide screens the Allocation donut and legend sit directly beside the portfolio figures with a 40 px gap, left-aligned, not pushed to the column's right edge. Portfolio tabs are Positions, Waiting orders and History; tab labels, column headings and row content share one left edge (hover backgrounds extend past it). History groups fills and cancelled/rejected orders by New York day (Today, Yesterday, then dates) under a monthly summary line, each row with logo, ticker and name, action, quantity x price, NY and WIB time, total and, for sells, realized P/L with arrow; no boxes or divider lines.
- **Settings** (`/settings`; `/learn` redirects here): the sidebar account row is avatar, name and a gear; Learn is no longer in the nav, its text is Settings > About volty. Flat sections Account (email, editable Username 2-24 chars saved with PATCH /auth/me, clearing restores the Google name), Session (Sign out), Delete account (quiet red text, type DELETE, needs a session younger than 10 minutes) and About. Signed out it shows the Google sign-in and About.
- **Order ticket** (`lib/widgets/order_ticket.dart`, opened as the full page `/trade`, `lib/features/trade.dart`, never a popup; Buy, Sell and Stop-loss all push it) is a step wizard, one decision per screen, little text, no boxes or chips, instant step changes (no cross-fade). It is a deliberate, full-size column (max 600 px, centred in the main panel; owner: the old 480 px strip was "far too small"). On top, on its own row and right-aligned, a quiet Close (X) button (44 px target, muted icon that brightens on hover, 2 px light focus ring, tooltip "Close"): it leaves the flow like the shell Back without placing an order, on every step except the result. Below it the page title "Order NVDA", then a header with logo (48), name, 45-day sparkline and the live price (22) with arrow and day change on every step, then a Back link and three dots (violet = current). Step 1: Buy and Sell as two large equal-width buttons side by side (60 px, owner request): the selected one is filled with the Binance pair `gain_bright` `#0ECB81` / `loss_bright` `#F6465D` with a dark `#0E0E10` label (9.1:1 and 5.5:1; white would fail), the other is a quiet 1 px outline with its label in the side colour; the fill eases in over 180 ms. Below, "Order type" and Market / Limit / Stop as 80 px rows (17 px title, 15 px line); tapping a type advances (a draft with a price, like Stop-loss, starts at step 2). Step 2: a 22 px step title ("Market order"), the limit or stop price as an underlined 22 px field, the share count as a 68 px light figure (52 on phones, shrinking to fit long numbers so the row never changes height) between 60 px round -/+ buttons that scale down while pressed and repeat while held (400 ms, then every 70 ms), 25/50/75/Max as text links, the estimated cost or proceeds (28 px, tweened over 200 ms) and available cash or shares held as label/value rows, and Next. Step 3: a "Review order" title, review rows (action, type, shares, price, total at 28 px), the virtual-money line and Confirm. Next and Confirm are 56 px and take the side colour (green when buying, red when selling) so the flow reads as one direction. Then the result ("Bought 5 NVDA at $104.00 ...", "Order queued", "Order placed, waiting for $X" or the rejection reason) with Done (violet) and View portfolio. Reduced motion removes the fill ease, the press scale and the tween; hold-to-repeat stays. Over-cash and over-held orders are blocked before step 3. While the market is closed Next still works and a line says the order fills at the next open, 09:30 New York.
- **Trade page layout and step 2:** from 900 px `/trade` is two columns: the wizard on the left with Your position and Open orders below it, and on the right a flat panel about the stock (3-month close chart with live dot and crosshair, key figures, latest news) that never moves between steps; on phones it follows the wizard. Step 2 has a quiet Shares / Amount text switch on the title row. Shares mode: a slider in the side colour (1 to Max, whole numbers) with a value bubble while dragging and -/+ for fine steps. Amount mode: a USD figure with its own slider up to cash or position value, and one line such as "≈ 2 shares · $702.80 · $297.20 left" because orders are whole shares (floor); under one share is an error. The whole step, Next included, fits at 1280x800 without scrolling.
- **Sign in** (Google only; `lib/widgets/sign_in.dart`, session in `lib/data/auth.dart`): trading needs an account. Signed out, `/trade` shows a minimal page instead of the wizard: the title "Sign in to trade", one muted line ("Practice with virtual money. Your current practice portfolio moves to your account.") and the Google button, nothing else; after sign-in the same ticker and draft continue straight into the wizard. `/sign-in` is the same page titled "Sign in". On web the button is Google's own (rendered by its script: filled black, rectangular, "Continue with Google", 280 px); on Android a quiet outlined button. Failure shows one short English line under it. Buy/Sell stay visible everywhere; Home without an account shows the market cards and a "Sign in to see your practice portfolio" line instead of the portfolio. When the existing account is kept (`kept_existing`), a one-line SnackBar says the device portfolio was not merged; no modal.
- **Account row** at the bottom of the sidebar: signed out a quiet muted "Sign in" text item; signed in a 24 px round avatar (Google photo, initial as fallback) and the first name, which opens a glass menu above it with Sign out and Delete account. Delete asks for the typed word DELETE in a solid dialog; if the server wants a fresh login it says to sign out and sign in again first. On phones the same items sit at the end of the More sheet.
- **Markets** has two text tabs: All stocks (default: sector strip and stock table) and Movers (Top gainers / Top losers and Most volatile / Calmest boards, stacked under 900 px, two columns above).
- **Compare** (`lib/widgets/compare.dart`): the "Compare" button in the stock header picks up to 3 other stocks. While comparing, the candlestick chart is replaced by percent change since the first visible day (1W to 6M) with a table (last, 1 day, range change, daily volatility, sentiment), then 30-day sentiment and estimated daily volatility lines for the same stocks; comparing uses one full-width panel: the tabbed side panel and the single-stock blocks are hidden meanwhile. Line colours: violet (this stock), white, amber `#F0B95A`, sky `#5BB8E8`; never green or red, always with the ticker beside the colour.
- **Day news popup** (`lib/widgets/day_news.dart`): hovering or tapping a day on a sentiment chart (stock page and News) lists that day's headlines on a glass card. Needs `GET /news/today?day=`; never show another day's news.

### Headline Check

Composer on the left (text area, optional stock, button, on one `surface` fill), result on the right. Before a result, labelled made-up examples sit where the result will appear: no placeholder text, dashes or empty slots. After scoring, the typed headline takes the sentiment colour and the examples move under the composer. Ctrl or Cmd + Enter submits.

## 6. Simulator 3D

The whole task happens inside one three.js trading floor (`web/office3d`) of fixed height. There is no form or result panel outside it.

- **Three cameras:** Your desk (enter the order), Floor (watch the team), Result (read the wall). A click on a colleague moves to their screens. The scene opens directly on the main screen (the desk view): it starts at the desk pose, the canvas stays hidden until the first status message from the app has placed the camera (or 800 ms have passed), and that status picks the starting view with no intro animation, so no frame from another pose is ever visible. Later changes still glide over about 1.4 s, and with reduced motion they cut instantly.
- **Order ticket:** real HTML mapped onto your monitor. Type to add a stock; edit amounts by typing, +/- 500 or arrow keys; drag a weight sideways to move capital while the total stays; edit the total to rescale; "Split equally". No bars.
- **Your monitor** retracts into the desk when you leave it.
- **Colleagues** are robots dressed as office workers (shirt, tie, jacket, headset, ID badge, chair).
- **Phone:** the scene fills the screen edge to edge from under the title to the bottom of the screen, running behind the bottom bar so the progressive blur has something to blur; the app tells the scene how much is covered (`inset`) and the monitor and wall screen fit above it.
- **Idle life:** each colleague has its own randomly timed activities (typing, reading, glancing and chatting, swivelling, stretching, sipping, papers, one at a time standing up and walking). A running simulation raises the pace; changes ease both ways. Nothing passes through anything, nothing pops.
- **No transition on the order ticket:** it rides the monitor fully opaque; never two copies of it.
- **Their screens** show detail computed from real closing prices: watch list, price chart, correlation, market board, returns table, daily closes. No invented numbers.
- Running shows real job progress on the wall; the result appears there after at least 3s of work. The robots are decoration.
- **Result screen** replays the scenario range day by day (`web/office3d/result.js`), then counts up the end metrics and lists risk contribution with logos. Move across the chart (or use left/right arrows) to read any day; "Replay" runs it again. Metrics that only exist for the last day are dimmed while reading another day: never invent daily values. Reduced motion shows the finished screen.
- **Phones (web under 600px and the Android app):** the same floor with a tall monitor and a tall wall screen; the ticket uses two lines per stock and bigger touch targets; slide a finger to read a day.
- **iOS app:** the same ticket and result screen drawn flat (`flat.js`), with no 3D and no animation.
- **Android and iOS** load `web/office3d` in a WebView from a server on 127.0.0.1 inside the app. Change the scene once and every platform follows.
- The plain Flutter form and text result are only the fallback when the scene cannot load.

## 7. Motion

- Loading shows a skeleton shaped like the content (`lib/widgets/skeleton.dart`), pulsing gently; never a spinner or a "Loading…" line. Static with reduced motion.

- No looping decoration on the data pages, except the shine on positive sector tiles (user request).
- Otherwise motion marks a change of state: content fades in, tab colour, watch star scales, charts draw once.
- Switching pages is instant, including opening and leaving a stock (no fade, no flying logo: user dislike). No page-load choreography or list stagger.
- The ticker's pause button pauses the ticker.

## 8. Accessibility

- Body text at least 4.5:1. Visible focus: 2px light ring on buttons, violet border on fields.
- Reduced motion stops transitions, shine and the 3D animation; the ticker runs until paused.

## 9. What the user does not like

Check this list before proposing any change. Each line is something the user rejected.

**Look**
- The glass effect on the "More" sheet and on dropdown menus (sort, search suggestions): use a plain background.
- Anything that reads as "vibecoded": generic components, tacky or neon colour.
- Progress bars and gauge meters.
- Many rounded card boxes.
- Corners that are too sharp.
- A purple background on the active button or tab.
- A border around the selected heatmap tile.
- A purple that is too bright (`#9146FF`), or one too dull to catch the eye.
- Bright red and green text all over the screen; violet-only text felt washed out.
- Muted or purplish reds (wine, brick). The chosen pair is the Binance one: `#F6465D` and `#0ECB81` (picked from a comparison board, 2026-12-08).
- Bright, loud green and red blocks in the sector heatmap; violet/dark violet there was replaced.
- A sidebar that is not dark enough, or a hard divider between sidebar and content.
- Ugly navigation icons and navigation font.

- Generic or vibecoded touches: tinted word chips, decorative glow and shine, odd axis numbers, rows of repeated "Add X" links, two stacked search boxes.

**Typography**
- Large bold numbers.
- A serif or any font that does not match the rest (e.g. the old "Today's News" subtitle).
- Loose tracking, uneven weights, and titles or subtitles that look bold or heavy.

**Layout and content**
- A large placeholder inside a form box, and dashes or empty slots before there is a result.
- A cross-fade that shows two copies of the same interface (the order ticket).
- Characters that sit still unless a simulation runs.
- Many horizontal divider lines.
- A stock page that stacks everything in one long mix instead of tabs beside the charts.
- Simple charts with little interaction; a sentiment chart that cannot show the day's news.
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
- 3D objects passing through each other, characters vanishing instantly, motion that stops dead.
- A static, poster-like result screen.
- Workers that do not look like employees, and monitors that show only a line chart.

**Behaviour**
- A ticker that does not move.
- Data reloading on every page change, and slow loading.

**How to work with these:** when taste is unclear, show two or three options with a preview and ask before building.

</design-context>

Use the design system above for all UI you generate.
