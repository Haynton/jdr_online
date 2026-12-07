require "application_system_test_case"

# The board of the home page (home_board_controller.js): the game master's side on the left, the players' on the right
class HomeBoardTest < ApplicationSystemTestCase
  test "the witch is stopped and hurt by a trap only the game master sees, once the tablet has grown" do
    visit root_path
    wait_for_controller("[data-controller~='home-board']", "home-board")

    scroll_to_the_board

    assert_selector "[data-home-board-target=chat] li", text: board_text("chat.trap", name: board_text("tokens.witch"))
    assert_selector "[data-home-board-target=gameMasterMap] > text", text: board_text("damage", amount: 6),
                                                                     visible: :all
  end

  test "a click of the game master on a hidden goblin shows it to the players" do
    visit root_path
    wait_for_controller("[data-controller~='home-board']", "home-board")
    scroll_to_the_board
    assert_selector "[data-home-board-target=chat] li", text: board_text("chat.trap", name: board_text("tokens.witch"))

    find("[data-home-board-target=gameMasterMap] [data-board-token-id=goblin_chief]").click

    assert_selector "[data-home-board-target=playersMap] [data-board-token-id=goblin_chief]", visible: :all
    assert_selector "[data-home-board-target=chat] li",
                    text: board_text("chat.revealed", name: board_text("tokens.goblin_chief"))
  end

  private

  # The walk waits for the tablet at its full size: its section scrolled to its end
  def scroll_to_the_board
    execute_script(<<~JS)
      const section = document.querySelector("[data-controller~='grow-on-scroll']")
      section.scrollIntoView({ block: "end", behavior: "instant" })
    JS
  end

  # The Chrome of the tests does not always ask for English: the texts are read in the language of the page
  def board_text(key, **)
    I18n.t("pages.home.board.#{key}", locale: page.evaluate_script("document.documentElement.lang"), **)
  end
end
