require "test_helper"

class PlayerTurnCardsHelperTest < ActionView::TestCase
  include PlayerTurnCardVerbsHelper

  FakeCharacter = Struct.new(:death_saves_settings, :at_zero_hit_points, keyword_init: true) do
    def at_zero_hit_points? = at_zero_hit_points
  end
  FakeToken = Struct.new(:its_turn, keyword_init: true) do
    def its_turn? = its_turn
  end

  test "the card is down before anything else, then playing on its turn, else waiting" do
    down = FakeCharacter.new(death_saves_settings: { "needed" => 3 }, at_zero_hit_points: true)
    standing = FakeCharacter.new(death_saves_settings: { "needed" => 3 }, at_zero_hit_points: false)

    assert_equal :down, player_turn_card_situation(down, FakeToken.new(its_turn: true))
    assert_equal :playing, player_turn_card_situation(standing, FakeToken.new(its_turn: true))
    assert_equal :waiting, player_turn_card_situation(standing, FakeToken.new(its_turn: false))
    assert_equal :waiting, player_turn_card_situation(standing, nil)
  end

  test "a template without death saving throws never shows the card down" do
    at_zero = FakeCharacter.new(death_saves_settings: nil, at_zero_hit_points: true)

    assert_equal :playing, player_turn_card_situation(at_zero, FakeToken.new(its_turn: true))
  end

  test "an action of a turn is named by its short word on the card, else by its label" do
    assert_equal "Bonus", player_turn_reserve_name({ "label" => "Action bonus", "short" => "Bonus" })
    assert_equal "Action", player_turn_reserve_name({ "label" => "Action", "short" => "" })
    assert_equal "Réaction", player_turn_reserve_name({ "label" => "Réaction" })
  end

  test "nothing is left once every verb is spent, never without a verb" do
    assert player_turn_nothing_left?([{ spent: "Action utilisée" }, { spent: "Action bonus utilisée" }])
    assert_not player_turn_nothing_left?([{ spent: "Action utilisée" }, { spent: nil }])
    assert_not player_turn_nothing_left?([])
  end

  test "the end of the turn takes the plate of the main button once nothing is left" do
    assert_includes PlayerTurnCardsHelper::END_TURN_CLASSES.fetch(:nothing_left).split, "bg-primary"
    assert_not_includes PlayerTurnCardsHelper::END_TURN_CLASSES.fetch(:left).split, "bg-primary"
  end

  test "the border is gold on my turn only" do
    assert_includes player_turn_card_classes(:playing), "border-chosen-line"
    assert_includes player_turn_card_classes(:waiting), "border-line"
    assert_includes player_turn_card_classes(:down), "border-line"
  end
end
