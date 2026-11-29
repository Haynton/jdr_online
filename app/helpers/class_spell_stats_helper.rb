# The spells of each class of a character that multiclasses, in the panel « Sorts » of the game room
# (game_rooms/_class_spell_stats) and the tabs of « Changer mes sorts » (game_tables/spell_choices/_class_tabs)
module ClassSpellStatsHelper
  # The save DC and the spell attack of each class that casts spells, once two of them do (multiclassing, SRD 5.2.1:
  # each spell is cast with the ability of its class): [class, DC, attack], in the words of the template (the labels
  # of the fields of the rules spell_save_dc and spell_attack_bonus)
  def class_spell_stats(character)
    classes = character.spell_choices_by_class
    attack_field = character.sheet_fields.find { |field| field["rule"] == ComputedRules::SpellAttackBonus::KEY }
    return [] if classes.size < 2 || attack_field.nil?

    computed = character.computed_sheet_values
    proficiency = computed[:values].to_h[attack_field["proficiency"]].to_i
    classes.filter_map do |choices|
      modifier = computed[:modifiers].to_h[choices.ability]
      [class_name_of(character, choices.class_option), 8 + modifier + proficiency, modifier + proficiency] if modifier
    end
  end

  def class_spell_stat_labels(character)
    [ComputedRules::SpellSaveDc::KEY, ComputedRules::SpellAttackBonus::KEY].map do |rule|
      character.sheet_fields.find { |field| field["rule"] == rule }&.dig("label")
    end
  end

  # The name of a class in the words of the template (its label when the list names its options)
  def class_name_of(character, option)
    field = character.class_levels.class_field
    field ? FieldTypes.of(field).summary_text(option, field) : option
  end
end
