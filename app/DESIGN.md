<design-context>
---
version: 1.1
updated: 2026-12-08
name: volty
description: "Dense dark market app: Stockbit character, Railway-style web shell, one violet, Inter, flat surfaces with soft corners."

colors:
  primary: "#5B2C9E"        # Amethyst; filled buttons, logo, positive sector tile
  primary-text: "#A87FE6"   # active menu/tab, links, chart lines, input focus
  primary-soft: "#1F1338"   # negative sector tile, soft fills
  gain: "#1E5645"           # fills: sector tiles, candle bodies, volume and bars (same as the sector heatmap)
  loss: "#7C3440"           # fills for losses
  gain-text: "#55C4A2"      # text, arrows, lines and wicks on dark; same hue as gain, lighter (>= 4.5:1)
  loss-text: "#E7556E"      # same for losses (5.0:1 on surface, 4.6:1 on raised); more saturated than a pale pink on purpose
  background: "#0E0E10"     # phone screens
  shell: "#070708"          # web window, sidebar and main panel
  surface: "#18181B"        # selected sidebar item; at 62% the base of every glass pop-up
  surface-raised: "#1F1F23" # tooltips, disabled button
  text: "#EFEFF1"
  text-muted: "#ADADB8"
  border: "#2F2F35"
  primary-edge: "#3B2178"   # 3px bottom edge of the filled violet button
  outline-edge: "#4A4A52"   # outlined button line and bottom edge
  gain-edge: "#123A2F"      # bottom edge of the Buy button (face gain)
  loss-edge: "#55222B"      # bottom edge of the Sell button (face loss)
  on-gain: "#F2FAF7"        # label on the Buy button (8.0:1 on gain)
  on-loss: "#FBEFF1"        # label on the Sell button (7.7:1 on loss)
  well: "#121215"           # text field fill, darker than the card
  hint: "#6E6E78"           # placeholder text (3.7:1 on well; owner-approved)

typography:
  family: "Inter"
  scale: [13, 15, 17, 22, 28]   # meta, body, heading, title, hero
  weights: [400, 450, 500]

spacing:
  base: 4px
  scale: [4, 8, 12, 16, 20, 24, 32, 40, 56, 72]

radius:
  default: 10px      # menus, dialogs, tooltips, search bar
  button: 12px       # chunky buttons
  field: 4px         # text fields (inset well)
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
- No app bar: the ticker is at the top, the page title sits under it with the search button beside it (the stock page puts back on its own row above the name, and search after the star). Bottom bar with icons only (Phosphor; names stay as tooltips and screen-reader labels) and a glass "More" sheet with the same icons. The bar has no fill or line of its own: content scrolls behind it under a true progressive blur that starts at nothing 48px above the icons and grows downwards (web: stacked CSS backdrop-filter layers with gradient masks; app: thin stepped layers), with only a light tint (at most 55%) so the blur stays visible. Search opens in a glass dialog.

**Pages:** Home, Markets, News, Sectors, Watchlist, Simulator, Check, Learn, and stock detail. Movers has no page or menu item: it is the second tab of Markets and `/movers` redirects there. Phone bottom bar: Home, Markets, Watchlist, Simulator, More (News, Sectors, Check and Learn live under More). Home is `/`; `/practice` and unknown paths open Home.

**News:** title "News", then a search field (left aligned, max 420 px; matches headline text, ticker symbol or company name over the whole database, newest first, 2+ characters, debounced; while a query is active the results replace the day view and the date bar and heatmap are hidden), then one compact left-aligned date bar (previous, a calendar button showing the day such as "Thu, 10 Dec 2026", next, "Today", small text, and below it a muted note of what a sentiment day covers; only days that have news are selectable in the calendar), the sector heatmap as the filter (the heatmap exists for the latest day only; other days use a sector chip filter), sentiment tabs, a glass sort menu and the headline stream, paginated 20 per page with "Showing a-b of n", Previous/Next and page numbers. Every headline in the database is reachable through the calendar. The market and sentiment graphs and the stocks panel are not on this page: the graphs live on Home. Live updates apply only to the latest day.

## 5. Components

