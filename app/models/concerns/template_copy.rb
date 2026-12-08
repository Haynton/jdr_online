# What a game table reads in the frozen copy of its template (template_snapshot): the fields of a player character,
# the steps of the creation of a character, its groups of spells, its levels. Empty without a template. The fields of
# an NPC and of a catalog entry are read in the template itself (decision of 24 November: they follow their template,
# like its catalog; the rules of the players stay in the copy), the copy only once that template is deleted
module TemplateCopy
  extend ActiveSupport::Concern

  # The ways to play a rule of the game room (declared_rule_methods): how the characters gain their levels
  ROOM_RULE_METHODS = %w[progression_methods].freeze

  # The entries of one kind of its catalog (Catalogs::TableCatalog) by key, read once for this object: the feats and
  # the starting equipment ask for them again and again while a page of the creation is drawn (the level feats of a
  # fighter of level 20 read the 260 features 133 times, 0.6 s)
  def catalog_entries_by_key(kind)
    @catalog_entries_by_key ||= {}
    @catalog_entries_by_key[kind] ||= Catalogs::TableCatalog.new(self).entries(kind).index_by(&:key)
  end

  # The fields of a player character sheet, from the template copied into the table (none without a template)
  def character_sheet_fields
    template_snapshot.to_h.dig("character_fields", "fields") || []
  end

  # The fields of an NPC or a monster of the table, in its template as it is now
  def npc_sheet_fields
    current_template_fields("npc_fields")
  end

  # The fields of a part of the template (npc_fields, spell_fields...) as it is now, or in the copy once the template
  # is deleted
  def current_template_fields(column)
    fields = sheet_template&.public_send(column).to_h["fields"]
    fields || template_snapshot.to_h.dig(column, "fields") || []
  end

  # The steps declared by the template to make a character (CharacterCreationSteps), none for a single page
  def character_creation_steps
    template_snapshot.to_h.dig("character_fields", "creation_steps") || []
  end

  # The groups of spells a character chooses from (character_fields.spell_groups: cantrips, prepared spells),
  # declared once by the template; the tables of each class say how many (CharacterSheets::SpellChoices)
  def spell_groups
    template_snapshot.to_h.dig("character_fields", "spell_groups") || []
  end

  # The spell slots of a character, declared once by the template (character_fields.spell_slots: label, help, the
  # table of each class that counts them; CharacterSheets::SpellSlots), nil without them
  def spell_slots
    template_snapshot.to_h.dig("character_fields", "spell_slots")
  end

  # The death saving throws of a player's character (character_fields.death_saves, CharacterDeathSaves), nil for a
  # template without: in its copy, like the fields of the sheet they fill
  def death_saves
    template_snapshot.to_h.dig("character_fields", "death_saves")
  end

  # The fighting styles a class may offer (character_fields.fighting_styles, CharacterSheets::WeaponMasteries), [] for
  # a template without: in its copy, like the class that offers them
  def fighting_styles
    template_snapshot.to_h.dig("character_fields", "fighting_styles") || []
  end

  # The feats of the game (character_fields.feats, CharacterSheets::Feats) and the labels of their categories, in its
  # copy; [] and {} for a template without
  def feats
    template_snapshot.to_h.dig("character_fields", "feats") || []
  end

  def feat_categories
    template_snapshot.to_h.dig("character_fields", "feat_categories") || {}
  end

  # The groups of choices classes give (character_fields.class_choices: invocations, metamagic...,
  # CharacterSheets::ClassChoices), [] for a template without: in its copy, like the classes that give them
  def class_choices
    template_snapshot.to_h.dig("character_fields", "class_choices") || []
  end

  # How the weapons of a character attack (character_fields.weapon_attacks, CharacterSheets::WeaponAttacks), nil for a
  # template without: in its copy, like the fields of the sheet they read
  def weapon_attacks
    template_snapshot.to_h.dig("character_fields", "weapon_attacks")
  end

  # How the attack of a weapon given to a creature is worked out (character_fields.creature_weapon_attacks,
  # CharacterSheets::CreatureWeaponAttack), read in the template as it is now like the NPC sheet; nil when the template
  # does not say it (no weapon of the game to give as an attack)
  def creature_weapon_attacks = declared_in_template("creature_weapon_attacks")

  # The conditions of the game (character_fields.conditions: key, label, description, levels), for the characters of
  # the players and the NPCs alike. Read in the template as it is now, like the NPC sheet (decision: a table already
  # made gets them at once), in the copy once the template is deleted; none for a template that has no conditions
  def conditions
    declared_in_template("conditions") || []
  end

  # The events a game master puts on a map of the table (character_fields.map_events: the traps of the game, decision
  # of 29 November), read in the template as it is now like the conditions
  def map_events
    declared_in_template("map_events") || []
  end

  # What is paid without being carried (character_fields.price_lists: the inn, a lifestyle, a hireling...), shown to the
  # game master in the game room; read in the template as it is now like the conditions
  def price_lists
    declared_in_template("price_lists") || []
  end

  # Short rules the game master reads in the game room (character_fields.rule_sheets: travel, environment, traps...),
  # read in the template as it is now like the conditions
  def rule_sheets
    declared_in_template("rule_sheets") || []
  end

  # The budget of a combat encounter (character_fields.encounters: the experience points of a creature by its
  # challenge rating, the budget of each difficulty by level), read in the template as it is now like the conditions;
  # nil without it
  def encounters
    declared_in_template("encounters")
  end

  # How many magic items a character may be attuned to at a time (character_fields.attunement: limit, Attunable), read
  # in the template as it is now like the conditions; nil for no limit
  def attunement_limit
    attunement_declaration["limit"]
  end

  # The value of an item that holds its curse (character_fields.attunement: curse_from, Cursable); nil without curses
  def curse_field
    attunement_declaration["curse_from"]
  end

  # What a sentient magic item has (character_fields.sentient_items: its abilities, the tables of its traits), read in
  # the template as it is now like the conditions; nil without it
  def sentient_items
    declared_in_template("sentient_items")
  end

  # How the template lets a character take levels in other classes (character_fields.multiclassing: the class list,
  # class_from; the label and help of the setting of the table), read in the template as it is now like the conditions;
  # nil without it. Each class says what it asks and gives in its effect multiclass (ChoiceEffects::Multiclass)
  def multiclassing_rule = declared_in_template("multiclassing")

  # How much a character carries and what is too much (character_fields.encumbrance: its Strength, its size, the weight
  # of the items, the speed when it carries too much; the label and help of the setting of the table), read in the
  # template as it is now like the conditions; nil without it
  def encumbrance_rule = declared_in_template("encumbrance")

  # The ways a template offers to play a rule of the table (TableRules), by their list in character_fields. Those of
  # the game room (ROOM_RULE_METHODS) are read in the template as it is now like the conditions: a table already made
  # has them at once. The others shape the making of a character, read in the copy of the table
  def declared_rule_methods(key)
    declared = sheet_template&.character_fields.to_h[key] if ROOM_RULE_METHODS.include?(key)
    (declared || template_snapshot.to_h.dig("character_fields", key)).to_a
  end

  # The length of a cell of the maps and its unit (character_fields.grid: { "cell_length" => 1.5, "unit" => "m" }),
  # read in the template as it is now like the conditions; {} when it says nothing
  def grid
    declared_in_template("grid").to_h
  end

  # The dice of the game room (character_fields.dice_rolls: its modes, the die they apply to, its initiative), read in
  # the template as it is now like the conditions; none for a template that does not declare them
  def dice_rolls = declared_in_template("dice_rolls") || {}

  # What a fighter may do on its turn besides moving (character_fields.turn_actions: « Action », « Réaction »...), read
  # in the template as it is now like the dice; none for a template that does not declare them
  def turn_actions = declared_in_template("turn_actions").to_a

  # The stances a player's character may take (character_fields.stances: the rage, CharacterStances), read in the
  # template as it is now like the turn actions
  def stances = declared_in_template("stances").to_a

  # The general actions of the window « Actions » (character_fields.general_actions) and the improvised one; the
  # reaction a player describes, in the window « Réaction »
  def general_actions = declared_in_template("general_actions").to_a
  def improvised_action = declared_in_template("improvised_action")
  def improvised_reaction = declared_in_template("improvised_reaction")

  # What the window « Objets » of the card of the turn spends to use an item or swap a weapon (ItemUses)
  def item_uses = ItemUses.new(declared_in_template("item_uses"))

  # What the window « Sorts » of the card of the turn spends to cast a spell (SpellCasting)
  def spell_casting = SpellCasting.new(declared_in_template("spell_casting"))

  # How a weapon attack plays in the game room (character_fields.weapon_attacks: turn_action, long_range_mode,
  # critical_hit, critical_miss; TurnAttacks::WeaponAttack), read in the template as it is now like the dice. The bonus
  # and the damage of the attacks stay worked out from the copy of the table (weapon_attacks)
  def weapon_attack_rules = declared_in_template("weapon_attacks").to_h

  # The rests of the game room (« Repos court », « Repos long » of the quick sheet) only when the template declares
  # how its characters rest (rest_rules): « Plateau libre » declares none. Read like its NPC fields
  def takes_rests?
    rest_rules = sheet_template ? sheet_template.rest_rules : template_snapshot.to_h["rest_rules"]
    rest_rules.present?
  end

  # The levels of the template copied into the table, with the experience and the proficiency bonus of each
  def level_thresholds
    template_snapshot.to_h["level_thresholds"] || []
  end

  private

  # A declaration of character_fields, read in the template as it is now (decision: a table already made gets it at
  # once), in the copy of the table once the template is deleted; nil when neither has it
  def declared_in_template(key)
    sheet_template&.character_fields.to_h[key] || template_snapshot.to_h.dig("character_fields", key)
  end

  def attunement_declaration
    declared_in_template("attunement").to_h
  end
end
