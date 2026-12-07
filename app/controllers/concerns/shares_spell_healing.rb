# The targets chosen on the big card of a spell that heals, and their new values sent to the table. Needs
# SharesCharacterChanges
module SharesSpellHealing
  extend ActiveSupport::Concern

  private

  def chosen_targets(spell_key)
    Array(params.dig(:targets, spell_key))
  end

  # Why the card of the spell says it was refused (SpellDecksHelper::REFUSED_MESSAGES)
  def refused_reason(error)
    error.is_a?(TurnSpells::Cast::Refused) ? error.reason : :refused
  end

  def share_the_healed(line)
    healed_ids = Array(line.event_params["healed"]).pluck("character_id")
    caster_id = line.event_params["character_id"] || @token&.character_id
    line.game_table.characters.where(id: healed_ids - [caster_id]).find_each { |target| share_the_new_values(target) }
  end
end
