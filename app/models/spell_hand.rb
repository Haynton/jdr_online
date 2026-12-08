# The spells a player keeps at hand above their turn card, eight at most, kept by their keys of catalogue in
# characters.play_preferences (decision of Anthony, 8 December: a preference, never game state, so outside the lock
# and the feed). Only spells still offered count: one no longer prepared leaves the hand when it is next drawn.
# Never chosen yet: the first offered ones
class SpellHand
  MOST_HELD = 8
  PREFERENCE = "hand".freeze

  attr_reader :keys

  def initialize(character, offered_keys)
    @character = character
    @offered_keys = offered_keys
    stored = character.play_preferences[PREFERENCE]
    @keys = (stored ? stored & offered_keys : offered_keys).first(MOST_HELD)
  end

  def held?(key) = keys.include?(key)

  def full? = keys.size >= MOST_HELD

  def pin(key)
    return if held?(key) || full? || @offered_keys.exclude?(key)

    store(keys + [key])
  end

  def unpin(key)
    store(keys - [key]) if held?(key)
  end

  private

  # A preference alone: the sheet is not checked again for it
  def store(new_keys)
    @keys = new_keys
    @character.update_column(:play_preferences, @character.play_preferences.merge(PREFERENCE => new_keys))
  end
end
