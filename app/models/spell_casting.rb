# How a player casts a spell on their turn, from the window « Sorts » of the card of the turn
# (character_fields.spell_casting, decisions of Anthony, 4 December): the action of the turn it spends, read in its
# casting time (the field of the spell the template names, before its first comma: « Action bonus, juste après… » is
# « Action bonus »), whether it needs concentration (the field the template names), the casting times that may be
# spent on a turn. A spell whose casting time spends none (« 1 minute ») is not cast from the window, nor one whose
# casting time is spent out of its turn (out_of_turn: « Réaction », offered when a creature hits the character,
# ReactionOffers).
# The window filters the spells by casting time: one pill for each casting time the template lists (« Réaction » too,
# listed without an action of the turn), one for all the others, named by the template (other_casting_times_label:
# « Plus long »)
class SpellCasting
  OTHER_CASTING_TIMES = "other".freeze

  def initialize(settings)
    @settings = settings.to_h
  end

  def offered? = @settings.present?

  # « Action bonus », in the words of the spell
  def casting_time_of(spell)
    spell.dig("properties", @settings["casting_time_from"]).to_s.split(",").first.to_s.strip
  end

  # The action of the turn it spends on its turn; nil for one spent out of it
  def turn_action_of(spell)
    casting_time_entry(spell)&.then { |time| time["turn_action"] unless time["out_of_turn"] }
  end

  # The action of the turn it spends out of its turn (« Réaction »); nil for the others
  def out_of_turn_action_of(spell)
    casting_time_entry(spell)&.then { |time| time["turn_action"] if time["out_of_turn"] }
  end

  # The value of its pill: its casting time when the template lists it, else OTHER_CASTING_TIMES
  def filter_of(spell)
    casting_time = casting_time_of(spell)
    listed_casting_times.include?(casting_time) ? casting_time : OTHER_CASTING_TIMES
  end

  # [value, label] of the pills of these spells, in the order of the template, the others last when the template
  # names them; none for one only
  def filters_for(spells)
    labels = pill_labels
    values = labels.keys & spells.map { |spell| filter_of(spell) }
    values.size < 2 ? [] : values.map { |value| [value, labels[value]] }
  end

  def concentration?(spell) = spell.dig("properties", @settings["concentration_from"]) == true

  # Every action of the turn the window may spend: once all are used, its button greys
  def turn_actions = casting_times.reject { |time| time["out_of_turn"] }.pluck("turn_action").compact.uniq

  # Every action of the turn spent out of it (« Réaction »)
  def out_of_turn_actions = casting_times.select { |time| time["out_of_turn"] }.pluck("turn_action").compact.uniq

  private

  def casting_times = @settings["casting_times"].to_a

  def casting_time_entry(spell)
    casting_time = casting_time_of(spell)
    casting_times.find { |time| time["casting_time"] == casting_time }
  end

  def listed_casting_times = casting_times.pluck("casting_time")

  # { value => label }, in the order of the pills
  def pill_labels
    others = @settings["other_casting_times_label"]
    listed = listed_casting_times.index_with(&:itself)
    others ? listed.merge(OTHER_CASTING_TIMES => others) : listed
  end
end