- **Sections** are flat, separated by spacing. No card boxes and no horizontal rules between sections, rows or list items (user dislike). The only lines: the main panel outline, fields, and chart grids.
- **Buttons (Chunky):** 44px high (large 52px, min width 130), 12px corners, 15px medium (17px large). A 3px darker bottom edge: violet `#3B2178`, outlined `#4A4A52`, Buy `#123A2F`, Sell `#55222B`. Every Buy and Sell button, wherever it appears (stock page, order ticket, Next and Confirm), uses only these two colours: Buy face `#1E5645`, Sell face `#7C3440`. Pressed, the face moves down 2px and the edge shrinks to 1px. Primary solid violet (white label, 9.1:1), secondary a 1px `#4A4A52` outline with the same edge, disabled on `surface-raised` with a muted label. Buy is `gain` with `on-gain`, Sell is `loss` with `on-loss` (`buy_button_style`, `sell_button_style`). Focus is a 2px light ring. No ripple. TextButton keeps the old 40px, 8px shape.
- **Fields (inset well):** no outline, fill `#121215` (darker than the card), 4px corners, 44px high, 12px side padding, a soft dark line along the top edge as the inner shadow; focus adds an inner 1px violet (`primary-text`) line; placeholder `#6E6E78`. Label above at 13px muted. The search bar is the exception and keeps the 1px outline and 10px radius. No floating labels, switches or chips. Forms at most 720px.
- **Stock lists** are tables with column headers. Sparklines are neutral grey, so a month trend never contradicts the coloured daily change beside it. The 8-hour news column shows the signed score.
- **Watchlist star:** filled yellow `#FFC83D` when watched, grey outline otherwise (user decision).
- **Company logos** are circles (`assets/logos`; trademarks of their owners, used only to identify the stock).
- **News item:** two lines. Tickers, time, the signed model score in the sentiment colour, flag button; then the headline (17px, lead 22px, line height 1.45) in the same colour: green positive, red negative, white neutral. No sentiment word, arrow or chip in the list; the word lives in the score's tooltip and the correction dialog. Company and source live in tooltips.
- **Charts on News:** line trends with a faint fill to the dashed zero line (no glow), an end dot, no grid or value axis, and a floating label on hover. Other charts keep their grid, with ticks on round numbers, and one line below: values while hovering, otherwise the legend.
- **Sector heatmap:** one block split by 1px lines, no dimming, never a border. Selection is the violet fill. Tiles are laid out as a treemap, like puzzle pieces (user request): area follows the strength of the score (absolute value, with a floor so zero stays readable). The block is full width and 200px high on News (250px on phones). Positive tiles get a shine that sweeps every few seconds (user request); it stops with reduced motion or the ticker's pause button.
- **Price ticker:** frosted glass (blur 18, 50% surface, light top and bottom edge) floating over the content, on every page.
- **Search:** pages, stocks and today's news. Suggestions drop down in a glass panel under the field. The stock picker (`TickerField`) is a `RawAutocomplete`, because Flutter's `DropdownMenu` panel cannot be wrapped in glass; it shows two lines per stock, ticker over company name, since the list is only as wide as its field.
- **Floating pop-ups:** every floating pop-up uses glass. The recipe is `GlassSurface` in `lib/widgets/glass.dart`: surface `#18181B` at 62% (92% when the system asks for high contrast), backdrop blur 18, a thin white edge at 12%, corners 10 (rounded top only on a bottom sheet). Text on it is `ink` or `muted`; both stay at least 4.5:1 over the brightest fill in the app (checked in `test/glass_test.dart`), and under high contrast too. It applies to: dialogs (`show_glass_dialog` with `GlassDialogBody`: Search, Delete account, About from 600 px, Compare, "Wrong label?"), the calendar (`show_glass_date_picker`), bottom sheets (`show_glass_sheet`: the phone More sheet, About below 600 px), dropdowns and menus (`GlassMenuButton`, the search suggestions, `TickerField`, the chart-controls help), the day news popup and toasts (`show_toast`, a floating SnackBar with a glass body). Flutter's own `showDialog`, `showModalBottomSheet`, `showMenu`, `showDatePicker`, `AlertDialog`, `SimpleDialog`, `MenuAnchor`, `DropdownMenu` and bare `SnackBar` are not used (`test/glass_test.dart` scans `lib/` for them). Not floating, so not glass: the `/trade` page and its delivery scene, the sticky Buy and Sell bar. Edge bars keep their own recipes (the price ticker above, the phone bottom bar). Tooltips are one-line labels on the solid `surface-raised`; anything longer than a label is a glass popover instead.
- **Copy:** explain only what a number cannot say by itself. No filler subtitles. Do explain what would otherwise look like a bug: stop-loss distances capped at 25% or floored at 3%, and which close each figure is measured from (`p0_day`): the price range from the close before the forecast, with a warning when a newer price exists; stop-loss from the latest close. Internal terms such as κ go in tooltips.
- **Disclaimer:** no persistent banner; the sentence lives in Learn > Limitations. This differs from PLAN.md section 5.

