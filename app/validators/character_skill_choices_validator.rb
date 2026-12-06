# Checks the skills ticked on a character being made when its table limits them (GameTable#limit_skill_choices):
# no more than the options picked offer (the class: 3 for a ranger), and only among those they offer, the skills
# another option gives staying ticked (the background). Only on the step that asks the skills, while the character is
# made (Character#checks_skill_choices); too few, when the player goes on (Continue, the summary:
# Character#going_on). Errors go on each skill refused, so that a draft saved in the background keeps
# its skills from before (Character#save_draft_step). Limited or not, a box only an option gives (the saving throw of
# another class, disabled on the page) is never ticked by hand
class CharacterSkillChoicesValidator < ActiveModel::Validator
  def validate(character)
    return unless being_made?(character)

    choices = character.skill_choices
    add_errors(character, choices.not_given_keys, :skill_not_offered)
    return unless character.game_table&.limit_skill_choices && choices.offered?

    add_not_offered_errors(character, choices)
    add_too_many_errors(character, choices) || add_not_fitting_errors(character, choices)
    add_too_few_errors(character, choices) if character.going_on
  end

  private

  def being_made?(character)
    character.checks_skill_choices && character.pc? && character.draft?
  end

  def add_not_offered_errors(character, choices)
    add_errors(character, choices.not_offered_keys, :skill_not_offered)
  end

  def add_errors(character, keys, type)
    labels = character.sheet_fields.to_h { |field| [field["key"], field["label"]] }
    keys.each { |key| character.errors.add(:"sheet.#{key}", type, skill: labels[key]) }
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
  # goes on (Continue, the summary: going_on), never on a draft saved in the background, which would untick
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
