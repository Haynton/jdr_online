require "test_helper"

# A quick sheet of the strip of the fighters, loaded when the game master opens it (GameTables::CombatSheetsController)
class CombatSheetsTest < ActionDispatch::IntegrationTest
  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player, status: :accepted)
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, tavern).call
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @token = tavern.board_tokens.create!(character: wolf, column: 1, row: 1, hidden: false)
  end

  test "the game master gets the sheet of a place in its frame; a place gone from the strip is not found" do
    sign_in @game_master

    get game_table_combat_sheet_path(@game_table, "token-#{@token.id}")
    assert_select "turbo-frame#combat-sheet-body-token-#{@token.id} h2", text: "Loup"

    get game_table_combat_sheet_path(@game_table, "token-0")
    assert_response :not_found
  end

  test "a player never gets a quick sheet" do
    sign_in @player

    get game_table_combat_sheet_path(@game_table, "token-#{@token.id}")
    assert_response :not_found
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end
end
