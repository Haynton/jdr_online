require "test_helper"

# The dice of the damage of an attack of a creature, read in its text (CreatureDamage): as the bestiary writes them
class CreatureDamageTest < ActiveSupport::TestCase
  test "reads the dice, the bonus and the kind" do
    assert_equal CreatureDamage::Dice.new(count: 1, sides: 6, bonus: 2, kind: "perforants"),
                 CreatureDamage.parse("1d6+2 perforants")
    assert_equal CreatureDamage::Dice.new(count: 2, sides: 8, bonus: 5, kind: "de tonnerre"),
                 CreatureDamage.parse("2d8+5 de tonnerre")
  end

  test "reads a typeset minus, a damage without kind and an effect after a comma" do
    assert_equal(-1, CreatureDamage.parse("1d4−1 perforants").bonus)
    assert_equal(-1, CreatureDamage.parse("1d4-1 perforants").bonus)
    assert_equal CreatureDamage::Dice.new(count: 1, sides: 10, bonus: 0, kind: ""), CreatureDamage.parse("1d10")
    assert_equal "puis tient sa proie", CreatureDamage.parse("1d6, puis tient sa proie").kind
  end

  test "offers nothing to roll for a fixed damage or dice the server does not roll" do
    assert_nil CreatureDamage.parse("1 tranchant")
    assert_nil CreatureDamage.parse("1d7 perforants")
    assert_nil CreatureDamage.parse("")
    assert_nil CreatureDamage.parse(nil)
  end
end
