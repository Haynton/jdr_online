require "test_helper"

# FieldTypes::Number: bounds_by gives other bounds for some values of lists of the sheet (the height of each species)
class NumberBoundsTest < ActiveSupport::TestCase
  SPECIES = { "key" => "species", "type" => "choice", "options" => %w[Nain Humain] }.freeze
  HEIGHT = { "key" => "height", "type" => "number", "min" => 50, "max" => 300,
             "bounds_by" => [{ "when" => { "species" => "Nain" }, "min" => 122, "max" => 152 }] }.freeze

  test "the first entry that fits the sheet gives the bounds, the field its own otherwise" do
    number = FieldTypes.of(HEIGHT)

    assert_equal [122, 152], number.bounds(HEIGHT, { "species" => "Nain" })
    assert_equal [50, 300], number.bounds(HEIGHT, { "species" => "Humain" })
  end

  test "an entry for an option no list has, or without whole bounds, is refused" do
    number = FieldTypes.of(HEIGHT)
    assert_empty number.settings_errors(HEIGHT, [SPECIES, HEIGHT])

    elf = HEIGHT.merge("bounds_by" => [{ "when" => { "species" => "Elfe" }, "min" => 150, "max" => 180 }])
    reversed = HEIGHT.merge("bounds_by" => [{ "when" => { "species" => "Nain" }, "min" => 152, "max" => 122 }])
    [elf, reversed].each do |field|
      assert_equal [[:invalid_bounds_by, {}]], number.settings_errors(field, [SPECIES, field])
    end
  end
end
