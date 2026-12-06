# The settings of a field of a template, as the template editor asks them (third piece of the editor, see CLAUDE.md):
# for each setting, the kind of input it takes, and for a closed list its values. Which settings a field has is said by
# its type (FieldTypes::Base#parameters); a setting that names another field (based_on, level_from...) is a choice
# among the fields of the type its type expects (FieldTypes::Base#references). The form of the editor draws each
# setting by its kind (SheetTemplates::FieldFormHelper), SheetTemplates::FieldUpdater turns what was typed into the
# value of the JSON, and SheetTemplateValidator refuses a value out of its closed list
module FieldParameters
  KINDS = {
    "label" => :text, "abbreviation" => :text, "help" => :long_text, "section" => :section,
    "required" => :boolean, "visible_to_others" => :boolean, "summary_only" => :boolean, "internal" => :boolean,
    "short" => :boolean, "receives_damage" => :boolean,
    # What a list of damage types says of a creature: immune, resistant or vulnerable (DamageDefenses)
    "damage_defense" => :choice,
    # The damage types a line of attack may deal, and their names (FieldTypes::Attacks)
    "damage_types" => :fixed, "damage_type_labels" => :fixed,
    # A long text shown on the summary of the creation and in « Détails » of the game room (FieldTypes::Text)
    "in_summary" => :boolean,
    # Shown beside the name of an NPC in the list of the table (its challenge, its armour class, its hit points)
    "listed" => :boolean,
    # A list beside the search of the window of a catalog (the level and the school of a spell, the type of a creature)
    "filter" => :boolean,
    "browse" => :boolean,
    # A number the game master adjusts in play, from the quick sheet of the character (the bonus to the armour class)
    "game_master_adjusts" => :boolean,
    # A coin of the money of the character (the gold pieces): shown in its inventory, added or taken out by its player,
    # given by the game master
    "currency" => :boolean,
    # The metal of a coin, its colour in the purse (CharacterMoney::METALS)
    "coin_metal" => :choice,
    # Where the field shows in the game room (GameRoomPlaces: the gold box, the line under the name, « Ma fiche »...)
    "game_room" => :lines,
    # A bonus whose passive score the quick sheet of the game master shows (10 + the bonus: the passive perception)
    "passive_base" => :integer,
    # A field is asked at creation unless it says false: the box is ticked by default
    "at_creation" => :asked_at_creation,
    "min" => :integer, "max" => :integer, "count" => :integer, "total" => :integer, "max_per_ability" => :integer,
    "step" => :decimal,
    # The level from which a list is asked (the subclass, from level 3)
    "from_level" => :integer,
    "options" => :lines, "granted" => :lines, "labels" => :lines,
    # What a number counts, written in its field in a plain form (kg, po)
    "unit" => :text,
    "column" => :choice, "from_table" => :choice, "on_rest" => :choice, "modifier" => :choice, "rule" => :choice,
    # Set once and for all: the key names the field everywhere (forms, sheets saved), the type its whole behavior;
    # the effects and the descriptions of the options will have their own editor
    "key" => :fixed, "type" => :fixed, "effects" => :fixed, "descriptions" => :fixed,
    # The options of a list for each option of the list it depends on (the subclasses of each class)
    "options_by" => :fixed,
    # An emblem for each option of a list, among the icons of the app (OptionIcons): the list is drawn as cards
    "icons" => :fixed,
    # How the cards of a list with icons are drawn: tall, as the cards of a deck (the class), with a tagline for each
    # option (a few words under its name)
    "cards" => :choice, "taglines" => :fixed,
    # The options of a list drawn as a table of two axes (the alignment), with their meanings (FieldTypes::Choice)
    "grid" => :fixed,
    # Shown only for some values of a list of the same part: { "field" => "category", "values" => [...] } (the damage
    # of an item for a weapon only, in the window of a catalog entry)
    "shown_with" => :fixed,
    # Other bounds of a number for some values of lists of the sheet (the height of each species)
    "bounds_by" => :fixed
  }.freeze

  # What the game master tunes on a template duplicated from a working one (decision: the window of a field asks only
  # these): its help, its abbreviation and its numbers (bounds, step, options of a list, how many to pick, the points
  # of a bonus). Not its label (decision: the label of a field of a working template stays; it is chosen when a field
  # is added, or in the editor from scratch). The others build the sheet (section, column, asked at creation,
  # internal, shown on the summary only, the rule of a value and the fields it reads...): changed on a duplicated
  # template they would break its creation, they belong to the editor from scratch (later)
  TUNED = %w[help abbreviation unit min max step options count granted total max_per_ability].freeze
  # Tuned only where the field already has one: an abbreviation names an ability (FOR), a step a speed in half metres,
  # a unit what a number counts (kg)
  SHOWN_WHEN_SET = %w[abbreviation step unit].freeze

  # Whether the game master tunes this setting of this field on a duplicated template
  def self.tuned?(parameter, field)
    return false unless TUNED.include?(parameter)

    SHOWN_WHEN_SET.exclude?(parameter) || field.key?(parameter)
  end

  # The values of each closed list, read when asked (the rules come from their registries). column: aside, the right
  # column of its section. from_table: the value the table gives (its starting level). on_rest: what a rest does
  # (back to its maximum, or switched off)
  CHOICES = {
    "column" => -> { %w[aside] }, "from_table" => -> { %w[starting_level] },
    "on_rest" => -> { %w[reset_to_max turn_off] }, "cards" => -> { %w[tall] },
    "modifier" => -> { ModifierRules.keys }, "rule" => -> { ComputedRules.keys },
    "game_room" => -> { GameRoomPlaces::ALL }, "damage_defense" => -> { DamageDefenses::KINDS },
    "coin_metal" => -> { CharacterMoney::METALS }
  }.freeze

  # The kind of input of a setting of that type: a setting that names another field is a reference
  def self.kind(parameter, type)
    return :reference if type.references.key?(parameter)

    KINDS.fetch(parameter, :fixed)
  end

  def self.choices(parameter)
    CHOICES.fetch(parameter, -> { [] }).call
  end

  # What a value of each kind looks like in the JSON (a choice or a reference is checked against its list elsewhere)
  VALUE_CHECKS = {
    text: ->(value) { value.is_a?(String) }, long_text: ->(value) { value.is_a?(String) },
    section: ->(value) { value.is_a?(String) }, choice: ->(value) { value.is_a?(String) },
    reference: ->(value) { value.is_a?(String) },
    boolean: ->(value) { [true, false].include?(value) },
    asked_at_creation: ->(value) { [true, false].include?(value) },
    integer: ->(value) { value.is_a?(Integer) }, decimal: ->(value) { value.is_a?(Numeric) && value.positive? },
    lines: ->(value) { value.is_a?(Array) && value.all?(String) }
  }.freeze

  # Whether a value fits the kind of its setting (a fixed setting is checked by its own rules)
  def self.valid_value?(kind, value)
    VALUE_CHECKS.fetch(kind, ->(_value) { true }).call(value)
  end
end
