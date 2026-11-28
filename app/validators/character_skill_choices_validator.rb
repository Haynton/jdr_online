# Checks the skills ticked on a character being made when its table limits them (GameTable#limit_skill_choices):
# no more than the options picked offer (the class: 3 for a ranger), and only among those they offer, the skills
# another option gives staying ticked (the background). Only on the step that asks the skills, while the character is
# made (Character#checks_skill_choices); too few, when the player goes on (Continue, the summary:
# Character#checks_skill_count). Errors go on each skill refused, so that a draft saved in the background keeps
# its skills from before (Character#save_draft_step)
class CharacterSkillChoicesValidator < ActiveModel::Validator
  def validate(character)
    return unless checked?(character)

    choices = character.skill_choices
    return unless choices.offered?

    add_not_offered_errors(character, choices)
    add_too_many_errors(character, choices) || add_not_fitting_errors(character, choices)
    add_too_few_errors(character, choices) if character.checks_skill_count
  end

  private

  def checked?(character)
    character.checks_skill_choices && character.pc? && character.draft? && character.game_table&.limit_skill_choices
  end

  def add_not_offered_errors(character, choices)
    labels = character.sheet_fields.to_h { |field| [field["key"], field["label"]] }
    choices.not_offered_keys.each do |key|
      character.errors.add(:"sheet.#{key}", :skill_not_offered, skill: labels[key])
    end
  end

  def add_too_many_errors(character, choices)
    return false unless choices.too_many?

    add_to_chosen(character, choices, :too_many_skills, count: choices.allowed_count)
  end

  # As many as allowed, but not in the lists of the options (two skills outside the list of a human ranger)
  def add_not_fitting_errors(character, choices)
    return if choices.fit_offers?

    add_to_chosen(character, choices, :skills_not_fitting, offers: choices.offers_text)
  end

  # Fewer than allowed (decision of 28 November: the rules ask for the number the class gives), only when the player
  # goes on (Continue, the summary: checks_skill_count), never on a draft saved in the background, which would untick
  # the skills being picked. On the skills still offered, said once under the counter
  def add_too_few_errors(character, choices)
    missing = choices.missing_count
    return unless missing.positive?

    (choices.offered_keys - choices.chosen_keys).each do |key|
      character.errors.add(:"sheet.#{key}", :too_few_skills, count: missing)
    end
  end

  def add_to_chosen(character, choices, type, **options)
    choices.chosen_keys.each { |key| character.errors.add(:"sheet.#{key}", type, **options) }
  end
end
