require "application_system_test_case"

# The fighters around the card of a player on a narrow screen (party_fit_controller.js, decision of Anthony,
# 4 December): those nearest the card stay, the others go behind « +N », which lists them; Escape closes the list
# without asking to leave; on a wide screen, all of them again
class PartyFitTest < ApplicationSystemTestCase
  NAMES = %w[Aria Brom Cora Dag Eli Fenn Gus].freeze

  setup do
    game_master = create_user("maitre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    NAMES.each { |name| create_character(create_user(name.downcase), name) }
    sign_in_as("aria@example.com")
    visit game_table_path(@game_table)
    assert_selector "turbo-cable-stream-source[connected]", visible: false, count: 3
    wait_for_controller("#game-room-combat-strip [data-controller~=party-fit]", "party-fit")
  end

  teardown do
    page.current_window.resize_to(1400, 1000)
  end

  test "on a narrow screen the others go behind « +N », listed when clicked; wide, all of them again" do
    page.current_window.resize_to(820, 800)
    hidden_list = find("#game-room-party-hidden-after", visible: :all)
    assert_selector "button[aria-controls=game-room-party-hidden-after]", text: /\A\+\d\z/

    find("button[aria-controls=game-room-party-hidden-after]").click
    assert_selector "#game-room-party-hidden-after li", text: "Gus"
    find("button[aria-controls=game-room-party-hidden-after]").send_keys(:escape)
    assert hidden_list.matches_selector?("[hidden]", visible: :all, wait: 5)
    assert_no_selector "#confirm-dialog[open]"

    page.current_window.resize_to(1400, 1000)
    assert_no_selector "button[aria-controls=game-room-party-hidden-after]"
    assert_selector "#game-room-combat-strip [title=Gus]"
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
