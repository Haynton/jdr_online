module SheetTemplates
  # How a spell is cast on a turn, from the window « Sorts » (character_fields.spell_casting, decisions of
  # 4 December, SpellCasting): the text field of the spells that says their casting time (casting_time_from), the yes
  # or no field that says they need concentration (concentration_from), and the casting times that may be spent on a
  # turn, each with the action of the turn it spends (casting_times: « Action bonus » spends the bonus action; one
  # without only gets its pill of filter; out_of_turn: true, spent out of its turn, « Réaction », and then it needs
  # its action), and the label of the pill of the others
  # (other_casting_times_label: « Plus long »). concentration_save: the saving throw asked to keep the concentration
  # after a damage (decision of Anthony, 5 December), a field of the sheet that rolls (field), its difficulty the damage
  # divided (damage_divisor), never under minimum nor over maximum (SpellCasting#concentration_save_difficulty).
  # healing: the fields of the spells that heal (SpellCasting#healing_of), their dice and those a higher slot adds
  # (text), whether the spellcasting modifier is added (yes or no) and how many targets (number). range_from: the number
  # field of the spells that says how far they reach, in the unit of the grid (SpellCasting#range_of). area: the fields
  # of the spells that say the area they hit on the map, and the geometry of each option of their shape
  # (SpellCasting#area_of). reaction_triggers: what a reaction answers (SpellReactionTriggersCheck)
  class SpellCastingCheck < Check
    PARAMETERS = %w[casting_time_from concentration_from casting_times other_casting_times_label
                    concentration_save healing range_from area reaction_triggers].freeze
    # The healing setting that names each field of the spells, with the type of that field
    HEALING_FIELD_TYPES = { "dice_from" => "text", "per_slot_level_from" => "text", "adds_modifier_from" => "boolean",
                            "targets_from" => "number" }.freeze
    # The area setting that names each field of the spells, with the type of that field
    AREA_FIELD_TYPES = { "shape_from" => "choice", "size_from" => "number", "width_from" => "number",
                         "height_from" => "number" }.freeze
    AREA_PARAMETERS = (AREA_FIELD_TYPES.keys + %w[shapes]).freeze
    CASTING_TIME_PARAMETERS = %w[casting_time turn_action out_of_turn].freeze
    CONCENTRATION_SAVE_PARAMETERS = %w[field minimum damage_divisor maximum].freeze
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
      errors << [:invalid_spell_range_from, {}] unless optional_spell_field?(spell_casting["range_from"], "number")
      concentration = spell_casting["concentration_from"]
      unless concentration.nil? || spell_field?(concentration, "boolean")
        errors << [:invalid_spell_concentration_from, {}]
      end
      errors + other_casting_times_errors(spell_casting["other_casting_times_label"]) +
        concentration_save_errors(spell_casting["concentration_save"]) + healing_errors(spell_casting["healing"]) +
        area_errors(spell_casting["area"])
    end

    def area_errors(area)
      return [] if area.nil? || valid_area?(area)

      [[:invalid_spell_area, {}]]
    end

    def valid_area?(area)
      area.is_a?(Hash) && area.key?("shape_from") && area.key?("size_from") && (area.keys - AREA_PARAMETERS).empty? &&
        AREA_FIELD_TYPES.all? { |parameter, type| optional_spell_field?(area[parameter], type) } &&
        valid_area_shapes?(area["shapes"], area["shape_from"])
    end

    # Each option of the shape field gets one geometry the map knows how to draw
    def valid_area_shapes?(shapes, shape_key)
      return false unless shapes.is_a?(Array) && shapes.all?(Hash)

      options = fields_of("spell_fields").find { |field| field["key"] == shape_key }.to_h["options"].to_a
      shapes.all? { |shape| valid_area_shape?(shape) } && shapes.pluck("shape").sort == options.sort
    end

    def valid_area_shape?(shape)
      shape.keys.sort == %w[geometry shape] && SpellCasting::AREA_GEOMETRIES.include?(shape["geometry"])
    end

    def healing_errors(healing)
      return [] if healing.nil? || valid_healing?(healing)

      [[:invalid_spell_healing, {}]]
    end

    def valid_healing?(healing)
      healing.is_a?(Hash) && healing.key?("dice_from") && (healing.keys - HEALING_FIELD_TYPES.keys).empty? &&
        healing.all? { |parameter, key| spell_field?(key, HEALING_FIELD_TYPES[parameter]) }
    end

    def concentration_save_errors(save)
      return [] if save.nil?
      return [] if save.is_a?(Hash) && save.keys.sort == CONCENTRATION_SAVE_PARAMETERS.sort &&
                   rollable_field?(save["field"]) && valid_difficulty_rule?(save)

      [[:invalid_spell_concentration_save, {}]]
    end

    def rollable_field?(key)
      field = character_fields.find { |candidate| candidate["key"] == key }
      field.present? && FieldTypes.of(field).rollable?
    end

    def valid_difficulty_rule?(save)
      numbers = save.values_at("minimum", "damage_divisor", "maximum")
      numbers.all? { |number| number.is_a?(Integer) && number.positive? } && save["minimum"] <= save["maximum"]
    end

    def other_casting_times_errors(label)
      return [] if label.nil? || valid_label?(label)

      [[:invalid_spell_other_casting_times_label, { count: LABEL_MAX_LENGTH }]]
    end

    def optional_spell_field?(key, type) = key.nil? || spell_field?(key, type)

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
