require "test_helper"

# The quick sheet of an NPC or an enemy in the strip of the fighters (game_rooms/_combat_sheet,
# CreatureQuickSheetsHelper): its speed, its abilities and its short texts, read in the sheet of its token
class CreatureQuickSheetTest < ActionDispatch::IntegrationTest
  NPC_FIELDS = { "fields" => [
    { "key" => "armor_class", "label" => "Classe d'armure", "abbreviation" => "CA", "type" => "number", "min" => 0,
      "max" => 30, "section" => "Combat" },
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "section" => "Combat" },
    { "key" => "speed", "label" => "Vitesse (m)", "type" => "number", "min" => 0, "max" => 36, "section" => "Combat" },
    { "key" => "strength", "label" => "Force", "abbreviation" => "FOR", "type" => "ability", "min" => 1, "max" => 30,
      "modifier" => "half_above_ten", "section" => "Caractéristiques" },
    { "key" => "senses", "label" => "Sens", "type" => "text", "short" => true, "section" => "Compétences et sens" },
    { "key" => "traits", "label" => "Traits", "type" => "text", "section" => "Capacités" }
  ] }.freeze
  GOBLIN_SHEET = { "armor_class" => 15, "hp" => { "current" => 7, "max" => 7 }, "speed" => 9, "strength" => 8,
                   "senses" => "Vision dans le noir 18 m", "traits" => "Fuite agile" }.freeze

  setup do
    @game_master = create_user("maitre")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: NPC_FIELDS)
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: GOBLIN_SHEET)
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, tavern).call
    @token = tavern.board_tokens.create!(character: goblin, column: 1, row: 1)
  end

  test "the game master reads the speed, the abilities and the short texts of the sheet of the creature" do
    @token.character.update!(sheet: @token.character.sheet.merge("strength" => 16))
    sign_in @game_master

    get game_table_combat_sheet_path(@game_table, "token-#{@token.id}")

    assert_select "#combat-sheet-body-token-#{@token.id}" do
      assert_select "#token-#{@token.id}-stat-speed-value", text: "9"
      assert_select "[aria-labelledby=token-#{@token.id}-abilities-title] li", count: 1
      assert_select "li[title=Force]", text: /\+3/
      assert_select "dd", text: "Vision dans le noir 18 m"
      assert_select "dd", text: "Fuite agile", count: 0
    end
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
