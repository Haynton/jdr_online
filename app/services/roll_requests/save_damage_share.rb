module RollRequests
  # The share of a damage a saving throw decides that a character takes: all on a failure, half on a success when
  # the request says so, unless a feature of the character changes it for the save of that field
  # (character_fields.dice_rolls.save_damage: Evasion, none on a success and half on a failure, only against a damage
  # a success halves)
  class SaveDamageShare
    Share = Data.define(:part, :feature)

    def initialize(request)
      @request = request
      @rules = Array(request.game_table.dice_rolls["save_damage"]).select do |rule|
        rule["field"] == request.field_key
      end
    end

    # nil when it takes nothing and no feature says why
    def of(answer)
      success = answer.outcome != :failure
      feature = feature_of(answer)
      return Share.new(part: own_part(feature, success), feature: feature.name) if feature

      part = success ? (0.5 if @request.half_on_success) : 1
      Share.new(part:, feature: nil) if part
    end

    private

    def own_part(feature, success)
      rule = @rules.find { |candidate| Array(candidate["with_feature"]).include?(feature.key) }
      rule[success ? "on_success" : "on_failure"]
    end

    def feature_of(answer)
      character = answer.roller
      return unless @request.half_on_success && @rules.any? && character.is_a?(Character) && character.pc?

      keys = @rules.flat_map { |rule| Array(rule["with_feature"]) }
      CharacterSheets::Features.new(character).call.flat_map(&:features).find { |feature| keys.include?(feature.key) }
    end
  end
end
