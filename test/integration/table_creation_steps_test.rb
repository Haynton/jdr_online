require "test_helper"

# The last step of the creation of a table (summary, with the invitation link) and taking a draft up again
class TableCreationStepsTest < ActionDispatch::IntegrationTest
  JSON_HEADERS = { "Accept" => "application/json" }.freeze

  setup do
    @user = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    @fantasy = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr")
    @game_table = GameTableCreator.new(user: @user, attributes: { name: "Les Marches du Nord" },
                                       sheet_template: @fantasy).call
    @game_table.reach_creation_step("summary")
    sign_in @user
  end

  test "the summary shows the table, the invitation, and Back and Continue" do
    get game_table_summary_path(@game_table)

    assert_response :success
    assert_select "ol[aria-label=?] > li:not([aria-hidden])", "Étapes de la création", count: 3
    assert_select "ol[aria-label] > li[aria-current=step]", text: /Invitation/
    # The name of the table is the title of the page: no other title keeps the cover away from the band of the steps
    assert_select "h1#summary-table-title", text: "Les Marches du Nord"
    assert_select "main h1", count: 1
    assert_select "form[action=?]", game_table_summary_path(@game_table) do
      assert_select "a[href=?]", edit_game_table_details_path(@game_table), text: "Retour"
      assert_select "button", text: "Continuer"
    end
  end

  test "a long description can be cut, its whole text stays in the page for screen readers and without JavaScript" do
    get game_table_summary_path(@game_table)

    assert_select "[data-controller=read-more]" do
      assert_select "p#summary-description[data-read-more-target=text]:not([data-clamped])"
      assert_select "button[hidden][aria-controls=summary-description][aria-expanded=false]", text: "Voir plus"
    end
  end

  test "the steps reached lead back to their page from the band, never the current one" do
    get game_table_summary_path(@game_table)

    assert_select "ol[aria-label] a[href=?]", edit_game_table_details_path(@game_table), text: /Informations\s*Modifier/
    assert_select "ol[aria-label] li[aria-current=step] a", count: 0
    assert_select "ol[aria-label] a", count: 1

    get edit_game_table_details_path(@game_table)

    assert_select "ol[aria-label] a[href=?]", game_table_summary_path(@game_table), text: /Invitation\s*Ouvrir/
  end

  test "a step never reached stays closed in the band" do
    @game_table.update!(creation_step: 1)

    get edit_game_table_details_path(@game_table)

    assert_select "ol[aria-label] a", count: 0
  end

  test "the participants show the game master first, then the invited players" do
    invited_player = User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)
    @game_table.participations.create!(user: invited_player, role: :player, status: :pending)

    get game_table_summary_path(@game_table)

    assert_select "ul[aria-labelledby=participants-title] > li", count: 2 do |participants|
      assert_match(/player\s*MJ/, participants.first.text)
      assert_select participants.first, "form", count: 0
      assert_match(/Luara\s*En attente/, participants.last.text)
      assert_select participants.last, "form[data-confirm-variant=danger][data-turbo-confirm*=Luara]"
    end
  end

  test "the link is shared by one button: copied or sent by email, both in reach without JavaScript" do
    get game_table_summary_path(@game_table)

    link = invitation_url(@game_table.invite_token)
    assert_select "input#invitation-link[readonly][value=?]", link
    assert_select "[data-controller='clipboard share-menu'][data-share-menu-url-value=?]", link do
      assert_select "button[aria-controls=invitation-share-menu][aria-expanded=false]", text: /Partager/
      assert_select "ul#invitation-share-menu" do
        assert_select "button[hidden][data-action~='clipboard#copy']", text: /Copier le lien/
        assert_select "a[href^='mailto:?'][href*='#{ERB::Util.url_encode(link)}']", text: /Envoyer par e-mail/
      end
    end
    # Only in the settings: it is only of use once a link has leaked
    assert_select "form[action=?]", game_table_invite_token_path(@game_table), count: 0
  end

  test "the game master invites a player by their username, who stays pending until they accept" do
    User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)

    assert_difference("Participation.pending.count", 1) do
      post game_table_player_invitations_path(@game_table), params: { player_invitation: { recipient: "luara" } }
    end

    assert_redirected_to game_table_summary_path(@game_table)
    follow_redirect!
    assert_select "ul[aria-labelledby=participants-title] li", text: /Luara\s*En attente/
  end

  test "usernames are suggested while typing: those beginning with the text, never someone already at the table" do
    User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)
    User.create!(email: "lumen@example.com", username: "Lumen", password: TEST_PASSWORD)
    User.create!(email: "aluna@example.com", username: "Aluna", password: TEST_PASSWORD)
    invited_player = User.create!(email: "lucie@example.com", username: "Lucie", password: TEST_PASSWORD)
    @game_table.participations.create!(user: invited_player, role: :player, status: :pending)

    get game_table_player_suggestions_path(@game_table), params: { query: "LU" }, headers: JSON_HEADERS

    assert_equal %w[Luara Lumen], response.parsed_body
  end

  test "below two letters, no username is suggested" do
    User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)

    get game_table_player_suggestions_path(@game_table), params: { query: "l" }, headers: JSON_HEADERS

    assert_equal [], response.parsed_body
  end

  test "the friends of the game master come first, and are suggested before anything is typed" do
    User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)
    friend = User.create!(email: "lumen@example.com", username: "Lumen", password: TEST_PASSWORD)
    Friendship.create!(requester: friend, addressee: @user, status: :accepted)

    get game_table_player_suggestions_path(@game_table), params: { query: "lu" }, headers: JSON_HEADERS
    assert_equal %w[Lumen Luara], response.parsed_body

    get game_table_player_suggestions_path(@game_table), params: { query: "" }, headers: JSON_HEADERS
    assert_equal %w[Lumen], response.parsed_body
  end

  test "a friend already at the table is not suggested" do
    friend = User.create!(email: "lumen@example.com", username: "Lumen", password: TEST_PASSWORD)
    Friendship.create!(requester: @user, addressee: friend, status: :accepted)
    @game_table.participations.create!(user: friend, role: :player, status: :pending)

    get game_table_player_suggestions_path(@game_table), params: { query: "" }, headers: JSON_HEADERS

    assert_equal [], response.parsed_body
  end

  test "a % typed is a plain character, not a wildcard that would list every player" do
    User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)

    get game_table_player_suggestions_path(@game_table), params: { query: "%%" }, headers: JSON_HEADERS

    assert_equal [], response.parsed_body
  end

  test "the username field opens the list of the players to invite, each with its button" do
    get game_table_summary_path(@game_table)

    assert_select "[data-controller=player-picker][data-player-picker-url-value=?]",
                  game_table_player_suggestions_path(@game_table) do
      assert_select "form[action=?]", game_table_player_invitations_path(@game_table) do
        # Not named username: Safari offered its saved logins in such a field
        assert_select "input[name*=username]", count: 0
        assert_select "input#invitation-recipient[type=search][name='player_invitation[recipient]'][autocomplete=off]" \
                      "[aria-controls=player-suggestions]" \
                      "[data-action~='focus->player-picker#suggest']"
        assert_select "button[type=submit]", text: /Inviter/
        # Outside the form: filled by innerHTML inside it, the forms of its buttons were dropped by the browser
        assert_select "#player-suggestions", count: 0
      end
      assert_select "div#player-suggestions[hidden][data-player-picker-target=list]"
    end
  end

  test "the list shows the friends first, with their button Invite, then the other players" do
    User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)
    friend = User.create!(email: "lumen@example.com", username: "Lumen", password: TEST_PASSWORD)
    Friendship.create!(requester: friend, addressee: @user, status: :accepted)

    get game_table_player_suggestions_path(@game_table), params: { query: "lu" }

    assert_equal ["Vos amis", "Autres joueurs"], css_select("p").map { |title| title.text.strip }
    assert_select "form[action=?] button[aria-label=?]", game_table_player_invitations_path(@game_table),
                  "Inviter Lumen", text: /Inviter/
    assert_select "input[name='player_invitation[username]'][value=Luara]"
  end

  test "a player of the table cannot read the suggestions" do
    player = User.create!(email: "other@example.com", username: "other", password: TEST_PASSWORD)
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_table_player_suggestions_path(@game_table), params: { query: "pl" }, headers: JSON_HEADERS

    assert_response :not_found
  end

  test "an unknown username is refused under the field, on the summary" do
    assert_no_difference("Participation.count") do
      post game_table_player_invitations_path(@game_table), params: { player_invitation: { recipient: "personne" } }
    end

    assert_response :unprocessable_content
    assert_select "input#invitation-recipient[aria-invalid=true]"
    assert_select "p", text: /aucun joueur n'a ce pseudo/
  end

  test "the game master takes an invitation back" do
    invited_player = User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: invited_player, role: :player, status: :pending)

    assert_difference("Participation.count", -1) do
      delete game_table_player_invitation_path(@game_table, participation)
    end
    assert_redirected_to game_table_summary_path(@game_table)
  end

  test "the game master cannot be taken off their own table" do
    game_master_participation = @game_table.participations.game_master.first

    delete game_table_player_invitation_path(@game_table, game_master_participation)

    assert_response :not_found
    assert Participation.exists?(game_master_participation.id)
  end

  test "a pending invitation does not show the table in the player's my tables" do
    invited_player = User.create!(email: "luara@example.com", username: "Luara", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: invited_player, role: :player, status: :pending)
    sign_in invited_player

    get game_tables_path

    assert_select "main", text: /Les Marches du Nord/, count: 0
  end

  test "a new link replaces the old one, from the settings of the table, asked first" do
    old_token = @game_table.invite_token
    get game_table_table_setting_path(@game_table, "players")
    assert_select "form[action=?][data-turbo-confirm]", game_table_invite_token_path(@game_table)

    patch game_table_invite_token_path(@game_table)

    assert_redirected_to game_table_summary_path(@game_table)
    assert_not_equal old_token, @game_table.reload.invite_token
  end

  test "continue leads to « Préparer ma campagne », the last step, without finishing the creation" do
    patch game_table_summary_path(@game_table)

    assert_redirected_to game_table_preparation_path(@game_table)
    assert_equal "preparation", @game_table.reload.resume_creation_step
    assert_predicate @game_table, :draft?
  end

  test "once the table is ready, its summary leads to the players of the window of its settings" do
    @game_table.finish_creation!
    get game_table_summary_path(@game_table)

    assert_redirected_to game_table_table_setting_path(@game_table, "players")
  end

  test "a player of the table cannot open its summary nor change its link" do
    player = User.create!(email: "other@example.com", username: "other", password: TEST_PASSWORD)
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_table_summary_path(@game_table)
    assert_response :not_found
    # sign_in only holds for the next request, and an error response does not send the session cookie back
    sign_in player
    patch game_table_invite_token_path(@game_table)
    assert_response :not_found
  end

  test "my tables takes a draft up again at the step it stopped at" do
    get game_tables_path(table: @game_table.id)

    assert_select "a[href=?]", game_table_summary_path(@game_table), text: "Reprendre la création"
  end

  test "the invitation link works from the invitation step: the game master opening it goes to my tables" do
    get invitation_path(@game_table.invite_token)

    assert_redirected_to game_tables_path(table: @game_table.id)
  end
end
