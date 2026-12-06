require "test_helper"
require "turbo/broadcastable/test_helper"

# A creature at 0 hit points is defeated (Character#defeated?, decision of Anthony, 5 December): its sheet is kept,
# folded under « Vaincus » at the foot of the NPCs and enemies, until the game master deletes it (« Supprimer les
# vaincus », GameTables::DefeatedNpcsController) or gives it hit points back
class DefeatedCreaturesTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  NPC_FIELDS = { "fields" => [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "section" => "Combat" }
  ] }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.update!(npc_fields: NPC_FIELDS)
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: { "hp" => hit_points(7) })
    @wolf = @game_table.characters.create!(kind: :monster, name: "Loup", sheet: { "hp" => hit_points(11) })
    @tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, @tavern).call
    @goblin_token = @tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
  end

  test "a creature is defeated at 0 hit points, a player's character never" do
    assert_not @goblin.defeated?

    @goblin.update!(sheet: { "hp" => hit_points(7, current: 0) })

    assert @goblin.defeated?
    assert_not @game_table.characters.create!(kind: :monster, name: "Ombre").defeated?
  end

  test "at 0 hit points the creature moves under « Vaincus » for the game master, and back once healed" do
    sign_in @game_master

    broadcasts = game_master_broadcasts { hurt_the_goblin(-7) }
    assert_includes broadcasts.map { |stream| stream["target"] }, "game-room-npc-list"
    get game_table_preparation_path(@game_table, tab: "npcs")
    assert_select "details", text: /Vaincus \(1\)/ do
      assert_select "li", text: /Gobelin/
    end

    broadcasts = game_master_broadcasts { hurt_the_goblin(2) }
    assert_includes broadcasts.map { |stream| stream["target"] }, "game-room-npc-list"
    get game_table_preparation_path(@game_table, tab: "npcs")
    assert_select "details", count: 0
  end

  test "at 0 hit points its token and its portrait in the strip show it down, at once" do
    sign_in @game_master

    broadcasts = game_master_broadcasts { hurt_the_goblin(-7) }

    tokens = broadcasts.find { |stream| stream["target"] == "game-room-board-tokens-game-master" }
    tokens_data = JSON.parse(tokens.at_css("[data-tokens]")["data-tokens"])
    assert tokens_data.find { |token| token["id"] == @goblin_token.id }["down"]
    strip = broadcasts.find { |stream| stream["target"] == "game-room-combat-strip" }
    assert strip.at_css("[data-down-mark]"), "the portrait of the goblin shows it down"
    assert strip.at_css("[aria-label='Gobelin, à terre']")
  end

  test "a player's character at 0 hit points is down, never defeated" do
    aria = @game_table.participations.find_by!(user: @player)
                      .create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria")
    # The template of the test declares no hit points for the players: the field of the creatures stands in for it
    aria.define_singleton_method(:hit_points_field) { NPC_FIELDS["fields"].first }
    aria.update_columns(sheet: { "hp" => hit_points(9, current: 0) })

    assert aria.down?
    assert_not aria.defeated?
  end

  test "a creature hurt without falling sends no list" do
    sign_in @game_master

    broadcasts = game_master_broadcasts { hurt_the_goblin(-3) }

    assert_not_includes broadcasts.map { |stream| stream["target"] }, "game-room-npc-list"
  end

  test "« Supprimer les vaincus » deletes the defeated with their tokens, and them alone" do
    @goblin.update!(sheet: { "hp" => hit_points(7, current: 0) })
    sign_in @game_master

    delete game_table_defeated_npcs_path(@game_table), as: :turbo_stream

    assert_response :ok
    assert_not Character.exists?(@goblin.id)
    assert_not BoardToken.exists?(@goblin_token.id)
    assert Character.exists?(@wolf.id)
  end

  test "« Supprimer les vaincus » from the game room sends what is left, never a reload; the preparation is refreshed" do
    @goblin.update!(sheet: { "hp" => hit_points(7, current: 0) })
    sign_in @game_master

    streams = capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE]) do
      delete game_table_defeated_npcs_path(@game_table), headers: { "X-Table-Language" => "1" }, as: :turbo_stream
    end
    assert_no_match "refresh", response.body
    targets = streams.map { |stream| stream["target"] }
    assert_includes targets, "game-room-npc-list"
    assert_includes targets, BoardTokensSender::GAME_MASTER_TOKENS_ID

    @wolf.update!(sheet: { "hp" => hit_points(11, current: 0) })
    delete game_table_defeated_npcs_path(@game_table), as: :turbo_stream
    assert_match "refresh", response.body
  end

  test "the bin of one defeated deletes it alone; a creature still standing is never deleted this way" do
    @goblin.update!(sheet: { "hp" => hit_points(7, current: 0) })
    @wolf.update!(sheet: { "hp" => hit_points(11, current: 0) })
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "form[action=?] input[name=npc_id][value=?]", game_table_defeated_npcs_path(@game_table), @goblin.id.to_s

    delete game_table_defeated_npcs_path(@game_table), params: { npc_id: @goblin.id }, as: :turbo_stream
    assert_not Character.exists?(@goblin.id)
    assert Character.exists?(@wolf.id)

    ogre = @game_table.characters.create!(kind: :monster, name: "Ogre", sheet: { "hp" => hit_points(30) })
    delete game_table_defeated_npcs_path(@game_table), params: { npc_id: ogre.id }, as: :turbo_stream
    assert Character.exists?(ogre.id)
  end

  test "a player cannot delete the defeated" do
    @goblin.update!(sheet: { "hp" => hit_points(7, current: 0) })
    sign_in @player

    delete game_table_defeated_npcs_path(@game_table)

    assert_response :not_found
    assert Character.exists?(@goblin.id)
  end

  private

  def hurt_the_goblin(delta)
    patch game_table_board_token_hit_points_path(@game_table, @goblin_token), params: { delta: }
  end

  def game_master_broadcasts(&)
    capture_turbo_stream_broadcasts([@game_table, GameTableChannel::GAME_MASTER_AUDIENCE], &)
  end

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end

  def hit_points(max, current: max)
    { "current" => current, "max" => max }
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username: username, password: TEST_PASSWORD, locale: "fr")
  end
end
