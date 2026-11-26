# 0003 — Typeface for app and landing page

- **Status:** Proposed — needs Ayman's decision (can wait until the redesign phase)
- **Date:** 2026-11-26
- **Discipline:** 🎨 Design

## Context
The reference app uses a custom geometric grotesk, which gives it much of its character. The current Sketch Text Styles use SF Pro as a placeholder. The same choice also sets the landing page's identity.

## Options
1. **SF Pro only.**
   - ➕ Free; Dynamic Type and accessibility built in; monospaced digits for timers; no licensing.
   - ➖ Looks like every other iOS app. On the web, SF Pro may only be used to build Apple-platform UIs, so the landing page would need a different font anyway.
2. **A licensed or open display face for headlines and numbers, with SF Pro for body text.**
   - ➕ Gives a distinct brand; one family works on both the app and the web.
   - ➖ Needs a license that covers app embedding and web use. Custom fonts need extra work to support Dynamic Type (`Font.custom(_:size:relativeTo:)`).
3. **An open-source family everywhere** (for example an OFL-licensed grotesk).
   - ➕ Free, consistent across app and web.
   - ➖ Less "native" feel; body text is less polished than SF at small sizes.

## Recommendation
Start with Option 1 for the clone phase, and decide between Options 2 and 3 during the redesign. Treat it as a branding decision, not an engineering one.

## Decision
_(Pending — Ayman)_
