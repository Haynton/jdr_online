require "test_helper"

module SentientItems
  # The persona of a sentient item rolled on the tables of its template: its abilities with their dice, its traits on
  # their tables
  class RollerTest < ActiveSupport::TestCase
    DECLARATION = {
      "abilities" => { "keys" => %w[intelligence charisma], "dice" => 4, "sides" => 6, "keep_highest" => 3 },
      "traits" => [{ "key" => "senses", "label" => "Sens", "die" => 4,
                     "entries" => [{ "up_to" => 2, "label" => "Près" }, { "up_to" => 4, "label" => "Loin" }] }]
    }.freeze

    test "each ability keeps its highest dice, each trait reads its table" do
      random = Struct.new(:results) do
        def rand(_range) = results.shift
      end.new([6, 1, 5, 4, 2, 2, 2, 2, 3])
      persona = Roller.new(DECLARATION, random: random).call

      assert_equal({ "intelligence" => 15, "charisma" => 6 }, persona["abilities"])
      assert_equal({ "senses" => "Loin" }, persona["traits"])
    end
  end
end
