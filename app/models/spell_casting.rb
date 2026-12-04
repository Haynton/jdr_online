# How a player casts a spell on their turn, from the window « Sorts » of the card of the turn
# (character_fields.spell_casting, decisions of Anthony, 4 December): the action of the turn it spends, read in its
# casting time (the field of the spell the template names, before its first comma: « Action bonus, juste après… » is
# « Action bonus »), whether it needs concentration (the field the template names), the casting times that may be
# spent on a turn. A spell whose casting time is none of them (« Réaction », « 1 minute ») is not cast from the window
class SpellCasting
  def initialize(settings)
    @settings = settings.to_h
  end

  def offered? = @settings.present?

  # « Action bonus », in the words of the spell
  def casting_time_of(spell)
    spell.dig("properties", @settings["casting_time_from"]).to_s.split(",").first.to_s.strip
  end

  def turn_action_of(spell)
    casting_times.find { |time| time["casting_time"] == casting_time_of(spell) }&.fetch("turn_action")
  end

  def concentration?(spell) = spell.dig("properties", @settings["concentration_from"]) == true

  # Every action of the turn the window may spend: once all are used, its button greys
  def turn_actions = casting_times.pluck("turn_action").uniq

  private

  def casting_times = @settings["casting_times"].to_a
end
