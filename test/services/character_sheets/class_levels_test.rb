require "test_helper"

module CharacterSheets
  # The classes of a character and its level in each: the first one from the class list, the others from the levels
  # taken in them; what a class gives is read at its own level, what the other lists give at the level of the character
  class ClassLevelsTest < ActiveSupport::TestCase
    FIELDS = [
      { "key" => "class", "type" => "choice", "options" => %w[Guerrier Magicien],
        "effects" => { "Guerrier" => { "hit_die" => 10, "training" => ["martial-weapons"] },
                       "Magicien" => { "hit_die" => 6, "multiclass" => { "training" => ["staffs"] } } } },
      { "key" => "subclass", "type" => "choice", "options_from" => "class", "effects" => { "Champion" => { "crit" => 19 } } },
      { "key" => "species", "type" => "choice", "effects" => { "Nain" => { "speed" => 7.5 } } }
    ].freeze

    def class_levels(multiclass_levels)
      ClassLevels.new(fields: FIELDS, sheet: { "class" => "Guerrier", "subclass" => "Champion", "species" => "Nain" },
                      total_level: 5, multiclass: { levels: multiclass_levels }, class_list_key: "class")
    end

    test "a character of one class has its level in it, with the effects of its subclass" do
      levels = class_levels({})
      assert_not levels.multiclassed?
      assert_equal [["Guerrier", 5, 19]], levels.entries.map { |entry| [entry.option, entry.level, entry.effects["crit"]] }
    end

    test "a level taken in another class counts for that class, read at its own level" do
      levels = class_levels("4" => "Magicien", "5" => "Magicien")
      assert_equal [["Guerrier", 3], ["Magicien", 2]], levels.entries.map { |entry| [entry.option, entry.level] }
      assert_equal "Magicien", levels.class_at(4)
      assert_equal [3, 3, 5, 2], levels.option_levels.map(&:last), "class, subclass, species, then the wizard"
      assert_equal %w[martial-weapons staffs], levels.training
    end
  end
end
