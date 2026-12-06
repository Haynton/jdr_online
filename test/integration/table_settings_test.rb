require "test_helper"

# The window of the settings of a table (GameTables::TableSettingsController): one section at a time, its game master
# only, each change saved at once
class TableSettingsTest < ActionDispatch::IntegrationTest
  LEVELLED_FIELDS = [
    { "key" => "level", "label" => "Niveau", "type" => "number", "from_table" => "starting_level",
      "section" => "Identité" }
  ].freeze
  FRAME_HEADERS = { "Turbo-Frame" => "table_settings" }.freeze
  STREAM_HEADERS = FRAME_HEADERS.merge("Accept" => "text/vnd.turbo-stream.html, text/html").freeze

  setup do
    @game_master = User.create!(email: "gm@example.com", username: "othna", password: TEST_PASSWORD, locale: "fr")
    @levelled = SheetTemplate.create!(name: "Fantasy héroïque", locale: "fr",
                                      character_fields: { "fields" => LEVELLED_FIELDS })
    @without_levels = SheetTemplate.create!(name: "Horreur cosmique", locale: "fr",
                                            character_fields: { "fields" => [] })
    @game_table = GameTableCreator.new(user: @game_master, attributes: { name: "Les Marches du Nord" },
                                       sheet_template: @levelled).call
    sign_in @game_master
  end

  test "opened directly, a section is a page with the menu of the sections the template offers" do
    get game_table_table_setting_path(@game_table, "general")

    assert_response :success
    assert_select "h1", text: "Réglages de la table"
    assert_select "a[href=?]", game_tables_path(table: @game_table.id), text: "Mes tables"
    assert_select "turbo-frame#table_settings[target=_top] nav" do
      assert_select "a[aria-current=page][href=?]", game_table_table_setting_path(@game_table, "general"),
                    text: "Général"
      assert_select "a", text: "Joueurs"
      assert_select "a", text: "Personnages"
      assert_select "a", text: "Fonctions IA"
      # Nothing of the levels after the first in this template; « Partie » for every table (the dice typed by hand)
      assert_select "a", text: "Progression", count: 0
      assert_select "a", text: "Partie"
    end
    assert_select "input#game_table_name[value=?]", "Les Marches du Nord"
    assert_select "form[data-controller=auto-submit]"
    assert_select "form[data-turbo-frame=_top] button", text: "Supprimer la table"
  end

  test "loaded into the window, only its frame, whose links stay in the window" do
    get game_table_table_setting_path(@game_table, "characters"), headers: FRAME_HEADERS

    assert_response :success
    assert_select "turbo-frame#table_settings:not([target])"
    assert_select "h3#table-settings-section-title", text: "Personnages"
    assert_select "input#game_table_starting_level"
  end

  test "a player of the table, someone else and a section the template does not offer get a 404" do
    get game_table_table_setting_path(@game_table, "progression")
    assert_response :not_found

    sign_in @game_master
    get game_table_table_setting_path(@game_table, "anything")
    assert_response :not_found

    player = User.create!(email: "player@example.com", username: "luara", password: TEST_PASSWORD)
    @game_table.participations.create!(user: player, role: :player)
    sign_in player
    get game_table_table_setting_path(@game_table, "general")
    assert_response :not_found
  end

  test "a change is saved at once and only told to screen readers" do
    patch game_table_table_setting_path(@game_table, "general"),
          params: { game_table: { name: "Les Terres de Valdoria", description: "", cover_image: "dragon" } },
          headers: STREAM_HEADERS

    assert_response :success
    assert_equal "text/vnd.turbo-stream.html", response.media_type
    assert_includes response.body, %(target="table-settings-status")
    assert_includes response.body, "Réglage enregistré."
    @game_table.reload
    assert_equal "Les Terres de Valdoria", @game_table.name
    assert_equal "dragon", @game_table.cover_image
  end

  test "a rule saved without JavaScript brings back to its section" do
    patch game_table_table_setting_path(@game_table, "characters"), params: { game_table: { starting_level: "5" } }

    assert_redirected_to game_table_table_setting_path(@game_table, "characters")
    assert_equal 5, @game_table.reload.starting_level
  end

  test "a refused change shows the section again with its error" do
    patch game_table_table_setting_path(@game_table, "characters"), params: { game_table: { starting_level: "25" } },
                                                                    headers: FRAME_HEADERS

    assert_response :unprocessable_content
    assert_select "#starting-level-error"
    assert_equal 1, @game_table.reload.starting_level
  end

  test "the template of a draft changes from the section General, which is drawn again with its sections" do
    patch game_table_table_setting_path(@game_table, "general"),
          params: { game_table: { name: "Les Marches du Nord", sheet_template_id: @without_levels.id } },
          headers: STREAM_HEADERS

    assert_response :success
    assert_includes response.body, %(action="update" target="table_settings")
    # Morphed: the section that scrolls keeps its place (the window went back to its top)
    assert_includes response.body, %(method="morph")
    assert_not_includes response.body, ">Personnages<"
    assert_equal @without_levels, @game_table.reload.sheet_template
  end

  test "the template of a table ready is shown without a choice and ignored if sent" do
    @game_table.finish_creation!
    get game_table_table_setting_path(@game_table, "general")
    assert_select "#frozen-sheet-template-title"
    assert_select "input[name='game_table[sheet_template_id]']", count: 0

    patch game_table_table_setting_path(@game_table, "general"),
          params: { game_table: { name: "Les Marches du Nord", sheet_template_id: @without_levels.id } },
          headers: STREAM_HEADERS
    assert_equal @levelled, @game_table.reload.sheet_template
  end

  test "the sections Players and AI have nothing to save" do
    patch game_table_table_setting_path(@game_table, "players"), params: { game_table: { name: "Autre" } }
    assert_response :not_found
  end

  test "the section Players makes as many queries for three players as for one" do
    invite = lambda do |name|
      player = User.create!(email: "#{name}@example.com", username: name, password: TEST_PASSWORD)
      @game_table.participations.create!(user: player, role: :player)
    end
    invite.call("luara")
    get game_table_table_setting_path(@game_table, "players")
    queries_for_one = count_queries_of { get game_table_table_setting_path(@game_table, "players") }
    invite.call("brann")
    invite.call("ysolde")

    assert_equal queries_for_one, (count_queries_of { get game_table_table_setting_path(@game_table, "players") })
  end

  test "players are invited from the section Players, which shows again" do
    User.create!(email: "luara@example.com", username: "luara", password: TEST_PASSWORD)
    get game_table_table_setting_path(@game_table, "players")
    assert_select "input[type=hidden][name=back_to][value=table_settings]"

    post game_table_player_invitations_path(@game_table), params: { back_to: "table_settings",
                                                                    player_invitation: { username: "luara" } }
    assert_redirected_to game_table_table_setting_path(@game_table, "players")

    post game_table_player_invitations_path(@game_table), params: { back_to: "table_settings",
                                                                    player_invitation: { username: "inconnu" } }
    assert_response :unprocessable_content
    assert_select "h3#table-settings-section-title", text: "Joueurs"
  end

  test "a new invitation link brings back to the section Players" do
    patch game_table_invite_token_path(@game_table), params: { back_to: "table_settings" }

    assert_redirected_to game_table_table_setting_path(@game_table, "players")
  end

  test "the gear of « Mes tables » opens the window, for a draft too" do
    get game_tables_path

    assert_select "dialog#table-settings-dialog turbo-frame#table_settings"
    assert_select "a[href=?][data-turbo-frame=table_settings]", game_table_table_setting_path(@game_table, "general")
  end

  private

  def count_queries_of(&)
    queries = 0
    count = ->(*, payload) { queries += 1 unless payload[:name].in?(%w[SCHEMA TRANSACTION]) }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record", &)
    queries
  end
end
