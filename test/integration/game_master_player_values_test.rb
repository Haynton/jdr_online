require "test_helper"
require "turbo/broadcastable/test_helper"

# What the game master changes on the sheet of a player's character from its window in the game room (decisions of
# Anthony, 6 December: the values, not the choices): the adjustment of its maximum hit points, in « En jeu », then in
# « Fiche » the scores of its abilities and the notes of the game master
class GameMasterPlayerValuesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    @game_table = GameTable.new(name: "La Crypte", starting_level: 3, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @game_master = User.create!(email: "gm@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(
      game_table: @game_table, kind: :pc, status: :complete, name: "Brunhild",
      sheet: { "class" => "Guerrier", "subclass" => "Champion", "level" => 3, "strength" => 15, "constitution" => 14,
               "hp" => { "current" => 20, "max" => 28 } }
    )
  end

  test "the game master adjusts the maximum hit points: the current ones follow, shared with the table" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character), headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "form[action=?] input[name=adjust][value=max_hp_bonus]",
                  game_table_character_vital_path(@game_table, @character)

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_character_vital_path(@game_table, @character),
            params: { adjust: "max_hp_bonus", adjust_delta: 5 }, as: :turbo_stream
    end
    assert_equal({ "current" => 25, "max" => 33 }, @character.reload.sheet["hp"])
    assert_select "turbo-stream[action=replace][targets=?]", "#character-#{@character.id}-hit-points", text: %r{25/33}

    patch game_table_character_vital_path(@game_table, @character),
          params: { adjust: "max_hp_bonus", adjust_delta: -5 }, as: :turbo_stream
    assert_equal({ "current" => 20, "max" => 28 }, @character.reload.sheet["hp"])
    assert_not @character.sheet.key?("max_hp_bonus")
  end

  test "a player never adjusts their maximum hit points" do
    sign_in @player
    patch game_table_character_vital_path(@game_table, @character),
          params: { adjust: "max_hp_bonus", adjust_delta: 5 }, as: :turbo_stream

    assert_response :not_found
    assert_equal 28, @character.reload.sheet.dig("hp", "max")
  end

  test "the game master changes the abilities and their notes in « Fiche »: hit points follow, a line to two" do
    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character, tab: "sheet"),
        headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }
    assert_select "button[role=tab][aria-selected=true]", text: "Fiche"
    assert_select "form[action=?] input[name=?][value='14']", game_table_character_value_path(@game_table, @character),
                  "character_values[sheet][constitution]"

    assert_turbo_stream_broadcasts @game_table do
      patch game_table_character_value_path(@game_table, @character),
            params: { character_values: { sheet: { constitution: "18", strength: "15" }, gm_notes: "Maudite." } }
    end
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "sheet")
    @character.reload
    assert_equal [18, 15, "Maudite."],
                 [@character.sheet["constitution"], @character.sheet["strength"], @character.gm_notes]
    # +2 a level more for the Constitution, the current hit points as much
    assert_equal({ "current" => 26, "max" => 34 }, @character.sheet["hp"])
    line = @game_table.chat_messages.last
    assert_equal ["sheet_values_changed", "Constitution 14 → 18", "joueur"],
                 [line.event_key, line.event_params["changes"], line.recipient.username]
  end

  test "a score out of bounds is refused, shown in the window; nothing saved" do
    sign_in @game_master
    patch game_table_character_value_path(@game_table, @character),
          params: { character_values: { sheet: { constitution: "45" } } },
          headers: { "Turbo-Frame" => GameRoomHelper::SHEET_FRAME }

    assert_response :unprocessable_content
    assert_select "button[role=tab][aria-selected=true]", text: "Fiche"
    assert_select "input[name=?][aria-invalid=true]", "character_values[sheet][constitution]"
    assert_equal 14, @character.reload.sheet["constitution"]
  end

  test "a player never changes the values of a sheet, their own included" do
    sign_in @player
    patch game_table_character_value_path(@game_table, @character),
          params: { character_values: { sheet: { constitution: "18" }, gm_notes: "Rien." } }

    assert_response :not_found
    assert_equal [14, nil], [@character.reload.sheet["constitution"], @character.gm_notes]
  end
end
