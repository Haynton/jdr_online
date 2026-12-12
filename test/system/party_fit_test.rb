require "application_system_test_case"

# The fighters of the game master's row on a narrow screen (party_fit_controller.js, decision of Anthony, 4 December;
# a player has no row out of the fights since 8 December): the others go behind « +N », which opens the window of all
# the fighters; Escape closes it without asking to leave; on a wide screen, all of them again
class PartyFitTest < ApplicationSystemTestCase
  # Enough of them not to fit beside the dock at 820 px
  NAMES = %w[Aria Brom Cora Dag Eli Fenn Gus Hal Ivo].freeze

  setup do
    game_master = create_user("maitre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    NAMES.each { |name| create_character(create_user(name.downcase), name) }
    sign_in_as("maitre@example.com")
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    wait_for_controller("#game-room-combat-strip [data-controller~=party-fit]", "party-fit")
  end

  teardown do
    page.current_window.resize_to(1400, 1000)
  end

  test "on a narrow screen the others go behind « +N », which opens the window of all; wide, all of them again" do
    page.current_window.resize_to(820, 800)
    more = "#game-room-combat-strip button[aria-controls=game-room-fighters-window]:not([hidden])"
    assert_selector more, text: /\A\+\d\z/

    first(more, text: /\A\+\d\z/).click
    assert_selector "dialog#game-room-fighters-window[open]"
    NAMES.each { |name| assert_selector "#game-room-fighters-window li", text: name }
    find("dialog#game-room-fighters-window").send_keys(:escape)
    assert_no_selector "dialog#game-room-fighters-window[open]"
    assert_no_selector "#confirm-dialog[open]"

    page.current_window.resize_to(1400, 1000)
    assert_no_selector more, text: /\A\+\d\z/
    assert_selector "#game-room-combat-strip [title=#{NAMES.last}]"
  end

  test "the fighter whose turn it is never goes behind « +N »" do
    page.execute_script(<<~JS)
      const places = document.querySelectorAll("#game-room-combat-strip li[data-side]")
      places[places.length - 1].dataset.plays = ""
    JS
    page.current_window.resize_to(820, 800)
    assert_selector "#game-room-combat-strip button[aria-controls=game-room-fighters-window]:not([hidden])", text: /\A\+\d\z/
    assert_selector "#game-room-combat-strip li[data-plays]:not([hidden]) [title=#{NAMES.last}]"
  end

  private

  def sign_in_as(email)
    visit new_user_session_path
    fill_in "user_email", with: email
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end

  def create_character(user, name)
    @game_table.participations.create!(user:, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name:)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
