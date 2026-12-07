<design-context>
---
version: 1.0
name: volty
description: "Dense dark market app in the manner of Stockbit: Twitch colours, Inter type, flat surfaces with soft corners."

colors:
  primary: "#6E56CF"        # violet: filled buttons, logo, positive sector
  primary-text: "#BAA7FF"   # purple text: active menu/tab, links
  gain: "#26A69A"           # price up, positive arrow
  loss: "#EF5350"           # price down, negative arrow
  primary-soft: "#291F43"
  background: "#0E0E10"     # phone screens, dialogs
  shell: "#070708"          # web window, sidebar and main panel
  surface: "#18181B"
  surface-raised: "#1F1F23"
  text: "#EFEFF1"
  text-muted: "#ADADB8"     # secondary text
  border: "#2F2F35"

typography:
  display: "Inter 600"
  body: "Inter"
  scale: [13, 15, 17, 22, 28]   # meta, body, heading, title, hero

spacing:
  base: 4px
  scale: [4, 8, 12, 16, 20, 24, 32, 40, 56, 72]

radius:
  all: 10px     # soft corners; company logos are circles

motion:
  duration-fast: 120ms
  duration-base: 200ms
  easing: "cubic-bezier(0.25, 1, 0.5, 1)"   # ease-out-quart

breakpoints: [640px, 834px, 1070px, 1440px]
---

## Rationale

Dark market dashboard in the manner of Twitch (colour), set in Inter. Dense, flat, readable at night when the US market is open.

## 1. Brand

The app UI shows no wordmark or logo (user decision, 2026-12-07). `app/brand/` remains for the icon, favicon and documents.

## 2. Colour

- Dark theme only. Purple marks what is active or clickable; the active menu or tab is **purple text only**, never a purple pill.
- Restrained colour (user decision, 2026-12-08): teal and red only on price change numbers, charts and sentiment arrows; scores, sentiment words, cashtags, volatility levels, stop prices and risk metrics are white. Never colour alone: keep the arrow, sign or word.

## 3. Typography

**Inter** only, as on the Railway dashboard (user decision, 2026-12-08; checked there: body 14/400, h1 28/400, labels 500-600). Our scale: 13 meta, 15 body and UI, 17 section heading, 22 metric figures, 28 page title and hero. Weights: 600 page titles, section headings and large figures; 500 labels, row titles, small figures and the selected item; 400 body. Tracking follows Inter's size formula (tighter as type grows). Tabular figures for numbers. OFL.

## 4. Components and layout

Character after Stockbit (user decision, 2026-12-08): compact, tabular, stream-first.

- Web shell as on Railway: the sidebar sits on the darker window colour with no border; the main area is one inset panel (8px margin top, right, bottom; 14px corners; 1px border).
- Web: text sidebar on the left; main column starts with a left-aligned search (pages, stocks, today's news) over the price ticker. Phones: text bottom bar and a "More" sheet.
- Search suggestions are the only glass surface (blur 22, 62% surface, 12% white edge).
- Buttons: 40px high, 8px corners, 15px medium; primary solid iris, secondary outlined.
- Page titles 22px; no figure larger than 30px.
- Stock lists are tables with column headers; sparklines are green or red by direction.
- News is a stream with cashtags ($NVDA), two lines per item: tickers, time, sentiment word with arrow and a flag button; then the headline (17px, lead 22px). Company, source and score live in tooltips. News charts show values only on hover.
- News is two columns: the news stream first (left), then market trends, sector heatmap and one tabbed Stocks panel (Gainers, Losers, Volatile, Covered, Watchlist).
- Sidebar: app mark only (no name) in deep iris, then Phosphor icon + label per page.
- News charts are two line trends: average price (1 month) and average news sentiment (30 days, green above zero and red below).
- Sector tiles are a colour heatmap (no photos): violet #6E56CF positive, dark violet #291F43 negative (user decision, an exception to green/red). Sectors have no identity colours.
- Fields are outlined (1px), with the label above; no floating labels, switches or chips. Forms are at most 720px wide.
- Company logos are circles. No gradient fills, no ripple effects, no boxed hero post; the heatmap is one block split by 1px lines.
- Sections are flat, separated by a 1px rule; no card boxes. No progress bars or gauge meters.
- Only explain what a number cannot say by itself; no filler subtitles.
- Stock logos: assets/logos (trademarks of their owners, used only to identify the stock).
- No persistent disclaimer banner (user decision); the "not investment advice" sentence lives in Learn > Limitations. This differs from PLAN.md section 5.

## Motion

- Sector tiles with a positive score get a diagonal shine every 4s (user request).
- Otherwise motion only marks a change of state: loaded content fades in (220ms), tab colour (150ms), heatmap selection (other tiles dim to 58%, 180ms), watch star scales (220ms); charts draw once.
- No page-load choreography or list stagger.
- The ticker's pause button pauses the ticker and the shine.

- Simulator (web only): an interactive three.js trading floor (web/office3d). Its wall screen shows the real job progress; the bots are decoration. Drag rotates, clicking a bot shows its task; static when reduced motion is on.

## Accessibility

- Body text at least 4.5:1. Visible 2px purple focus ring. Colour never carries meaning alone.
- Charts and transitions follow the reduced-motion setting where Flutter reports it; the ticker runs unless paused.

</design-context>

Use the design system above for all UI you generate.
