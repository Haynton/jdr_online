module FieldTypes
  # The attacks of an NPC or a monster, one line each (decision: lines rather than one text, so that the game room can
  # roll them later): its name, its bonus to hit, its damage ("1d6+2 tranchants"), its reach or range as a text
  # (« Allonge 1,50 m »), then that reach and that range in numbers, in the unit of the grid of the template (decision
  # of Anthony, 5 December: the game room greys a target out of reach, TurnAttacks::CreatureReach). Stored as an array
  # of { "name", "to_hit", "damage", "range", "reach", "range_normal", "range_long" }, in the order typed.
  # per_action_from: the number field of the same sheet that says how many of them its action « Attaquer » makes
  # (« Attaques multiples »), counted by the game room on its turn (TurnAttacks::CreatureAttackCount).
  # damage_types and damage_type_labels: the types of damage a line may deal, as keys, and their names (decision of
  # Anthony, 5 December: read by the server for the resistances, DamageDefenses). Each line then says its type
  # ("damage_type": "piercing") beside its damage written as the bestiary writes it (« 1d6+2 perforants »), which the
  # page shows
  class Attacks < Base
    KEY = "attacks".freeze
    OWN_PARAMETERS = %w[per_action_from damage_types damage_type_labels].freeze
    REFERENCES = { "per_action_from" => "number" }.freeze
    TEXT_PARTS = %w[name to_hit damage range].freeze
    DISTANCE_PARTS = %w[reach range_normal range_long].freeze
    PARTS = (TEXT_PARTS + DISTANCE_PARTS + %w[damage_type]).freeze
    MAX_DISTANCE = 10_000
    MAX_ATTACKS = 20
    MAX_TEXT_LENGTH = 100
    TO_HIT_BOUNDS = (-20..100)

    def partial
      "character_sheets/fields/attacks"
    end

    def flow_group(_field)
      :attacks
    end

    # Not on the summary of a player character
    def summary_group(_field)
      nil
    end

    # Every line removed is a value too: no attacks left
    def kept_when_blank?
      true
    end

    # The lines as the form sends them ({ "0" => { "name" => …, … } }, by position), the blank ones left out. A bonus
    # that is not a whole number is kept as typed, so that the check refuses it
    def convert(typed_value, _field)
      lines = typed_value.respond_to?(:values) ? typed_value.values : Array(typed_value)
      lines.filter_map { |line| attack_line(line) }
    end

    def error_for(value, field, **)
      return [:invalid] unless value.is_a?(Array) && value.all?(Hash)
      return [:too_many_attacks, { count: MAX_ATTACKS }] if value.size > MAX_ATTACKS

      value.lazy.filter_map { |attack| attack_error(attack, field) }.first
    end

    def settings_errors(field, _fields)
      return [] unless field.key?("damage_types") || field.key?("damage_type_labels")
      return [] if field["damage_type_labels"].to_a.size == field["damage_types"].to_a.size

      [[:labels_not_matching_options, { count: field["damage_types"].to_a.size }]]
    end

    # The type named in a damage written as a text (« 1d6+2 tranchants » → "slashing"), for a line saved without its
    # type (copied before the types, typed by hand): its words, plural or not, against the names of the types
    def damage_type_named(text, field)
      names = field["damage_type_labels"].to_a.map { |name| singular(name) }
      words = text.to_s.scan(/[[:alpha:]]+/).map { |word| singular(word) }
      position = words.lazy.filter_map { |word| names.index(word) }.first
      field["damage_types"].to_a[position] if position
    end

    # The types of damage a line may deal, as [name, key]: the list of its line (character_sheets/fields/_attack_line)
    def damage_type_choices(field)
      field["damage_types"].to_a.zip(field["damage_type_labels"].to_a).map { |key, label| [label || key, key] }
    end

    private

    def singular(word)
      word.downcase.delete_suffix("s")
    end

    def attack_line(line)
      parts = line.to_h.stringify_keys.slice(*PARTS).transform_values { |part| part.to_s.strip }
      return if parts.values.all?(&:blank?)

      to_hit = parts["to_hit"].to_s.delete_prefix("+")
      parts.merge("to_hit" => Integer(to_hit, 10, exception: false) || parts["to_hit"].presence)
           .merge(parts.slice(*DISTANCE_PARTS).transform_values { |distance| distance_number(distance) })
           .compact_blank
    end

    # A distance typed with a point or a comma (1,5), a whole one kept an integer (9, not 9.0); kept as typed when it
    # is not a number, so that the check refuses it
    def distance_number(typed_distance)
      number = Float(typed_distance.tr(",", "."), exception: false)
      return typed_distance unless number

      number == number.to_i ? number.to_i : number
    end

    def attack_error(attack, field)
      return [:attack_without_name] if attack["name"].blank?
      return [:inclusion] unless known_damage_type?(attack, field)
      return [:attack_bonus_not_integer] unless valid_to_hit?(attack)
      return [:invalid] unless (attack.keys - PARTS).empty?
      return [:attack_distance_invalid, { count: MAX_DISTANCE }] unless valid_distances?(attack)

      [:too_long, { count: MAX_TEXT_LENGTH }] if attack.values_at("name", "damage", "range").compact.any? do |text|
        text.to_s.length > MAX_TEXT_LENGTH
      end
    end

    def valid_to_hit?(attack)
      attack["to_hit"].nil? || TO_HIT_BOUNDS.cover?(attack["to_hit"])
    end

    def known_damage_type?(attack, field)
      attack["damage_type"].nil? || field["damage_types"].to_a.include?(attack["damage_type"])
    end

    def valid_distances?(attack)
      attack.values_at(*DISTANCE_PARTS).compact.all? do |distance|
        distance.is_a?(Numeric) && distance.positive? && distance <= MAX_DISTANCE
      end
    end
  end
end
