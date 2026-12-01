require "test_helper"

# The initials of a place of the strip follow the rule of the tokens on the board (initialsOf, token_renderer.js)
class CombatStripHelperTest < ActionView::TestCase
  test "two first letters of the two first words, or of the only word, the number of a creature left aside" do
    assert_equal "GG", combat_initials("Guerrier gobelin 2")
    assert_equal "AU", combat_initials("Aubergiste")
    assert_equal "LO", combat_initials("Loup 3")
    assert_equal "?", combat_initials("")
  end
end
