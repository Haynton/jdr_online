module SheetTemplates
  # How a spell is cast on a turn, from the window « Sorts » (character_fields.spell_casting, decisions of
  # 4 December, SpellCasting): the text field of the spells that says their casting time (casting_time_from), the yes
  # or no field that says they need concentration (concentration_from), and the casting times that may be spent on a
  # turn, each with the action of the turn it spends (casting_times: « Action bonus » spends the bonus action; one
  # without only gets its pill of filter; out_of_turn: true, spent out of its turn, « Réaction », and then it needs
  # its action), and the label of the pill of the others
  # (other_casting_times_label: « Plus long »)
  class SpellCastingCheck < Check
    PARAMETERS = %w[casting_time_from concentration_from casting_times other_casting_times_label].freeze
    CASTING_TIME_PARAMETERS = %w[casting_time turn_action out_of_turn].freeze
    MAX_CASTING_TIMES = 8

    def call
      spell_casting = @sheet_template.character_fields.to_h["spell_casting"]
      return [] if spell_casting.nil?
      return [[:invalid_spell_casting, {}]] unless spell_casting.is_a?(Hash)

      settings_errors(spell_casting) + casting_times_errors(spell_casting["casting_times"])
    end

    private

    def settings_errors(spell_casting)
      errors = (spell_casting.keys - PARAMETERS).map { |parameter| [:unknown_spell_casting_parameter, { parameter: }] }
      errors << [:invalid_spell_casting_time_from, {}] unless spell_field?(spell_casting["casting_time_from"], "text")
      concentration = spell_casting["concentration_from"]
      unless concentration.nil? || spell_field?(concentration, "boolean")
        errors << [:invalid_spell_concentration_from, {}]
      end
      errors + other_casting_times_errors(spell_casting["other_casting_times_label"])
    end

    def other_casting_times_errors(label)
      return [] if label.nil? || valid_label?(label)

      [[:invalid_spell_other_casting_times_label, { count: LABEL_MAX_LENGTH }]]
    end

    def spell_field?(key, type)
      keys_of_type(fields_of("spell_fields"), type).include?(key)
    end

    def casting_times_errors(casting_times)
      return [[:invalid_spell_casting_times, { count: MAX_CASTING_TIMES }]] unless valid_list?(casting_times)

      casting_times.flat_map { |time| casting_time_errors(time) } + duplicate_errors(casting_times)
    end

    def valid_list?(casting_times)
      casting_times.is_a?(Array) && casting_times.all?(Hash) && casting_times.size.between?(1, MAX_CASTING_TIMES)
    end

    # The casting time is written as the spells write it, before their first comma: a label of the game
    def casting_time_errors(time)
      unknown = time.keys - CASTING_TIME_PARAMETERS
      return [] if unknown.empty? && valid_label?(time["casting_time"]) && valid_turn_action?(time)

      [[:invalid_spell_casting_time, { casting_time: time["casting_time"].to_s }]]
    end

    # None for a casting time that only gets its pill; one always for a casting time spent out of its turn
    def valid_turn_action?(time)
      turn_action = time["turn_action"]
      return time["out_of_turn"] == true && turn_action?(turn_action) if time.key?("out_of_turn")

      turn_action.nil? || turn_action?(turn_action)
    end

    def duplicate_errors(casting_times)
      names = casting_times.pluck("casting_time").compact
      duplicates = names.select { |name| names.count(name) > 1 }.uniq
      duplicates.map { |name| [:duplicate_spell_casting_time, { casting_time: name }] }
    end
  end
end
