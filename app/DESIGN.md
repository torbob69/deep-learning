<design-context>
---
version: 1.0
name: volty
description: "A calm, trustworthy stock-news and risk app for retail investors. Clean white and soft-lavender canvases, Inter / SF Pro typography with tight headlines, and one electric-violet brand colour. The logo is a white bird in flight on a violet tile: news taking off before the price moves."

colors:
  primary: "#8B3DFF"        # electric violet: actions, links, key numbers, selected states
  primary-strong: "#6A24E6" # hover / pressed, text-on-white links when extra contrast is needed
  primary-light: "#A26BFF"  # primary on dark backgrounds
  primary-soft: "#EFE6FF"   # tints: selected rows, chips, highlight bands
  on-primary: "#FFFFFF"
  background: "#FFFFFF"
  surface: "#F5F5F7"        # panels and alternating sections
  surface-violet: "#F1EAFF" # brand-tinted surfaces (onboarding, empty states)
  ink: "#1A0B3D"            # headings, wordmark, body text
  text-muted: "#6E6E73"     # secondary text (5.1:1 on white)
  border: "#D2D2D7"
  dark-background: "#12062E"
  dark-surface: "#1A0B3D"
  dark-text: "#F5F0FF"
  dark-text-muted: "#A1A1A6"
  accent: "#FF6FAE"         # pink, used sparingly (logo beak, small highlights); never for text
  data-up: "#8B3DFF"        # positive sentiment / up move in charts
  data-down: "#6E6E73"      # negative sentiment / down move (pair with an arrow or label, not colour alone)

typography:
  display:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Display', 'Inter Display', Inter, 'Helvetica Neue', Arial, sans-serif"
    fontSize: 48px
    fontWeight: 600
    lineHeight: 1.08
    letterSpacing: -0.015em
  heading:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Display', 'Inter Display', Inter, 'Helvetica Neue', Arial, sans-serif"
    fontSize: 28px
    fontWeight: 600
    lineHeight: 1.15
    letterSpacing: -0.01em
  body:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', Inter, 'Helvetica Neue', Arial, sans-serif"
    fontSize: 17px
    fontWeight: 400
    lineHeight: 1.47
    letterSpacing: -0.011em
  label:
    fontFamily: "-apple-system, BlinkMacSystemFont, 'SF Pro Text', Inter, 'Helvetica Neue', Arial, sans-serif"
    fontSize: 13px
    fontWeight: 600
    lineHeight: 1.3
  numeric:
    fontFeatureSettings: "'tnum'"   # tabular figures for prices, percentages and tables

spacing:
  base: 4px
  scale: [4, 8, 12, 16, 20, 24, 32, 40, 56, 72]

radius:
  sm: 8px
  md: 14px
  lg: 22px      # cards and panels
  icon: 22.5%   # app icon tile (58px on a 256px tile)
  pill: 980px

motion:
  duration-fast: 120ms
  duration-base: 200ms
  easing: "cubic-bezier(0.25, 1, 0.5, 1)"   # ease-out-quart

breakpoints: [640px, 834px, 1070px, 1440px]
---

## Rationale

volty turns hundreds of English-language headlines into a sentiment score and a volatility forecast for Indonesian retail investors. The design has to feel calm and trustworthy (it shows risk numbers) while staying friendly enough for people who are not professional traders. The system borrows Apple's restraint: generous whitespace, one brand colour, typography doing most of the work, and no decorative chrome. The personality comes from the violet brand colour and the bird mark.

## 1. Logo

