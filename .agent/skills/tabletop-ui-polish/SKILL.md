---
name: tabletop-ui-polish
description: Lotus-inspired tabletop UI, gesture ergonomics, and Flutter rendering performance standards for Board State Companion. Use when editing token cards, battlefield layouts, splash/settings screens, or image caching.
---

# Tabletop UI & Performance Standards

## 1. Lotus-Grade Readability & Polish
- **Cross-table legibility**: Use `FontFeature.tabularFigures()` on all counts, power/toughness shields, and life totals so numbers never jitter as values change.
- **Transient delta feedback**: When token counts or `+1/+1` counters change rapidly, show a temporary floating delta badge (`+5`, `-2`, `+2/+2`) for ~1.5 seconds so players never lose track mid-turn.
- **Distraction-free tabletop mode**: Support collapsing chrome (`AppBar`, tabs, voice bar) into a minimal floating control pill so tokens fill ~95% of the display.
- **Concentric visual alignment**: Radial glows behind circular emblems (e.g. `SplashScreen`) must be anchored inside a `Stack(alignment: Alignment.center)` directly behind the emblem so they stay centered across every phone, foldable, and desktop aspect ratio.

## 2. Flutter Rendering & Image Performance
- Wrap individual token cards (`TokenStackCard`) in `RepaintBoundary` so card animations, foil sweeps, and delta popups do not repaint sibling cards.
- Decode token artwork at bounded resolution (`cacheWidth: 640`, `gaplessPlayback: true`).
- Serve offline-cached art bytes synchronously via `Image.memory` (`ScryfallArtService.peekCachedBytes`) before falling back to `Image.network`.

## 3. Zero-Overflow Narrow-Screen Layout (`320×568` Minimum)
- Wrap dense `Row`s inside `FittedBox(fit: BoxFit.scaleDown)` or use `Expanded`/`Flexible` on text and `Wrap` for multi-control steppers.
- Keep card interiors vertically safe via `LayoutBuilder` + `SingleChildScrollView` + `ConstrainedBox(minHeight: innerMaxHeight)` so overloaded cards never trigger `RenderFlex` overflow errors.

## 4. Non-Conflicting Tabletop Gestures
- **Tap** / **Double-tap card center**: Toggle tapped state of the stack.
- **Long-press `×Count` badge**: Quick quantity adjustment (`+5`, `+10`, `×2`, `-5`, custom).
- **Long-press card**: Card cosmetics / finish selector.
- **Long-press battlefield background**: Untap all creatures (keeps utility artifacts tapped).
- **Explicit Reorder toggle**: Drag-to-reorder stacks only when Reorder mode is active, preventing collisions with directional swipes.
- **Directional swipes on battlefield** (velocity ≥ `420` px/s):
  - Right → Token Enhancers & P/T Multipliers
  - Left → Create Token
  - Down → Combat Damage Breakdown
  - Up → Toggle Distraction-Free Tabletop Mode
