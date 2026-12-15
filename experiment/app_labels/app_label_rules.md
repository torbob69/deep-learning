# App labelling rule (Stage 12)

The Section 11 final rules (tuned on SEntFiN), plus one change: material deals and investments count as positive.
Purpose: the app uses sentiment as a volatility covariate, so the question is whether the news would move the stock.

## Rule

Label each headline by its sentiment for an investor. Judge the effect on the company, asset or market that the headline is about.
Ask: **would an investor in this company, asset or market likely react to this headline today, and in which direction?**

- **positive:** the headline states good news, such as higher profit or sales, an earnings beat, raised guidance, an upgrade, a raised price target, a buy rating started or kept, a rising price (share, index, commodity or currency), a dividend increase or buyback, a bonus share issue, successful trial results, a regulatory approval, a favourable court ruling, or a **material** contract, customer, deal or investment (large for the size of the company).
- **negative:** the headline states bad news, such as a loss, lower profit or sales, an earnings miss, a downgrade, a sell rating, a cut price target, a falling price (share, index, commodity or currency), a lawsuit or investigation against the company, an outage, a recall, an accident, an impairment, a paused or abandoned project or deal, a regulatory setback, or a main shareholder pledging shares as loan collateral.
- **neutral:** everything else, such as routine announcements, small partnerships or product launches, charity and CSR, awards, event and conference participation, scheduled results with no outcome given, holdings and voting-rights filings, insider share sales, board or executive changes, price target changes with no stated direction, and market or macro commentary with no stated direction.

## Unclear cases

- **Materiality decides launches, partnerships and investments.** Positive only if the headline makes it look large for that company (a big amount, a major customer, a flagship product). Otherwise neutral.
- **Price targets:** "raises" or "from $A to a higher $B" is positive, "cuts" or "from $A to a lower $B" is negative. "Adjusts ... to $B" with no "from" value is neutral.
- **Results:** positive or negative only if the headline states the outcome (beat, miss, growth, decline). "Reports Q2 results" alone is neutral.
- Opinions and forecasts count when they give a clear direction. Opinions with no clear direction, general advice and questions are neutral.
- An executive leaving or joining is neutral unless the headline says it is good or bad for the company.
- Something that only may or can happen, with no stated effect on price or earnings, is neutral.
- A headline about several companies: label it for the main company (usually the first named or the subject).
- A headline about a market, index, commodity or currency: label the stated direction ("stocks rise" is positive, "gold declines" is negative). Mixed moves with no overall direction are neutral.

Use only what the headline says. Do not use outside knowledge of the company or of later events. If the direction is unclear, choose neutral.

## Examples

| Headline | Label |
|---|---|
| Microsoft Announces $30 Billion Investment in U.K. Supercomputing Facility | positive |
| Qualcomm to Supply Data Center CPUs to Meta | positive |
| Apple and Broadcom Announce $30 Billion Multi-Year U.S. Chip Supply Agreement | positive |
| UBS Adjusts Intel Price Target to $112 From $121 | negative |
| Mastercard Joins Consortium to Support Open USD Stablecoin | neutral |
| Amazon Joins RAISE US Workforce Development Coalition | neutral |
| JPMorgan Chase Increases Stake in Irish Residential Properties REIT | neutral |
| AMD Reports Financial Results for Second Quarter 2026 | neutral |
| Citigroup Adjusts Nike Price Target to $39 | neutral |
