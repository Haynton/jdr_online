module TurnAttacks
  # What the levels of the conditions of an attacker take from its d20 (Anthony's bug 11 of 6 December: exhaustion, 2 a
  # level, FighterConditions#d20_penalty_of_conditions), kept on the line of the feed with the conditions that take it
  # (« Épuisement 2 −4 », AttackConditionsTextHelper)
  ToHitPenalty = Data.define(:value, :labels) do
    def self.of(character)
      new(value: character.d20_penalty_of_conditions, labels: character.d20_penalty_labels)
    end

    def params
      value.zero? ? {} : { condition_penalty: { "value" => value, "conditions" => labels } }
    end
  end

  ToHitPenalty::NONE = ToHitPenalty.new(value: 0, labels: [])
end
