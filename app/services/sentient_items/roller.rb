module SentientItems
  # Rolls the persona of a sentient magic item (SRD 5.2.1), as the template declares it
  # (character_fields.sentient_items): each ability with its dice (4d6, the 3 highest kept), each trait on its table
  # with its die. The game master may then change any of them before saving
  class Roller
    def initialize(declaration, random: Random.new)
      @declaration = declaration
      @random = random
    end

    def call
      { "abilities" => roll_abilities, "traits" => roll_traits }
    end

    private

    def roll_abilities
      dice = @declaration["abilities"]
      dice["keys"].index_with do
        Array.new(dice["dice"]) { @random.rand(1..dice["sides"]) }.max(dice["keep_highest"]).sum
      end
    end

    def roll_traits
      @declaration["traits"].to_h do |trait|
        result = @random.rand(1..trait["die"])
        [trait["key"], trait["entries"].find { |entry| result <= entry["up_to"] }["label"]]
      end
    end
  end
end