### Stock detail

Wide (900px and up): on the left one large price chart with the forecast band, then 30-day sentiment, then volatility; on the right a panel with tabs News, Price range, Stop-loss. Narrow: chart first, then tabs. Trading is part of the page flow like in a broker app: Buy (`gain` chunky) and Sell (`loss` chunky, disabled with a hint when no shares are held) sit in the header on wide screens and in a sticky bar above the bottom navigation on phones; they open the order ticket. A **Your position** card (shares, average cost, live value, unrealized P/L with arrow) and **Open orders** with Cancel appear only when they apply. Stop-loss "Set as stop order" opens the ticket with sell, stop, the stop price and the whole position.

- **Price chart** (`lib/widgets/price_chart.dart`, own CustomPainter): candlesticks (rising hollow, falling filled) with volume, 1W/1M/3M (plus 1D, see below), MA 20/50, crosshair with price and date tags, OHLC legend that follows it, wheel or pinch zoom, drag pan, double click reset, keyboard arrows.
- **1D chart** (`lib/widgets/intraday_chart.dart`, default tab): live 5-minute IEX candles of the latest session on a fixed 09:30-16:00 New York axis (missing bars stay empty: IEX makes no bar for an interval without trades), with the h = 1 range as two bands (80% darker, 95% paler) around a dashed "Previous close" line; the "Likely range" toggle hides the bands so the candles fill the axis. The legend shows the day so far, marked provisional. A footer states the source ("IEX 5-minute bars, last bar from 10:15 New York") and that IEX volume is a small share of the market. The other tabs (1W to 3M, same ranges as the price chart) open the daily candles and never contain IEX bars. The tab also sets the forecast horizon of the band: 1D = 1 day, 1W = 5, 1M = 21, 3M = 63 trading days; it stays in sync with "Time ahead" in the Price range tab. Only this widget listens to price events; the page itself does not reload on them.
- **Live prices**: the ticker tape, Markets, Watchlist and Home rows and the "Last price" figure use the last IEX bar and the change against the previous close (outside market hours: the last session, labelled "last session 8 Dec"). The tape ends with "IEX · 09:40 NY". Sparklines stay daily. The 3D Simulator keeps using daily closes only.
- **Home** (`/`, `lib/features/home.dart`): the dashboard of a broker app, portfolio first. No page title: a small "Total portfolio" label, then the total in the hero size (this is the title), then profit/loss since the start with arrow, signed amount and percent, then "Active balance" in small muted text; and one small line (no Buy or Sell buttons on Home: trading starts from a stock page) (invested, market status, IEX note). The "virtual money, for education, not investment advice" disclaimer is no longer on Home (owner decision); it stays inside the order ticket. The Allocation sits on the right of the hero row (figures left, allocation right, vertically centred to each other; stacked under the figures when the left column is under 570 px wide). Then the Portfolio panel, a switch between two top-level tabs "Portfolio" and "Watchlist" (there is no separate Watchlist card): the Portfolio tab shows positions (no Sell button per row, and "Simulate these positions" which opens the Simulator with up to 10 holdings, largest first) with waiting orders and History as sub-tabs when they exist, and the Watchlist tab shows the starred stocks as rows (logo, ticker, name, live price and change, star to remove) five per page with the shared `Pager`, a "See all" link to `/watchlist` and, when empty, "Your watchlist is empty" with a "Browse all stocks" button; then small preview cards of other pages, each with a "See all" link: Markets (top 3 gainers and losers, live), Sector sentiment (the heatmap, tapping a sector opens Sectors), the two graphs "Market, past month" and "News sentiment, 30 days" (with the day-news hover popup), and Latest news (3 headlines). From 900 px Home is two independent columns (3:2, 56 px apart: `column_gap`) that both start at the top: the left column holds the hero, Portfolio (with its Watchlist tab) and Markets, and the right column holds the compact Sector sentiment heatmap, the two graphs and Latest news. The hero is part of the left column (it is not a full-width row), so the height of the cards on the right never opens a gap above Portfolio. Below 900 px everything is one column in the same order. Never more than two columns. Values follow live prices and the page reloads on `account:{token}` signals. A new account shows the 100,000 balance and "Buy your first stock". There is no "today's P/L" because no start-of-day portfolio value exists.
- **Allocation views:** the Allocation panel has one constant height for all three views, so switching never moves the layout: header (44 px, or 28 px heading plus 44 px tab row under it when the slot is narrower than 272 px) + 4 px + a chart box as high as the donut (`allocation_donut_size`: the slot width minus 14 px gap and a 120 px legend, clamped 150 to the max donut, 220 px in the Home hero; below 274 px it shrinks toward 100 px). The Donut, Bars and Treemap views all fill that box; the legend sits beside the donut inside it (rows scale from 22 to 16 px, gap 6 then 2 px, scrolls only beyond about 8 rows). The view switcher is a plain text tab row "Donut  Bars  Treemap" right of the "Allocation" header: the same `TextTab` as the Portfolio panel at 14 px, no icons, no chip, no border, 44 px tap height, selected = `primary_strong` and medium weight, others `muted`, button and selected semantics, keyboard focus ring. Bars: slices sorted largest first, rows share the box height (up to 52 px each, at least 18 px, centred when there are few) with a logo (Cash and Other keep their round chips), ticker, a bar (8 px tall, fully rounded, Amethyst from `primary_strong` stepping toward `primary` by rank, on a thin 4 px `primary_soft` track, longest bar fills the track) and a right-aligned tabular percent over USD value (percent and USD on one line when a row is shorter than 32 px, i.e. five or more rows). Treemap: squarified (`squarify` in `allocation_donut.dart`) over the full box width and height, 2 px gaps, 6 px radius, same flat tones as the donut, centred logo when 14 px or larger, ticker and percent when the tile has room. Legend only in Donut view. The choice is kept in shared_preferences (`allocation_view`, loaded before `runApp`, default Donut) and views cross-fade in 200 ms in the same box (none when animations are disabled).
- **Home details:** on wide screens the hero is figures on the left (264 px wide: "Total portfolio" label 15, the total in 40 px, change 17, balance 15, status lines 14) and the Allocation on the right, right-aligned to the left column's right edge, with 32 px between them (measured at 1280, 1440 and 1920 px; the donut grows with its slot from 150 to 220 px and the legend takes the rest, at least 110 px; the hero row stops at 820 px so a wide single column keeps the gap small). Portfolio panel text is deliberately a step larger than the type tokens (panel-only sizes in `home.dart`: top-level tabs 20, sub-tabs and row text 16, column headings, names and detail lines 14; the global tokens are unchanged), rows have 8 px vertical padding and 12 px hover padding, number columns are 112 px wide in the wide table and the right figure block is 128 px in the narrow row. The top-level tabs use the same `TextTab` as the sub-tabs (Positions, Waiting orders, History), only larger. The selected top-level tab, the sub-tab and each page live in the Home state, so tab switches, live price updates and reloads keep them (by name, so a sub-tab that disappears falls back to Positions). Signed out, Home shows a plain Watchlist panel in place of the tabs. Portfolio sub-tabs are Positions, Waiting orders and History; tab labels, column headings and row content share one left edge (hover backgrounds extend past it). History groups fills and cancelled/rejected orders by New York day (Today, Yesterday, then dates) under a monthly summary line, each row with logo, ticker and name, action, quantity x price, NY and WIB time, total and, for sells, realized P/L with arrow; no boxes or divider lines. Portfolio pagination: Positions shows every holding, Waiting orders every open order and History every fill, cancelled or rejected order, 5 per page (one constant, `page_size_default`). The list area of every tab has a fixed height of five rows (`ReservedRows` in `lib/widgets/pager.dart`), so a short last page, a list of 1 to 4 items and an empty list keep the same height and the empty rows stay as blank space; the pager sits at the same y on every page and exists only when there are more than 5 items. Rows have fixed heights: Positions 60 px in the wide table and 76 px in the narrow row, Waiting orders 60 in the wide table and 184 in the stacked row, Watchlist 60, History 62 from 560 px wide and 80 below (detail line wraps to two lines). History rows are grouped under day headings (40 px each), so its reserved height is the tallest page computed from all entries (never less than five rows under one heading), which keeps the pager still when a page has two day headings. With 5 or fewer items there is no pager. Otherwise a quiet right-aligned row sits under the list (shared `Pager` in `lib/widgets/pager.dart`): a muted 13 px tabular label such as "1 to 5 of 12" (words, no dot separators), then Previous and Next icon buttons (Phosphor caret-left and caret-right, 44 px tap targets, soft hover fill, focus ring, muted and inert at the ends, tooltips and semantics "Previous page" and "Next page"). No borders or boxes. Each tab keeps its own page while the user stays on Home (tab switches and data reloads do not reset it) and the page is clamped when the list shrinks. History paginates by entry: the day heading is drawn for the entries on the current page, so a day that continues on the next page gets its heading again, and the monthly summary stays above.
- **Waiting orders** (owner-approved "Option A, table in the Positions grid"; preview `brand/revisions-orders.html`; `lib/widgets/waiting_orders.dart`, bird in `lib/widgets/waiting_bird.dart`). From 940 px of panel width the list is a table with a header row in the Positions heading style (14, medium, `muted`) and 60 px rows with the Positions hover (12 px bleed, `primary_soft`); a row opens the stock page. Columns: Stock (32 px logo, ticker 16 medium, company name 14 `muted`), Type (a Buy or Sell tag, 12 px medium on `gain`/`on_gain` or `loss`/`on_loss`, 6 px radius, then Limit, Stop or Market at 16, with "Placed Today 10:42" in 14 `muted` underneath; times are New York: Today, Yesterday, a weekday within a week, then "1 Jul"), Qty, Trigger (limit or stop price, a dash for Market), Distance, Est. value and Cancel. Numbers are right-aligned in 52 / 104 / 112 px columns with 12 px gaps. Distance reads "2.1% away" with a 4 px proximity bar under it (72 px wide, `border` track, `primary_strong` fill, a 2 x 10 px `ink` tick at the trigger end): full at 0% away, empty at 8% or more. "Away" is how far the current price still has to move, as a percent of the current price, and its direction follows the order: buy limits and sell stops wait for the price to fall, sell limits and buy stops for it to rise; 0.0% once the trigger is reached. Queued market orders show a Phosphor moon (`e330`) and "Fills at the next open" in `primary_strong` (with the market open the moon goes and it reads "Fills at the next price"). Est. value is qty x trigger, or qty x current price for market orders; the current price is the live quote, else the held position's server price, and when there is none the Distance is a dash and a priced order falls back to its trigger. Under 940 px each order is a stacked 184 px row: logo, ticker, name and the estimated value on top; Order, Qty and Trigger label and value pairs indented under the name; the distance line and bar (full width, or the queued note); a footer with "Placed ..." and Cancel. Values scale down instead of overflowing, so the row holds at 320 px. Cancel is quiet `muted` 14 medium text with a Phosphor X (`e4f6`) in a 44 px tall target, a red tint on hover and no confirmation; it calls the existing cancel, then the row collapses (height and opacity, 260 ms, instant with reduced motion), the glass toast says "Order cancelled" and the data reloads (a failed cancel only reloads, no toast). The tab appears when there are open orders, and also stays while it is the selected sub-tab, so cancelling the last order shows the empty state; choosing another tab removes it. Empty state, inside the same five-row reserved height: the volty bird on a thin `outline_edge` perch looking at a small clock whose `primary_strong` hand turns once per 6 s (the bird blinks every 4 s), the title "No waiting orders" (17 medium) and one muted line, "Orders waiting for a price show here." With reduced motion the bird and hand are still and no Ticker runs; the Ticker is disposed with the widget. Three layouts by panel width: from 940 px the full table (Est. value and text Cancel columns); from 540 px a compact table where Est. value sits under Trigger and Cancel is an X icon; below 540 px stacked rows. The Home left column is only about 570 to 800 px on common laptop widths, so the compact table is the one most users see.
- **Settings** (`/settings`, `lib/features/settings.dart`; `/learn` redirects here; owner-approved design "A2, simplified" with duotone icons, About as row plus sheet, quiet crying bird; the preview is `brand/revisions.html`, section Settings). One centred column, max 600 px, no boxes or bordered cards: groups are separated by space (36 px, 28 px on phones), rows have a soft hover fill (white at 4%) and only a faint hairline between stacked rows. The purple (`primary`) profile header is the only strong shape: avatar (Google photo, otherwise the bird on `primary-soft`), the display name (17 px, white) and the email (13 px, `#E9DDFF`). It shows no "Member since" and no calendar icon, because the user data has no creation date. Groups have a 15 px heading with a 24 px duotone icon (`lib/widgets/duotone_icon.dart`: `primary-strong` stroke, soft lilac fill; red `loss-text` stroke for Danger zone); rows themselves have no icons and no icon chips, only a trailing caret or pencil. Account: Username row (sub line "Shown in the sidebar", the current name on the right, tap to edit); editing shows the inset-well field, Save and Cancel (stacked full width under 360 px) and the rule "2 to 24 characters: letters, numbers, spaces, . _ -" as helper text that turns `loss-text` on a bad value or a server error; clearing restores the Google name; saved shows the toast "Username saved". Session: Sign out (toast "Signed out") and About volty with the version on the right (`app_version`, same as pubspec) and a caret. Danger zone: Delete account in `loss-text` with the line "Erases your portfolio for good". The About row opens a sheet (centred dialog from 600 px, bottom sheet below) with the logo mark, wordmark, version chip, a Glossary link (shows the old About content, `LearnContent`, inside the sheet with a Back link) and Close; there is no Contact link because the app has no contact destination. The delete dialog (glass, scrolls when the screen is short or the keyboard is open, buttons pinned) has the quiet crying bird on top (`lib/widgets/crying_bird.dart`; one clipped 112 px box above the title, 16 px gap, so it can never paint over the field), "This erases your account and portfolio for good.", a "Type DELETE" inset-well field, an outlined Cancel and the chunky Sell-coloured Delete, disabled until DELETE is typed (the server still needs a session younger than 10 minutes). The bird is one 6 s loop: head tilted down, eye lowered, one slow tear (`#9CC8FF`) with a small damp glint under the eye, one wing wipe, then a pause. With reduced motion (system disable animations) the bird is still, the tear stays fixed and no Ticker runs; the Ticker is disposed when the dialog closes. Signed out the page shows the Google sign-in under Account and a single About row.
- **Order ticket** (`lib/widgets/order_ticket.dart`, opened as the full page `/trade`, `lib/features/trade.dart`, never a popup; Buy, Sell and Stop-loss all push it) is a step wizard, one decision per screen, little text, no boxes or chips, instant step changes (no cross-fade). It is a deliberate, full-size column (max 600 px, centred in the main panel; owner: the old 480 px strip was "far too small"). On top, on its own row and right-aligned, a quiet Close (X) button (44 px target, muted icon that brightens on hover, 2 px light focus ring, tooltip "Close"): it leaves the flow like the shell Back without placing an order, on every step except the result. Below it the page title "Order NVDA", then a header with logo (48), name, 45-day sparkline and the live price (22) with arrow and day change on every step, then a Back link and three dots (violet = current). Step 1: Buy and Sell as two large equal-width buttons side by side (60 px, owner request): the selected one is filled with `gain` `#1E5645` / `loss` `#7C3440` with an `on-gain` / `on-loss` label, the other is a quiet 1 px outline with its label in `gain-text` / `loss-text`; the fill eases in over 180 ms. Below, "Order type" and Market / Limit / Stop as 80 px rows (17 px title, 15 px line); tapping a type advances (a draft with a price, like Stop-loss, starts at step 2). Step 2: a 22 px step title ("Market order"), the limit or stop price as an underlined 22 px field, the share count as a 68 px light figure (52 on phones, shrinking to fit long numbers so the row never changes height) between 60 px round -/+ buttons that scale down while pressed and repeat while held (400 ms, then every 70 ms), 25/50/75/Max as text links, the estimated cost or proceeds (28 px, tweened over 200 ms) and available cash or shares held as label/value rows, and Next. Step 3: a "Review order" title, review rows (action, type, shares, price, total at 28 px), the virtual-money line and Confirm. Next and Confirm are 56 px chunky buttons that take the side colour (`gain` when buying, `loss` when selling, with the matching edge and label); the sliders use `gain-text` / `loss-text` so the flow reads as one direction. Then the result ("Bought 5 NVDA at $104.00 ...", "Order queued", "Order placed, waiting for $X" or the rejection reason) with Done (violet) and View portfolio. Reduced motion removes the fill ease, the press scale and the tween; hold-to-repeat stays. Over-cash and over-held orders are blocked before step 3. While the market is closed Next still works and a line says the order fills at the next open, 09:30 New York.
- **Trade page layout and step 2:** from 900 px `/trade` is two columns: the wizard on the left with Your position (figures only: no Sell or Sell all buttons) and Open orders below it, and on the right a flat panel about the stock (3-month close chart with live dot and crosshair, key figures, latest news) that never moves between steps; on phones it follows the wizard. Step 2 has a quiet Shares / Amount text switch on the title row. Shares mode: a slider in the side colour (1 to Max, whole numbers) with a value bubble while dragging and -/+ for fine steps. Amount mode: a USD figure with its own slider up to cash or position value, and one line such as "≈ 2 shares · $702.80 · $297.20 left" because orders are whole shares (floor); under one share is an error. The whole step, Next included, fits at 1280x800 without scrolling.
- **Sign in** (Google only; `lib/widgets/sign_in.dart`, session in `lib/data/auth.dart`): trading needs an account. Signed out, `/trade` shows a minimal page instead of the wizard: the title "Sign in to trade", one muted line ("Practice with virtual money. Your current practice portfolio moves to your account.") and the Google button, nothing else; after sign-in the same ticker and draft continue straight into the wizard. `/sign-in` is the same page titled "Sign in". On web the button is Google's own (rendered by its script: filled black, rectangular, "Continue with Google", 280 px); on Android a quiet outlined button. Failure shows one short English line under it. Buy/Sell stay visible everywhere; Home without an account shows the market cards and a "Sign in to see your practice portfolio" line instead of the portfolio. When the existing account is kept (`kept_existing`), a one-line glass toast says the device portfolio was not merged; no modal.
- **Account row** at the bottom of the sidebar: signed out a quiet muted "Sign in" text item; signed in a 24 px round avatar (Google photo, initial as fallback) and the first name, which opens a glass menu above it with Sign out and Delete account. Delete asks for the typed word DELETE in a glass dialog; if the server wants a fresh login it says to sign out and sign in again first. On phones the same items sit at the end of the More sheet.
- **Markets** has two text tabs: All stocks (default: sector strip and stock table) and Movers (Top gainers / Top losers and Most volatile / Calmest boards, stacked under 900 px, two columns above).
- **Compare** (`lib/widgets/compare.dart`): the "Compare" button in the stock header picks up to 3 other stocks. While comparing, the candlestick chart is replaced by percent change since the first visible day (1W to 6M) with a table (last, 1 day, range change, daily volatility, sentiment), then 30-day sentiment and estimated daily volatility lines for the same stocks; comparing uses one full-width panel: the tabbed side panel and the single-stock blocks are hidden meanwhile. Line colours: violet (this stock), white, amber `#F0B95A`, sky `#5BB8E8`; never green or red, always with the ticker beside the colour.
- **Day news popup** (`lib/widgets/day_news.dart`): hovering or tapping a day on a sentiment chart (stock page and News) lists that day's headlines on a glass card. Needs `GET /news/today?day=`; never show another day's news.

