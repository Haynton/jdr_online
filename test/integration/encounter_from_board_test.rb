require "test_helper"

# The panel « Rencontre » reads the board (decision of 29 November): on by default, the enemies placed on the map of
# the board are counted by the page of the game master (encounter_controller.js), from the experience points of each
# enemy of the table the server gives; the game master turns it off at the step Settings, then adds by hand only
class EncounterFromBoardTest < ActionDispatch::IntegrationTest
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    @game_table = GameTable.new(name: "La Crypte", starting_level: 3, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @game_master = User.create!(email: "gm@example.com", username: "meneuse", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup", sheet: { "challenge" => "1/4" })
    @game_table.characters.create!(kind: :npc, name: "Aubergiste", sheet: { "challenge" => "0" })
    sign_in @game_master
  end

  test "on by default: the page gets the experience points of each enemy, not of the NPCs, and the list of the board" do
    assert @game_table.encounter_from_board

    open_room_panel(@game_table, "encounter")

    assert_select "#game-room-panel-encounter-content [data-controller=encounter]" do |panel|
      enemies = JSON.parse(panel.first["data-encounter-board-enemies-value"])
      assert_equal({ @wolf.id.to_s => { "key" => "npc-#{@wolf.id}", "name" => "Loup", "rating" => "1/4", "xp" => 50 } },
                   enemies)
      assert_equal BoardTokensSender::GAME_MASTER_TOKENS_ID, panel.first["data-encounter-tokens-id-value"]
    end
    assert_select "#game-room-panel-encounter-content p", text: "Les ennemis posés sur le plateau sont comptés, cachés compris."
  end

  test "the game master turns it off in the window of the settings, named after the panel: by hand only" do
    get game_table_table_setting_path(@game_table, "game")
    assert_select "label[for=game_table_encounter_from_board]", text: "Budget de la rencontre : lire le plateau"
    assert_select "input[type=checkbox][role=switch]#game_table_encounter_from_board[checked]"

    patch game_table_table_setting_path(@game_table, "game"), params: { game_table: { encounter_from_board: "0" } }
    assert_not @game_table.reload.encounter_from_board

    open_room_panel(@game_table, "encounter")
    assert_select "#game-room-panel-encounter-content [data-encounter-board-enemies-value]", count: 0
    assert_select "#game-room-panel-encounter-content", text: /posés sur le plateau/, count: 0
  end
end
