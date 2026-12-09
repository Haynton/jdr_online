require "test_helper"

class FighterConditionsHelperTest < ActionView::TestCase
  test "a condition told by the game master is a flat tag on the field background" do
    classes = card_chip_classes(:told).join(" ")

    assert_includes classes, "bg-field text-ink"
    assert_includes classes, "rounded-md"
  end

  test "what the player keeps up is in the gold tone" do
    assert_includes card_chip_classes(:held).join(" "), "bg-primary-soft"
  end

  test "only a chip with details gives way on a narrow line" do
    assert_includes card_chip_classes(:told, with_details: true), "min-w-0 shrink"
    assert_includes card_chip_classes(:told), "shrink-0"
  end

  test "an unknown tone fails loudly" do
    assert_raises(KeyError) { card_chip_classes(:hidden) }
  end
end
