# The targets of a spell that heals (TurnSpells::Healing), chosen on its big card of the deck (targets[<key of the
# spell>][], game_rooms/_spell_deck_big_card), and their new values sent to the whole table, the caster left to its own
# sending. Needs SharesCharacterChanges
module SharesSpellHealing
  extend ActiveSupport::Concern

  private

  def chosen_targets(spell_key)
    Array(params.dig(:targets, spell_key))
  end

  def share_the_healed(line)
    healed_ids = Array(line.event_params["healed"]).pluck("character_id")
    caster_id = line.event_params["character_id"] || @token&.character_id
    line.game_table.characters.where(id: healed_ids - [caster_id]).find_each { |target| share_the_new_values(target) }
  end
end
