---
name: card-foil-and-motion
description: Visual fidelity, blend-mode, and performance rules for holographic card foils, metallic rims, and animated token effects in Board State Companion.
---

# Card Foil & Motion Standards

## 1. Blend Modes & Exposure Discipline (Never Wash Out Artwork)
- **Never** stack high-alpha `BlendMode.screen` (`> 0.35`) with `BlendMode.plus` white layers over card artwork. Additive `plus` + high-alpha `screen` clips midtones to >100% white, washing out Scryfall artwork and reducing white text/badge contrast.
- **Use `BlendMode.softLight` for ambient sheen** (`alpha <= 0.05`) so dark ink and shadows stay deep while highlights gain subtle iridescence.
- **Use `BlendMode.overlay` for the moving foil band** (`alpha <= 0.24`, peak center `<= 0.26`) so colors tint metallically without blowing out highlights.
- **Use `BlendMode.softLight` for specular micro-glints** (`alpha <= 0.22`) instead of `BlendMode.plus`.

## 2. Sweep Timing & Geometry
- Keep continuous foil cycles calm and tabletop-friendly (`4.5s–5.5s` with `Curves.easeInOutSine` and `repeat(reverse: true)`).
- Angle specular glints parallel to the diagonal foil sweep (`~-15°` to `115°` across the card) rather than vertical strips.
- Keep etched rim highlights crisp and understated (`strokeWidth: 1.2`, peak white alpha `<= 0.38`).

## 3. Animation Isolation & Lifecycle
- Always wrap animated card overlays inside a `RepaintBoundary` (provided by `TokenStackCard`) and `IgnorePointer` so touch hit-testing and sibling card repaints remain unaffected.
- Dispose every `AnimationController` cleanly in `State.dispose()`.
