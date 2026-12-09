require "test_helper"

# What play shows of an NPC or an enemy, in the tab « En jeu » of its window (game_tables/npcs/_in_play,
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

    get edit_game_table_npc_path(@game_table, @token.character, place: "token-#{@token.id}"),
        headers: { "Turbo-Frame" => GameTables::NpcDialogHelper::NPC_FRAME }

    assert_select "#npc-window-panel-in_play" do
      assert_select "#npc-#{@token.character.id}-stat-speed-value", text: "9"
      assert_select "[aria-labelledby=npc-#{@token.character.id}-abilities-title] li", count: 1
      assert_select "li[title=Force]", text: /\+3/
      assert_select "dd", text: "Vision dans le noir 18 m"
      assert_select "dd", text: "Fuite agile", count: 0
    end
  end

  test "from the room, the window of the creature has its tabs: in play its hit points, its sheet the form" do
    sign_in @game_master
    goblin = @token.character
    place = "token-#{@token.id}"

    get edit_game_table_npc_path(@game_table, goblin, place:), headers: { "Turbo-Frame" => "npc_dialog" }

    assert_select "[role=tablist] [role=tab]", count: 3
    assert_select "[data-tabs-selected-index-value='0']"
    assert_select "#npc-window-panel-in_play[data-keeps-dialog-open]" do
      # − and +, then the hit points typed (game_rooms/vitals/_typed_hit_points)
      assert_select "form[action='#{game_table_npc_hit_points_path(@game_table, goblin)}']", count: 3
      assert_select "#npc-#{goblin.id}-stat-speed-value", text: "9"
      assert_select "h2", count: 0
    end
    assert_select "#npc-window-panel-sheet[class~='scripted:hidden']" do
      assert_select "form#npc-form[action='#{game_table_npc_path(@game_table, goblin, place:)}']"
    end
  end

  test "« Inventaire » of the card of its turn opens the window on what it carries" do
    sign_in @game_master
    goblin = @token.character

    get edit_game_table_npc_path(@game_table, goblin, place: "token-#{@token.id}", tab: "inventory"),
        headers: { "Turbo-Frame" => "npc_dialog" }

    assert_select "[data-tabs-selected-index-value='1']"
    assert_select "#npc-window-panel-inventory[data-keeps-dialog-open] turbo-frame#npc_inventory_#{goblin.id}"
  end

  test "a sheet refused in the window opens on its tab; out of the room, « Fiche » first, then « Inventaire »" do
    sign_in @game_master
    goblin = @token.character

    patch game_table_npc_path(@game_table, goblin, place: "token-#{@token.id}"),
          params: { npc: { name: "" } }, headers: { "Turbo-Frame" => "npc_dialog" }

    assert_response :unprocessable_content
    assert_select "[data-tabs-selected-index-value='2']"
    get edit_game_table_npc_path(@game_table, goblin), headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "[role=tablist] [role=tab]", count: 2
    assert_select "#npc-window-panel-in_play", count: 0
    assert_equal %w[npc-window-tab-sheet npc-window-tab-inventory], css_select("[role=tab]").pluck("id")
    assert_select "[data-tabs-selected-index-value='0'] #npc-window-panel-sheet form#npc-form"
    assert_select "#npc-window-panel-inventory turbo-frame#npc_inventory_#{goblin.id}"
    get new_game_table_npc_path(@game_table), headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "[role=tablist]", count: 0
  end

  test "from the panel « Personnages », the window finds the place of a creature on the board, or has its own" do
    sign_in @game_master
    goblin = @token.character
    bandit = @game_table.characters.create!(kind: :monster, name: "Bandit", sheet: GOBLIN_SHEET)

    get game_table_path(@game_table)
    assert_select "#game-room-npc-list a[href='#{edit_game_table_npc_path(@game_table, goblin, in_room: true)}']"
    get edit_game_table_npc_path(@game_table, goblin, in_room: true), headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "[role=tablist] [role=tab]", count: 3
    assert_select "form#npc-form[action='#{game_table_npc_path(@game_table, goblin, place: "token-#{@token.id}")}']"
    get edit_game_table_npc_path(@game_table, goblin, place: "character-#{goblin.id}"),
        headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "form#npc-form[action='#{game_table_npc_path(@game_table, goblin, place: "token-#{@token.id}")}']"
    get edit_game_table_npc_path(@game_table, bandit, in_room: true), headers: { "Turbo-Frame" => "npc_dialog" }
    assert_select "[role=tablist] [role=tab]", count: 3
    assert_select "#npc-window-panel-in_play" do
      # − and +, then the hit points typed (game_rooms/vitals/_typed_hit_points)
      assert_select "form[action='#{game_table_npc_hit_points_path(@game_table, bandit)}']", count: 3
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