The mark is a **white bird in flight** with raised wings, a small crest, a pink beak and a violet capsule eye, sitting on a **violet gradient tile** (#9C5BFF → #5B21D6). The bird stands for news taking off before the price moves; "volty" combines volatility and volt.

| File (`app/brand/`) | Use |
|---|---|
| `volty-app-icon.svg` | App icon, favicon, social avatar |
| `volty-app-icon-dark.svg` | App icon on dark surfaces |
| `volty-mark.svg` | Square mark (same as the app icon) |
| `volty-logo.svg` | Mark + wordmark on light backgrounds (header, slides) |
| `volty-logo-dark.svg` | Mark + wordmark on dark backgrounds |
| `volty-wordmark.svg` | Wordmark only, for formal documents |

Rules:
- The wordmark is lowercase **"volty" in Inter Display Bold**, converted to outlines, tracking -3 at 92px. Never retype it in a live font.
- Wordmark colour is ink #1A0B3D on light and #F5F0FF on dark.
- Keep clear space around the mark of at least 25% of the tile width. Minimum size: 24px for the icon, 96px wide for the lockup.
- Do not recolour the bird, rotate the tile, add shadows or outlines, or place the white bird directly on a light background without its tile.

## 2. Color

**Restrained strategy:** neutrals carry the surface; violet is the only interactive colour and stays at roughly 10% of any screen.

- **Primary #8B3DFF** for buttons, links, focus rings, selected states and the key number on a card. White text on it is 5.0:1 (AA).
- **Primary-strong #6A24E6** for hover/pressed and for small violet text where extra contrast helps.
- **Primary-light #A26BFF** replaces primary on dark backgrounds (6.1:1 on #000).
- **Soft violet #EFE6FF / #F1EAFF** for tinted surfaces and selected rows, never for text.
- **Ink #1A0B3D** for all body and heading text; **#6E6E73** for secondary text (5.1:1 on white, 4.7:1 on #F5F5F7).
- **Pink #FF6FAE** is a small brand accent only (the beak, a badge dot). Do not use it for text or data.
- **No red/green for sentiment.** Positive is violet, negative is grey, and both always carry an arrow (↑ ↓) or a label so colour is never the only signal.

## 3. Typography

One family in several weights, matching the project slides:

- **Apple devices** render the real **SF Pro** through `-apple-system`. SF Pro is used only as the system UI font at runtime; it is never embedded in brand assets.
- **Everywhere else** the app loads **Inter** (variable, with optical sizes so large headings use the Inter Display cut). Inter is OFL-licensed (`app/brand/Inter-LICENSE.txt`).
- Headings: weight 600, slightly negative tracking (-0.015em display, -0.01em headings), `text-wrap: balance`.
- Body: 17px / 400 / 1.47, tracking -0.011em, max line length about 70 characters.
- Bold inside text is 600, not 700.
- Prices, percentages and table columns use tabular figures (`tnum`) and right alignment.

## 4. Components

- **Cards and panels:** white on #F5F5F7 (or #F5F5F7 on white), radius 22px, no shadow; separate with spacing, not borders.
- **Buttons:** primary = violet fill, white 15–17px semibold label, pill radius, min height 44px. Secondary = violet text on #EFE6FF. Tertiary = violet text link.
- **Sentiment chips:** pill, 13px semibold. Positive: violet text on #EFE6FF with ↑. Neutral: ink on #F5F5F7. Negative: #6E6E73 on #F5F5F7 with ↓.
- **Charts:** one violet series for the subject, greys for comparison, thin #D2D2D7 gridlines, values labelled directly.
- **Disclaimer:** the mandatory "not investment advice" text is 13px #6E6E73, always visible on forecast screens, never hidden behind a tap.

## 5. Spacing and layout

Base unit 4px. Use 16–24px inside cards, 32–56px between sections. Mobile-first: single column under 640px, two columns from 834px, the full dashboard grid from 1070px. Tap targets are at least 44×44px.

## 6. Motion

Short and functional: 120ms for hover/press feedback, 200ms for panel and state changes, ease-out-quart. No bounce. Every animation has a `prefers-reduced-motion` fallback (instant or a simple crossfade).

## Accessibility

- Body text ≥ 4.5:1, large text ≥ 3:1. Checked pairs: #1A0B3D on #FFFFFF (18:1), #6E6E73 on #FFFFFF (5.1:1), white on #8B3DFF (5.0:1), #A26BFF on #12062E (5.6:1).
- Visible focus ring: 2px solid #8B3DFF with 2px offset (#A26BFF on dark).
- Colour never carries meaning alone (arrows, labels, or icons for sentiment and direction).
- All logo images have alt text ("volty").

</design-context>

Use the design system above for all UI you generate.
