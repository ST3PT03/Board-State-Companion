/// Centralized feature packaging & release flags for Board State Companion.
///
/// Features planned for staged post-launch updates (such as custom Deck Preset Saving
/// and Holographic/Foil card cosmetics) are staged and cleanly toggled here.
///
/// Release 1 (Current): 100% Free Core Tabletop Battlefield Companion (Donation-only).
/// Update 1 (Staged): Custom Deck Token Preset Libraries ([enableDeckSaving]).
/// Update 2 (Staged): Animated Holographic Foil & Gilded Gold Card Finishes ([enableHoloCosmetics]).
/// Update 3 (Staged): Stack Management Visualizer & Trigger Doublers ([enableStackManagement]).
class AppFeatures {
  const AppFeatures._();

  /// Feature Update: Custom Deck Token Preset Saving & Management.
  static bool enableDeckSaving = true;

  /// Feature Update: Animated Prismatic Holographic Foil & Gilded Gold Card Finishes.
  static bool enableHoloCosmetics = false;

  /// Feature Update: Stack Management Visualizer, Trigger Doublers & Ulalek Copier.
  static bool enableStackManagement = false;

  /// Collapsible Commander Life, Poison, and Tax Mini-HUD.
  /// Set to `true` to test and evaluate now; can easily be staged for later updates.
  static bool enableMiniHud = true;

  /// Token Multipliers & Doubler Enhancers (Doubling Season, Parallel Lives, etc.).
  static bool enableTokenEnhancers = true;

  /// Pro Unlock / Supporter Paywall (unlimited Deck Token Configs + all paywalled features).
  static bool enableSupporterTipJar = true;
}