### Headline Check

Composer on the left (text area, optional stock, button, on one `surface` fill), result on the right. Before a result, labelled made-up examples sit where the result will appear: no placeholder text, dashes or empty slots. After scoring, the typed headline takes the sentiment colour and the examples move under the composer. Ctrl or Cmd + Enter submits.

## 6. Simulator 3D

The whole task happens inside one three.js trading floor (`web/office3d`) of fixed height. There is no form or result panel outside it, and one main monitor (your desk monitor) carries both the input and the output: the order ticket, then the progress, then the result. Nothing else is needed to read an input or an output.

- **Two cameras:** Your desk (the main monitor: enter the order, watch the progress, read the result) and Floor (watch the team); there is no Result camera. A click on a colleague moves to their screens. The scene opens directly on the main screen (the desk view): it starts at the desk pose, the canvas stays hidden until the first status message from the app has placed the camera (or 800 ms have passed), and that status picks the starting view with no intro animation, so no frame from another pose is ever visible. Later changes still glide over about 1.4 s, and with reduced motion they cut instantly.
- **Order ticket:** real HTML mapped onto your monitor. Type to add a stock; edit amounts by typing, +/- 500 or arrow keys; drag a weight sideways to move capital while the total stays; edit the total to rescale; "Split equally". No bars.
- **Main monitor** (`web/office3d/monitor.js`) switches between three states on the same screen: the order ticket, the running progress, and the result. Run: ticket to progress, then the result when the job is done and at least 3 s have passed. On the result, "Edit inputs" (back to the ticket, last result kept behind a "Last result" link beside the title), "Run again" (same inputs) and "Replay" (hidden with reduced motion) are buttons on the monitor. A failed run or a refused "Run again" returns to the ticket with the error shown there. The monitor retracts into the desk when you leave it, and rides out the same way in every state.
- **Colleagues** are robots dressed as office workers (shirt, tie, jacket, headset, ID badge, chair).
- **Phone:** the scene fills the screen edge to edge from under the title to the bottom of the screen, running behind the bottom bar so the progressive blur has something to blur; the app tells the scene how much is covered (`inset`) and the monitor fits above it.
- **Idle life:** each colleague has its own randomly timed activities (typing, reading, glancing and chatting, swivelling, stretching, sipping, papers, one at a time standing up and walking). A running simulation raises the pace; changes ease both ways. Nothing passes through anything, nothing pops.
- **No transition on the order ticket:** it rides the monitor fully opaque; never two copies of it.
- **Their screens** show detail computed from real closing prices: watch list, price chart, correlation, market board, returns table, daily closes. No invented numbers.
- Running shows real job progress (count of the 5,000 scenarios and the growing fan of paths) on the main monitor; the result replaces it on the same monitor after at least 3s of work. The robots are decoration and are only seen from the Floor camera.
- **Decorative screens:** the monitors on the colleagues' desks and the big board on the back wall show market ambience only (closing prices, market board). They are never needed to read an input or an output, and no result is ever drawn on them.
- **Accessibility:** the monitor is real HTML plus one canvas inside the iframe. The canvas has an accessible name, the result summary (median, chance of loss, VaR, CVaR, drawdown) sits in a live region inside the iframe, focus moves to the new state when the screen changes, and the Flutter side keeps its own live-region summary around the iframe.
- **Result screen** (drawn into the canvas of the main monitor) replays the scenario range day by day (`web/office3d/result.js`), then counts up the end metrics and lists risk contribution with logos. Move across the chart (or use left/right arrows) to read any day; "Replay" runs it again. Metrics that only exist for the last day are dimmed while reading another day: never invent daily values. Reduced motion shows the finished screen.
- **Phones (web under 600px and the Android app):** the same floor with a tall main monitor; the ticket uses two lines per stock and bigger touch targets; slide a finger to read a day.
- **iOS app:** the same main monitor (ticket, progress, result) as a flat page (`flat.js` with `monitor.js`), with no 3D and no animation.
- **Messages:** the scene sends the app only `office-ready`, `office-failed`, `office-draft` and `office-run`; the app validates each (an unknown shape is dropped, and `office-draft` is parsed strictly). "Edit inputs" and "Last result" are local to the scene and send nothing.
- **Android and iOS** load `web/office3d` in a WebView from a server on 127.0.0.1 inside the app. Change the scene once and every platform follows.
- The plain Flutter form and text result are only the fallback when the scene cannot load.

