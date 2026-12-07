# Agent Workflow Rules

## Context
- Read `PRD.md` first (scope, fixed decisions, API contract, definition of done), then `PLAN.md`, `ARCHITECTURE.md`, `ERD.md` as referenced. Schedule: `TIMELINE.md`.

## Code style
- Keep code simple and readable. Prefer plain loops and clear variable names over clever one-liners or nested comprehensions.
- Don't add comments by default. Only comment when the "why" isn't obvious from the code itself.
- Prefered snake_case for variable naming

## Docker
- Dockerfile selalu pakai multistage build: stage `builder` memasang dependency (`pip install --prefix=/install`), stage akhir hanya menyalin hasilnya dan kode aplikasi.

## Skills
- If the `ponytail` skill is available, use it for backend/programming tasks, except for styling. 
- Always use the `security-audit` skill when ever a feature is made based on the PLAN.md. Such as an big/complex endpoint, auth, and any code that takes confidential data.
- If the user asks the coding agent to automatically commit, please re-confirm to select branch and make sure the agent does not put their name into the commit log as a co-author

## Memory log
- At the end of every task, append an entry to `MEMORY.md` in the
  project root:
  - Date
  - What was done (1–3 bullets)
  - Files changed
  - Open issues / next steps
- This lets the next session pick up without re-reading everything.

## Browser tasks
- For repetitive, predictable browser tasks (scraping, filling the
  same form), write a Python script (Playwright) instead of clicking
  step by step — it uses fewer tokens and can be re-run.
- For exploratory tasks or pages that need my logged-in session,
  ask me first.