module CharacterSheets
  # How many attacks the action « Attaquer » of a player's character makes (ChoiceEffects::AttacksPerAction): the most
  # of its classes, each at its own level (SRD 5.2.1: Extra Attacks of two classes do not add up), 1 without any
  class AttacksPerAction
    KEY = ChoiceEffects::AttacksPerAction::KEY

    def initialize(character)
      @character = character
    end

    def count
      counts = class_tables.map { |table, level| table[level.to_i.clamp(1, table.size) - 1] }
      [*counts, 1].max
    end

    private

    # [table, level] of each class that has one; in a template without multiclassing, the class of the weapons
    # (weapon_attacks.training_from) at the level of the character
    def class_tables
      entries = @character.class_levels.entries
      return entries.filter_map { |entry| [entry.effects[KEY], entry.level] if entry.effects[KEY] } if entries.any?

      table = class_effects[KEY]
      table ? [[table, @character.current_level]] : []
    end

    def class_effects
      class_from = @character.game_table.weapon_attack_rules["training_from"]
      return {} if class_from.blank?

      SheetReader.new(fields: @character.sheet_fields, sheet: @character.sheet, level_thresholds: [], modifiers: {})
                 .class_effects(class_from)
    end
  end
end