## 7. Motion

- Loading shows a skeleton shaped like the content (`lib/widgets/skeleton.dart`), pulsing gently; never a spinner or a "Loading…" line. Static with reduced motion.

- No looping decoration on the data pages, except the shine on positive sector tiles (user request).
- Otherwise motion marks a change of state: content fades in, tab colour, watch star scales, charts draw once.
- Switching pages is instant, including opening and leaving a stock (no fade, no flying logo: user dislike). No page-load choreography or list stagger.
- The ticker's pause button pauses the ticker.

## 8. Accessibility

- Body text at least 4.5:1, also on glass pop-ups (92% surface under system high contrast). Visible focus: 2px light ring on buttons, inner violet line on fields.
- Reduced motion stops transitions, shine and the 3D animation; the ticker runs until paused.

## 9. What the user does not like

Check this list before proposing any change. Each line is something the user rejected.

**Look**
- A plain or solid background on any floating pop-up (dialog, sheet, menu, dropdown, toast): all of them are glass.
- Anything that reads as "vibecoded": generic components, tacky or neon colour.
- Progress bars and gauge meters.
- Many rounded card boxes.
- Corners that are too sharp.
- A purple background on the active button or tab.
- A border around the selected heatmap tile.
- A purple that is too bright (`#9146FF`), or one too dull to catch the eye.
- Bright red and green text all over the screen; violet-only text felt washed out.
- Bright green or red buttons (the old Binance pair `#0ECB81` / `#F6465D`, removed). Buy and Sell buttons use only the muted `gain` and `loss` fills; bright colours appear only as text (`gain-text`, `loss-text`).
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
