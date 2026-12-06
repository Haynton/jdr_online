require "test_helper"

# The initials of a place of the strip follow the rule of the tokens on the board (initialsOf, token_renderer.js)
class CombatStripHelperTest < ActionView::TestCase
  test "two first letters of the two first words, or of the only word, the number of a creature left aside" do
    assert_equal "GG", combat_initials("Guerrier gobelin 2")
    assert_equal "AU", combat_initials("Aubergiste")
    assert_equal "LO", combat_initials("Loup 3")
    assert_equal "?", combat_initials("")
  end

  test "a portrait takes the color of its token on the board" do
    palette = Rails.root.join("app/javascript/map_editor/palette.js").read(encoding: "UTF-8")
    theme = Rails.root.join("app/assets/tailwind/application.css").read(encoding: "UTF-8")
    { player: "playerToken", npc: "npcToken", enemy: "enemyToken" }.each do |side, token_name|
      color_name = PORTRAIT_SIDE_CLASSES.fetch(side)[/bg-(\S+)/, 1]
      token_color = palette[/#{token_name} = "(#\h{6})"/, 1]
      assert_equal token_color, theme[/--color-#{color_name}: (#\h{6});/, 1], side
    end
  end
end
