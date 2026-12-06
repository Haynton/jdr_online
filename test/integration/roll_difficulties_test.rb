require "test_helper"

# The difficulties offered in the window « Demander un jet » (RollRequests::Difficulties): the fields of the players'
# characters placed roll_difficulty, and the difficulties the texts of the creatures of the board write after the
# mark of the template
class RollDifficultiesTest < ActionDispatch::IntegrationTest
  SPELL_DC = { "key" => "spell_dc", "label" => "DD des sorts", "abbreviation" => "DD sorts", "type" => "number",
               "game_room" => ["roll_difficulty"], "at_creation" => false }.freeze
  NPC_FIELDS = { "fields" => [{ "key" => "actions", "label" => "Actions", "type" => "text" }] }.freeze

  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @player = User.create!(email: "joueur@example.com", username: "joueur", password: TEST_PASSWORD)
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"] << SPELL_DC
    sheet_template.character_fields["dice_rolls"] = { "checks" => { "sides" => 20, "difficulty_mark" => "DD" } }
    sheet_template.npc_fields = NPC_FIELDS
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Aria",
                                    sheet: { "spell_dc" => 13 })
    put_a_goblin_on_the_board
  end

  test "the game master is offered the DC of each character and those written by the creatures of the board" do
    sign_in @game_master

    get game_table_roll_difficulties_path(@game_table)

    assert_response :ok
    assert_select "button[data-difficulty='13'][aria-label='Aria · DD des sorts 13']"
    assert_select "button[data-difficulty='12'][aria-label='Gobelin · DD 12']"
    assert_select "button[data-difficulty='15'][aria-label='Gobelin · DD 15']"
    assert_select "button[data-difficulty]", count: 3
    assert_select "button[data-difficulty='13'][data-offer-name='Aria']"
  end

  test "the window loads them in its frame, each time it opens" do
    sign_in @game_master

    get game_table_path(@game_table)

    assert_select "turbo-frame##{RollRequestDialogHelper::DIFFICULTIES_FRAME}[data-src=?]",
                  game_table_roll_difficulties_path(@game_table)
  end

  test "the turn card of a creature puts in the window the one DC its texts write, none when they write several" do
    helpers = ApplicationController.helpers
    fighter = Data.define(:side, :character)
    lone = @game_table.characters.create!(kind: :monster, name: "Ombre", sheet: { "actions" => "Toucher : DD 14." })

    assert_equal 14, helpers.roll_request_opener_difficulty(@game_table, fighter.new(:enemy, lone))
    assert_nil helpers.roll_request_opener_difficulty(@game_table, fighter.new(:enemy, @goblin))
    assert_nil helpers.roll_request_opener_difficulty(@game_table, fighter.new(:player, lone))
  end

  test "a player gets nothing" do
    sign_in @player

    get game_table_roll_difficulties_path(@game_table)

    assert_response :not_found
  end

  private

  def put_a_goblin_on_the_board
    @goblin = @game_table.characters.create!(
      kind: :monster, name: "Gobelin",
      sheet: { "actions" => "Filet. Jet de sauvegarde de Dextérité : DD 12. Cri : DD 15, puis DD 12." }
    )
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
  end
end
