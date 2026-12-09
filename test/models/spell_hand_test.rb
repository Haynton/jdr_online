require "test_helper"

# The spells a player keeps at hand (SpellHand): eight at most, in the order they were put there, only those still
# offered; never chosen, the first offered ones
class SpellHandTest < ActiveSupport::TestCase
  OFFERED = %w[light fire-bolt shield bless sleep blur web haste fly].freeze

  setup do
    @character = Character.new(play_preferences: {})
    @character.define_singleton_method(:update_column) { |name, value| self[name] = value }
  end

  test "never chosen, the hand holds the first eight spells offered" do
    assert_equal OFFERED.first(8), SpellHand.new(@character, OFFERED).keys
  end

  test "a spell no longer offered leaves the hand, the others keep their order" do
    @character.play_preferences = { "hand" => %w[haste light gone] }

    assert_equal %w[haste light], SpellHand.new(@character, OFFERED).keys
  end

  test "a spell put in hand comes last, never a ninth one, never one not offered" do
    @character.play_preferences = { "hand" => %w[light] }
    hand = SpellHand.new(@character, OFFERED)

    hand.pin("haste")
    hand.pin("wish")
    assert_equal %w[light haste], @character.play_preferences["hand"]

    OFFERED.each { |key| hand.pin(key) }
    assert_equal %w[light haste fire-bolt shield bless sleep blur web], hand.keys
    assert_predicate hand, :full?
    assert_not hand.held?("fly")
  end

  test "a spell taken out of the hand leaves it" do
    @character.play_preferences = { "hand" => %w[light haste] }
    hand = SpellHand.new(@character, OFFERED)

    hand.unpin("light")

    assert_equal %w[haste], @character.play_preferences["hand"]
    assert_not hand.held?("light")
  end
end
