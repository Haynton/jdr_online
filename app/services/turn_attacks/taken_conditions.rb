module TurnAttacks
  # The conditions a player's character may take with an attack on its turn (Anthony's bug 11 of 6 December, SRD
  # 5.2.1: Reckless Attack), declared by the template on the condition (taken_with_feature: the key of the feature that
  # offers it, SheetTemplates::ConditionsCheck): offered in « Attaquer » to a character with the feature that does not
  # have it yet, with the name and the summary of the feature (CharacterSheets::Features). Taken before the d20 is
  # rolled, so that its attack modes count already (ConditionModes)
  class TakenConditions
    Offer = Data.define(:key, :name, :description)

    def initialize(character)
      @character = character
    end

    def offers
      @offers ||= @character.game_table.conditions.filter_map do |condition|
        feature = features[condition["taken_with_feature"]]
        next if feature.nil? || @character.conditions.include?(condition["key"])

        Offer.new(key: condition["key"], name: feature.name, description: feature.description)
      end
    end

    # Raises WeaponAttack::Refused for a condition it is not offered
    def take(key)
      raise WeaponAttack::Refused unless offers.any? { |offer| offer.key == key }

      @character.add_condition(key)
      @character.save!
    end

    private

    def features
      @features ||= CharacterSheets::Features.new(@character).call.flat_map(&:features).index_by(&:key)
    end
  end
end
