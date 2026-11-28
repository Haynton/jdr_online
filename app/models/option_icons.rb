# The icons an option of a list may show on its card (a list declares them: icons, { option => key }): the emblems of
# the classes, of the backgrounds, of the species, and of the feats (character_fields.feats, icon). Chosen among the
# icons of the app (shared/icons, Lucide) or the runes drawn for us (character_sheets/runes: classes, backgrounds,
# species), by a key the template writes; the page draws the partial of the key (CharacterSheets::OptionCardsHelper). A
# new icon: its partial, its line
module OptionIcons
  PARTIALS = {
    "axe" => "shared/icons/axe", "book_open" => "shared/icons/book_open", "castle" => "shared/icons/castle",
    "church" => "shared/icons/church", "cog" => "shared/icons/cog", "crown" => "shared/icons/crown",
    "dices" => "shared/icons/dices", "eye" => "shared/icons/eye", "flame" => "shared/icons/flame",
    "footprints" => "shared/icons/footprints", "ghost" => "shared/icons/ghost", "hand" => "shared/icons/hand",
    "leaf" => "shared/icons/leaf", "moon" => "shared/icons/moon", "moon_star" => "shared/icons/moon_star",
    "mountain" => "shared/icons/mountain", "pickaxe" => "shared/icons/pickaxe",
    "scroll_text" => "shared/icons/scroll_text", "shield" => "shared/icons/shield", "skull" => "shared/icons/skull",
    "sparkles" => "shared/icons/sparkles", "sun" => "shared/icons/sun", "swords" => "shared/icons/swords",
    "target" => "shared/icons/target",
    "trending_up" => "shared/icons/trending_up",
    "user_round" => "shared/icons/user_round", "venetian_mask" => "shared/icons/venetian_mask",
    "wand_sparkles" => "shared/icons/wand_sparkles", "wind" => "shared/icons/wind",
    # The runes of the classes, drawn for us (decision of 28 November, the class cards in Art Deco): lines of one width
    "rune_barbarian" => "character_sheets/runes/barbarian", "rune_bard" => "character_sheets/runes/bard",
    "rune_cleric" => "character_sheets/runes/cleric", "rune_druid" => "character_sheets/runes/druid",
    "rune_fighter" => "character_sheets/runes/fighter", "rune_monk" => "character_sheets/runes/monk",
    "rune_paladin" => "character_sheets/runes/paladin", "rune_ranger" => "character_sheets/runes/ranger",
    "rune_rogue" => "character_sheets/runes/rogue", "rune_sorcerer" => "character_sheets/runes/sorcerer",
    "rune_warlock" => "character_sheets/runes/warlock", "rune_wizard" => "character_sheets/runes/wizard",
    # The runes of the backgrounds and the species, in the same hand (decision of 28 November: their cards as tall as
    # those of the classes)
    "rune_acolyte" => "character_sheets/runes/acolyte", "rune_criminal" => "character_sheets/runes/criminal",
    "rune_sage" => "character_sheets/runes/sage", "rune_soldier" => "character_sheets/runes/soldier",
    "rune_dragonborn" => "character_sheets/runes/dragonborn", "rune_elf" => "character_sheets/runes/elf",
    "rune_gnome" => "character_sheets/runes/gnome", "rune_goliath" => "character_sheets/runes/goliath",
    "rune_halfling" => "character_sheets/runes/halfling", "rune_human" => "character_sheets/runes/human",
    "rune_dwarf" => "character_sheets/runes/dwarf", "rune_orc" => "character_sheets/runes/orc",
    "rune_tiefling" => "character_sheets/runes/tiefling"
  }.freeze

  def self.keys
    PARTIALS.keys
  end

  def self.partial(key)
    PARTIALS[key]
  end
end
