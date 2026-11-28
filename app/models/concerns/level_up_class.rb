# The class a level gained is taken in (multiclassing, decision of 28 November, SRD 5.2.1): the first class of the
# character unless the player picks another (LevelUp#class_option), and the character as it will be, its classes and
# its level in each (CharacterSheets::ClassLevels): what the level asks is read in that class, at its level in it.
# Part of LevelUpChoices
module LevelUpClass
  extend ActiveSupport::Concern

  # The class it takes this level in: its first one unless the player picks another (multiclassing)
  def chosen_class
    class_option.presence || character.class_levels.first_option
  end

  # Whether this level is taken in another class than its first one
  def other_class?
    future_class_levels.first_option.present? && chosen_class != future_class_levels.first_option
  end

  # Its level in that class once this level is taken
  def class_level
    future_class_levels.first_option ? future_class_levels.level_of(chosen_class) : level
  end

  # The level a feature of an option is reached at by this level: its level in the class for the class list and the
  # lists that depend on it, the level of the character for the others
  def feature_level_for(field)
    future_class_levels.level_for(field) == level ? level : class_level
  end

  # The class list (character_fields.multiclassing: class_from), nil without multiclassing
  def class_list_field
    future_class_levels.class_field
  end

  # The skills a class it takes for the first time gives (ChoiceEffects::Multiclass: skill_choices), 0 otherwise
  def multiclass_skill_count
    return 0 unless other_class? && class_level == 1

    multiclass_effect.dig("skill_choices", "count").to_i
  end

  # The skills it may pick: those the class offers (from_class), or any it may be proficient in, not proficient yet
  def multiclass_skill_candidates
    keys = if multiclass_effect.dig("skill_choices", "from_class")
             class_effects.dig("skill_choices", "from").to_a
           else
             character.skill_choices.skill_keys
           end
    character.sheet_fields.select do |field|
      keys.include?(field["key"]) && !FieldTypes::Bonus.proficient?(character.sheet[field["key"]])
    end
  end

  # The classes taken at each level once this one is (an entry only for a level taken in another class)
  def future_multiclass_levels
    levels = character.multiclass_levels.to_h.except(level.to_s)
    first = character.class_levels.first_option
    first.nil? || chosen_class.blank? || chosen_class == first ? levels : levels.merge(level.to_s => chosen_class)
  end

  # The subclasses picked for its other classes once this level is taken
  def future_multiclass_subclasses(for_subclass = subclass)
    subclasses = character.multiclass_subclasses.to_h
    return subclasses unless other_class? && subclass_field && for_subclass.present?

    subclasses.merge(chosen_class => for_subclass)
  end

  private

  # Its subclass is still to pick: for its first class on the sheet, for another one in multiclass_subclasses
  def subclass_still_empty?(field)
    return character.sheet[field["key"]].blank? unless other_class?

    field["options_from"] == class_list_field&.dig("key") && character.multiclass_subclasses.to_h[chosen_class].blank?
  end

  # The sheet a subclass is asked on: at its level in its first class, or as if the class it takes were its own
  def sheet_of_chosen_class
    return sheet_at_class_level unless other_class?

    level = level_field ? { level_field["key"] => class_level } : {}
    sheet_at_level.merge(class_list_field["key"] => chosen_class, **level)
  end

  def future_class_levels
    @future_class_levels ||= CharacterSheets::ClassLevels.new(
      fields: character.sheet_fields, sheet: sheet_at_level, total_level: level,
      multiclass: { levels: future_multiclass_levels, subclasses: character.multiclass_subclasses },
      class_list_key: game_table.multiclassing_rule&.dig("class_from")
    )
  end

  def multiclass_effect
    class_effects[ChoiceEffects::Multiclass::KEY].to_h
  end

  # The sheet at its level in its first class: what depends on that class (its subclass) is asked at that level
  def sheet_at_class_level
    return sheet_at_level unless level_field && future_class_levels.first_option

    sheet_at_level.merge(level_field["key"] => future_class_levels.first_class_level)
  end
end
