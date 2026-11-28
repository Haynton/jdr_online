# Checks the fighting style and the weapon masteries of a player's character (decision of 26 November): a style its
# class offers at its level, no more kinds of weapons than it gives, and only kinds it offers
# (CharacterSheets::WeaponMasteries). When the player goes on from the step of the weapons (decision of 28 November),
# a style picked when the class offers some, and as many kinds as it gives (or all it offers, when fewer); never on a
# draft saved in the background. Errors on fighting_style and weapon_masteries, shown above their choices
class CharacterWeaponMasteriesValidator < ActiveModel::Validator
  def validate(character)
    return unless character.pc?

    choices = character.weapon_mastery_choices if character.fighting_style.present? ||
                                                  character.weapon_masteries.present? || leaving_step?(character)
    return unless choices

    check_style(character, choices)
    check_kinds(character, choices)
    check_all_picked(character, choices) if leaving_step?(character)
  end

  private

  def leaving_step?(character)
    character.checks_weapon_masteries && character.going_on
  end

  def check_all_picked(character, choices)
    character.errors.add(:fighting_style, :not_picked) if choices.offered_styles.any? && character.fighting_style.blank?
    wanted = [choices.allowed_count, choices.offered_kinds.size].min
    missing = wanted - character.weapon_masteries.to_a.size
    character.errors.add(:weapon_masteries, :too_few, count: missing) if missing.positive?
  end

  def check_style(character, choices)
    return if character.fighting_style.blank?
    return if choices.offered_styles.any? { |style| style.key == character.fighting_style }

    character.errors.add(:fighting_style, :not_offered)
  end

  def check_kinds(character, choices)
    picked = character.weapon_masteries.to_a
    if picked.size > choices.allowed_count
      character.errors.add(:weapon_masteries, :too_many, count: choices.allowed_count)
    end
    return if (picked - choices.offered_kinds.map(&:key)).empty?

    character.errors.add(:weapon_masteries, :not_offered)
  end
end
