require "test_helper"

# A table plays in the language of its template (decision of 2 December, Locale concern, table_language.js): the game
# room and what it asks, the creation of a character; « Préparer ma campagne » and the rest in the language of the app
class TableLanguageTest < ActionDispatch::IntegrationTest
  ROOM_HEADERS = { Locale::TABLE_LANGUAGE_HEADER => "1", "Turbo-Frame" => "game-room-dialog" }.freeze

  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @game_table = GameTable.create!(name: "The Northern Marches", status: GameTable::READY_STATUS, locale: "en",
                                    template_snapshot: { "character_fields" => { "fields" => [] } })
    @game_table.participations.create!(user: @game_master, role: :game_master)
  end

  test "the game room of an English table is in English for a French account, marked for its requests" do
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "html[lang=en] body[data-table-language]"
  end

  test "a window the room shares with « Préparer ma campagne » follows the page that asks for it" do
    sign_in @game_master

    get new_game_table_npc_path(@game_table), headers: ROOM_HEADERS
    assert_includes response.body, "New NPC or enemy"

    get new_game_table_npc_path(@game_table), headers: { "Turbo-Frame" => "game-room-dialog" }
    assert_includes response.body, "Nouveau PNJ ou ennemi"
  end

  test "a whole page opened from the room plays in its own language" do
    sign_in @game_master
    get game_table_preparation_path(@game_table), headers: { Locale::TABLE_LANGUAGE_HEADER => "1" }

    assert_select "html[lang=fr] body:not([data-table-language])"
  end

  test "the creation of a character plays in the language of the table" do
    player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: player, role: :player)
    sign_in player

    get game_table_character_step_path(@game_table, "sheet")

    assert_select "html[lang=en] body[data-table-language]"
  end

  test "a table without a language opens in the language of the account" do
    @game_table.update_column(:locale, nil)
    sign_in @game_master
    get game_table_path(@game_table)

    assert_select "html[lang=fr]"
  end

  test "the settings of the room have no language: the language of the account is changed in the app only" do
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "#game-room-language-label", count: 0

    patch settings_locale_path, params: { game_table_id: @game_table.id, user: { locale: "en" } }
    assert_redirected_to settings_display_path
  end
end
