require "test_helper"

# The big die of a roll: which dice count, what makes the total, and when a d20 lights up
class DiceRollCardsHelperTest < ActionView::TestCase
  include DieShapesHelper

  test "with advantage, the die kept counts and the other one dims" do
    line = roll_line(dice: [7, 15], kept: [15], bonus: 0, sides: 20)

    assert_equal [{ value: 7, kept: false }, { value: 15, kept: true }], rolled_dice_shown(line)
  end

  test "two dice of the same value both count" do
    line = roll_line(dice: [4, 4], kept: [4, 4], bonus: 0, sides: 6)

    assert(rolled_dice_shown(line).all? { |die| die[:kept] })
  end

  test "the total is told from its dice and its bonus, a single die without bonus being its own total" do
    assert_equal "14 + 5", roll_sum_expression(roll_line(dice: [14], kept: [14], bonus: 5, sides: 20))
    assert_equal "3 + 6 − 2", roll_sum_expression(roll_line(dice: [3, 6], kept: [3, 6], bonus: -2, sides: 6))
    assert_not roll_has_sum?(roll_line(dice: [14], kept: [14], bonus: 0, sides: 20))
  end

  test "past six dice, only six are drawn and their sum is told at once" do
    line = roll_line(dice: Array.new(8, 2), kept: Array.new(8, 2), bonus: 0, sides: 4)

    assert_equal 6, rolled_dice_shown(line).size
    assert_equal "16", roll_sum_expression(line)
  end

  test "a natural 20 or 1 on a single d20 lights up, nothing else" do
    assert_equal :success, roll_critical(roll_line(dice: [20, 3], kept: [20], bonus: 2, sides: 20))
    assert_equal :failure, roll_critical(roll_line(dice: [1], kept: [1], bonus: 2, sides: 20))
    assert_nil roll_critical(roll_line(dice: [20, 20], kept: [20, 20], bonus: 0, sides: 20))
    assert_nil roll_critical(roll_line(dice: [1], kept: [1], bonus: 0, sides: 6))
  end

  test "each die falls its own way, and the card waits for the latest one before showing the total" do
    assert_not_equal die_motion_style(0), die_motion_style(1)
    one_die = roll_line(dice: [7], kept: [7], bonus: 0, sides: 20)
    assert_equal 1100, roll_animation_data(one_die, stays: false, sound: true)[:dice_roll_animation_settle_after_value]
    assert_equal 1100 + 130, roll_animation_data(roll_line(dice: [1, 2, 3, 4], kept: [1, 2, 3, 4], bonus: 0, sides: 6),
                                                 stays: false, sound: true)[:dice_roll_animation_settle_after_value]
  end

  test "a d100 is drawn as a d10" do
    assert_equal die_shape(10), die_shape(100)
  end

  private

  def roll_line(dice:, kept:, bonus:, sides:)
    { "dice" => dice, "kept" => kept, "bonus" => bonus, "sides" => sides, "total" => kept.sum + bonus }
  end
end
