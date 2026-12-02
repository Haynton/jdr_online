require "test_helper"
require "turbo/broadcastable/test_helper"

class InvitationLinkTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    @player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "La Crypte", description: "Une crypte oubliée", cover_image: "dragon",
                                    status: GameTable::READY_STATUS)
    @game_table.participations.create!(user: @game_master, role: :game_master)
  end

  test "a visitor sees who invites them to which table, like the sign in pages, with create an account and sign in" do
    get invitation_path(@game_table.invite_token), headers: { "Accept-Language" => "fr" }

    assert_response :success
    assert_select "#side-nav", count: 0
    assert_select "nav", count: 0
    assert_select "img[src*='covers/']", count: 0
    assert_select "section[aria-labelledby=auth-card-title]" do
      assert_select "span.text-brass", text: "Invitation"
      assert_select "span", text: "· de Julien"
      assert_select "h1#auth-card-title", text: "La Crypte"
      assert_select "p", text: "Une crypte oubliée"
      assert_select "a[href=?]", new_user_registration_path, text: "Créer un compte"
      assert_select "a[href=?]", new_user_session_path, text: "Se connecter"
    end
  end

  test "after signing in, a visitor comes back to the invitation" do
    get invitation_path(@game_table.invite_token)
    post user_session_path, params: { user: { email: @player.email, password: TEST_PASSWORD } }

    assert_redirected_to invitation_path(@game_table.invite_token)
  end

  test "after signing up, a visitor comes back to the invitation" do
    get invitation_path(@game_table.invite_token)
    post user_registration_path, params: { user: { username: "nouveau", email: "nouveau@example.com",
                                                   password: TEST_PASSWORD, password_confirmation: TEST_PASSWORD } }

    assert_redirected_to invitation_path(@game_table.invite_token)
  end

  test "opening the link changes nothing: joining is a button, centred on the page like the sign in pages" do
    sign_in @player

    assert_no_difference("Participation.count") { get invitation_path(@game_table.invite_token) }
    assert_select "img[src*='covers/']", count: 0
    assert_select "section[aria-labelledby=auth-card-title]" do
      assert_select "h1#auth-card-title", text: "La Crypte"
      assert_select "form[action=?] button", join_invitation_path(@game_table.invite_token), text: "Rejoindre la table"
    end
  end

  test "joining makes the user a player of the table, then leads to their character" do
    sign_in @player
    post join_invitation_path(@game_table.invite_token)

    participation = @game_table.participations.find_by!(user: @player)
    assert participation.player?
    assert participation.accepted?
    assert_redirected_to new_game_table_character_path(@game_table)
  end

  test "joining accepts an invitation by username to the same table" do
    invitation = @game_table.participations.create!(user: @player, role: :player, status: :pending)
    sign_in @player
    post join_invitation_path(@game_table.invite_token)

    assert invitation.reload.accepted?
  end

  test "someone already at the table goes to my tables, the game master included" do
    sign_in @game_master
    get invitation_path(@game_table.invite_token)

    assert_redirected_to game_tables_path(table: @game_table.id)
  end

  test "the invitation says in which language the game is played, in the language of the reader" do
    @game_table.update!(locale: "en")
    sign_in @player
    get invitation_path(@game_table.invite_token)
    assert_select "section[aria-labelledby=auth-card-title] p", text: "La partie se joue en anglais."

    sign_out @player
    get invitation_path(@game_table.invite_token), headers: { "Accept-Language" => "en" }
    assert_select "section[aria-labelledby=auth-card-title] p", text: "The game is played in English."
  end

  test "a table without a language says none" do
    sign_in @player
    get invitation_path(@game_table.invite_token)

    assert_select "p", text: /La partie se joue/, count: 0
  end

  test "an unknown link no longer works" do
    get invitation_path("unknown-token")
    assert_response :not_found
    assert_select "main h1", text: "This invitation link no longer works"

    sign_in @player
    post join_invitation_path("unknown-token")
    assert_response :not_found
  end

  test "the link of a table still being prepared works: the player joins it and waits for it" do
    @game_table.update!(status: GameTable::DRAFT_STATUS)
    sign_in @player
    get invitation_path(@game_table.invite_token)
    assert_select "p", text: /Le MJ prépare encore la table/

    post join_invitation_path(@game_table.invite_token)
    assert @game_table.participations.find_by!(user: @player).accepted?
    assert_redirected_to game_table_waiting_room_path(@game_table)

    follow_redirect!
    assert_select "h1#waiting-room-title", text: "La Crypte"
    assert_select "[role=status]", text: /Julien prépare encore la table/
    # Nothing to do but wait: no button nor link under the text
    assert_select "section[aria-labelledby=waiting-room-title] a", count: 0
    assert_select "turbo-cable-stream-source[channel=GameTableChannel]"
  end

  test "a waiting player is kept off their character and the game room until the table is ready" do
    @game_table.update!(status: GameTable::DRAFT_STATUS)
    @game_table.participations.create!(user: @player, role: :player)
    sign_in @player

    get new_game_table_character_path(@game_table)
    assert_redirected_to game_table_waiting_room_path(@game_table)
    get game_table_character_step_path(@game_table, "identity")
    assert_redirected_to game_table_waiting_room_path(@game_table)
    get game_table_path(@game_table)
    assert_redirected_to game_table_waiting_room_path(@game_table)

    @game_table.finish_creation!
    get game_table_waiting_room_path(@game_table)
    assert_redirected_to new_game_table_character_path(@game_table)
  end

  test "the game master finishing the creation refreshes the waiting page of the players" do
    @game_table.update!(status: GameTable::DRAFT_STATUS)

    assert_turbo_stream_broadcasts(@game_table) { @game_table.finish_creation! }
  end

  test "the waiting page is for the players of the table only" do
    @game_table.update!(status: GameTable::DRAFT_STATUS)
    sign_in @game_master
    get game_table_waiting_room_path(@game_table)
    assert_response :not_found

    sign_in @player
    get game_table_waiting_room_path(@game_table)
    assert_response :not_found
  end
end
