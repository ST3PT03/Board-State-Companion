/// Visual finish and holographic foil skins for MTG token cards.
enum CardFinish {
  matte('Matte Tabletop', 'Clean high-contrast tournament finish', false),
  prismaticFoil('Prismatic Foil', 'Holographic rainbow shimmer sweep', true),
  gildedGold('BSB Gilded Gold', 'Signature metallic gold foil flare', true);

  const CardFinish(this.label, this.description, this.isSupporterOnly);

  final String label;
  final String description;
  final bool isSupporterOnly;

  static CardFinish fromName(String? name) {
    if (name == null) return CardFinish.matte;
    return CardFinish.values.firstWhere(
      (f) => f.name.toLowerCase() == name.toLowerCase(),
      orElse: () => CardFinish.matte,
    );
  }
}
