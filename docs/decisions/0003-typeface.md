# 0003 — Typeface for app and landing page

- **Status:** Accepted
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

## Decision (2026-12-25)
**Option 3, with [Outfit](https://github.com/Outfitio/Outfit-Fonts)**, for every text in the app, the Live Activity and later the landing page.

24 free fonts were compared on our own texts (`design/font-lab/screens.html`). What decided it:

- **Shapes:** a one-storey a, a t without a curl, a joined tt and a 1 with a foot, all like the reference.
- **Even digits:** every digit can be equally wide, so number wheels and timers don't jitter. Urbanist and Lexend, which look similar, failed this in the versions Google serves.
- **License:** SIL Open Font License. It may be shipped, sold with the app and kept in a public repository. Its text ships next to the font (`Outfit-OFL.txt`). Satoshi was left out because its license reportedly doesn't allow hosting the files.

## Consequences
- ➕ 111 KB for every weight: it's a variable font.
- ➕ All text gets its font in one place, `Theme.font`. Dynamic Type still works, because `textStyle` scales the size.
- ➖ The file is in two targets and in both `Info.plist` files. Without that, iOS silently shows another font.
- ➖ iOS's own parts (the clock, menus, permission alerts) stay in San Francisco. So do letters Outfit doesn't have, such as Arabic.
- ➖ It sits a bit lower in its line than San Francisco. Big numbers need `centersCapitals`.
