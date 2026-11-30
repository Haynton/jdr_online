require "application_system_test_case"

# An invitation declined from the window of the bell leaves "My tables" at once (Anthony's report of 30 November: its
# card stayed until the page was reloaded), the window still open behind its answer
class NotificationsDialogTest < ApplicationSystemTestCase
  setup do
    game_master = create_user("maitre")
    create_user("joueur")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS)
    @game_table.participations.create!(user: game_master, role: :game_master)
    @game_table.participations.create!(user: User.find_by(username: "joueur"), role: :player, status: :pending)
  end

  test "an invitation declined from the bell leaves my tables at once, the window still open" do
    log_in_as("joueur")
    within("main") { assert_text "La Crypte" }

    find("#notifications-bell a").click
    within("dialog#notifications-dialog") { click_on "Refuser" }
    find("button[data-confirm-dialog-button]").click
    within("dialog#notifications-dialog") { assert_no_text "La Crypte" }

    within("main") { assert_no_text "La Crypte" }
    assert_selector "dialog#notifications-dialog[open]"
  end

  private

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end

  def log_in_as(username)
    visit new_user_session_path
    fill_in "user_email", with: "#{username}@example.com"
    fill_in "user_password", with: TEST_PASSWORD
    find("input[type=submit]").click
    assert_selector "#side-nav"
  end
end
