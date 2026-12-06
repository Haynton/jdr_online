# The window of the level gained in the game room (LevelUp, game_tables/level_ups/new)
module LevelUpsHelper
  # A choice drawn like the theme selector (field background, the one picked a surface pill in bold), on a real radio
  # button hidden under its label
  CHOICE_CLASSES = %w[
    inline-flex h-8 min-w-11 cursor-pointer items-center justify-center rounded-md px-3 text-sm text-ink
    transition-colors hover:bg-surface/60 has-checked:bg-surface has-checked:font-semibold has-checked:shadow-sm
    has-focus-visible:outline-2 has-focus-visible:outline-offset-2 has-focus-visible:outline-focus-ring
  ].join(" ").freeze
  SECTION_TITLE_CLASSES = "text-xs font-semibold tracking-wider text-brass uppercase".freeze
  # A class the level may be taken in (multiclassing), and the one picked, in tonal gold with a brass border
  CLASS_OPTION_CLASSES = "flex h-10 items-center rounded-md border border-line px-3 text-sm text-ink " \
                         "hover:bg-surface-raised".freeze
  CLASS_OPTION_PICKED_CLASSES = "flex h-10 items-center rounded-md border border-chosen-line bg-primary-soft px-3 " \
                                "text-sm font-semibold text-primary-soft-ink".freeze

  # The features the options picked give at the new level exactly (CharacterSheets::Features), said before the choices;
  # a level taken in another class (multiclassing), the features of that class at its new level in it
  def level_up_features(level_up)
    features = CharacterSheets::Features.new(level_up.character)
    if level_up.other_class?
      return features.features_of(level_up.class_list_field, level_up.chosen_class)
                     .select { |feature| feature.level == level_up.class_level }
    end

    level_up.character.sheet_fields.flat_map do |field|
      option = level_up.character.sheet[field["key"]]
      next [] unless field["effects"].is_a?(Hash) && field.dig("effects", option.to_s)

      features.features_of(field, option).select { |feature| feature.level == level_up.feature_level_for(field) }
    end
  end

  # What a class asks to be taken (multiclassing): « 13 en Force et en Charisme », « 13 en Force ou en Dextérité »
  def multiclass_requirement_text(character, requires)
    return unless requires

    labels = character.sheet_fields.select do |field|
      Array(requires["abilities"]).include?(field["key"])
    end.pluck("label")
    scope = "game_tables.level_ups.class_option"
    connector = requires["any"] ? t("#{scope}.or") : t("#{scope}.and")
    abilities = labels.to_sentence(two_words_connector: connector, last_word_connector: connector)
    t("#{scope}.requires", minimum: requires["minimum"], abilities: abilities)
  end

  # The new spells and weapon masteries are picked afterwards, in their own windows: said when the character has some
  def level_up_picks_later?(character)
    character.spells.present? || character.weapon_mastery_choices.offered?
  end
end
