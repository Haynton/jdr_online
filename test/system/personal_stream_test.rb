require "application_system_test_case"

# What changes for a user elsewhere shows on their pages without reloading (PersonalStream, Anthony's reports of
# 30 November). Two browsers, one per person; the changes made directly, as the other person would
class PersonalStreamLiveTest < ApplicationSystemTestCase
  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
  end

  test "a player removed by the game master leaves the game room for my tables" do
    participation = @game_table.participations.create!(user: @player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    log_in_as("joueur")
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3

    participation.destroy!

    assert_current_path game_tables_path
    assert_no_text "La Crypte"
  end

  test "a table deleted leaves my tables of its players" do
    @game_table.participations.create!(user: @player, role: :player)
    log_in_as("joueur")
    within("main") { assert_text "La Crypte" }

    @game_table.destroy!

    within("main") { assert_no_text "La Crypte" }
  end

  test "an invitation accepted shows at once in the players of the settings of the game master" do
    invitation = @game_table.participations.create!(user: @player, role: :player, status: :pending)
    log_in_as("maitre")
    visit game_table_table_setting_path(@game_table, "players")
    assert_text(/en attente/i)

    invitation.accepted!

    assert_no_text(/en attente/i)
  end

  test "an invitation received shows its card on my tables at once" do
    log_in_as("joueur")
    within("main") { assert_no_text "La Crypte" }

    @game_table.participations.create!(user: @player, role: :player, status: :pending)

    within("main") { assert_text "La Crypte" }
  end

  test "a table renamed by its game master shows on my tables of its players" do
    @game_table.participations.create!(user: @player, role: :player)
    log_in_as("joueur")
    within("main") { assert_text "La Crypte" }

    @game_table.update!(name: "La Crypte oubliée")

    within("main") { assert_text "La Crypte oubliée" }
  end

  test "a friend request accepted shows the new friend to the one who asked" do
    friendship = Friendship.create!(requester: @player, addressee: @game_master)
    log_in_as("joueur")
    visit settings_friends_path
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false
    assert_text(/en attente/i)

    friendship.accepted!

    assert_no_text(/en attente/i)
    assert_text "maitre"
  end

  # A player who has no character yet shows by their username (the others by the name of their character, the game
  # master as « MJ »)
  test "a username changed shows in the cameras of the game room of the others" do
    participation = @game_table.participations.create!(user: @player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    newcomer = create_user("nouveau")
    @game_table.participations.create!(user: newcomer, role: :player)
    log_in_as("joueur")
    visit game_table_path(@game_table)
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false, count: 3
    assert_selector "#game-room-video-places", text: "nouveau"

    newcomer.update!(username: "conteur")

    # PartySender draws the parts of every room of the table before they leave: under the load of the CI, longer than
    # the 5 s Capybara waits by default
    assert_selector "#game-room-video-places", text: "conteur", wait: 15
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
    assert_selector ":is(table-stream-source, turbo-cable-stream-source)[connected]", visible: false
  end
end
