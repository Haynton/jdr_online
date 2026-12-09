require "test_helper"

class SpellCastingTest < ActiveSupport::TestCase
  SETTINGS = { "area" => { "shape_from" => "area_shape", "size_from" => "area_size", "width_from" => "area_width",
                           "height_from" => "area_height",
                           "shapes" => [{ "shape" => "Ligne", "geometry" => "line" },
                                        { "shape" => "Sphère", "geometry" => "sphere" }] } }.freeze

  test "the area of a spell is its geometry and its measures, in the unit of the grid" do
    lightning_bolt = { "properties" => { "area_shape" => "Ligne", "area_size" => 30, "area_width" => 1.5 } }

    area = SpellCasting.new(SETTINGS).area_of(lightning_bolt)

    assert_equal "line", area.geometry
    assert_equal BigDecimal(30), area.size
    assert_equal BigDecimal("1.5"), area.width
    assert_nil area.height
  end

  test "a spell without a shape or a size aims at targets, without an area" do
    spell_casting = SpellCasting.new(SETTINGS)

    assert_nil spell_casting.area_of({ "properties" => { "range_distance" => 18 } })
    assert_nil spell_casting.area_of({ "properties" => { "area_shape" => "Sphère" } })
    assert_nil spell_casting.area_of({ "properties" => { "area_shape" => "Cône", "area_size" => 9 } })
    assert_nil SpellCasting.new({}).area_of({ "properties" => { "area_shape" => "Sphère", "area_size" => 6 } })
  end

  test "a reaction spell answers the trigger its option names, the others none" do
    spell_casting = SpellCasting.new(
      "reaction_triggers" => { "trigger_from" => "reaction_trigger",
                               "triggers" => [{ "option" => "Touché", "trigger" => "hit" }] }
    )

    assert_equal "hit", spell_casting.reaction_trigger_of({ "properties" => { "reaction_trigger" => "Touché" } })
    assert_nil spell_casting.reaction_trigger_of({ "properties" => { "reaction_trigger" => "Chute" } })
    assert_nil spell_casting.reaction_trigger_of({ "properties" => {} })
    assert_nil SpellCasting.new({}).reaction_trigger_of({ "properties" => { "reaction_trigger" => "Touché" } })
  end
end
