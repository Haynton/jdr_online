require "test_helper"

# A roll asked by the game master of creatures of the board too (« Demander un jet », RollRequests::Sender): their dice
# rolled by the server at once, with what their sheet has for the field (RollRequests::CreatureModifier), their results
# for the game master alone, in their follow-up with the players
class RollRequestCreaturesTest < ActionDispatch::IntegrationTest
  CHARACTER_FIELDS = [
    { "key" => "dexterity", "label" => "Dextérité", "type" => "ability", "modifier" => "half_above_ten",
      "min" => 1, "max" => 30, "at_creation" => false, "section" => "Caractéristiques" },
    { "key" => "dexterity_save", "label" => "Sauvegarde de Dextérité", "type" => "bonus", "based_on" => "dexterity",
      "at_creation" => false, "section" => "Jets de sauvegarde" },
    { "key" => "stealth", "label" => "Discrétion", "type" => "bonus", "based_on" => "dexterity",
      "at_creation" => false, "section" => "Compétences" },
    { "key" => "acrobatics", "label" => "Acrobaties", "type" => "bonus", "based_on" => "dexterity",
      "at_creation" => false, "section" => "Compétences" }
  ].freeze
  NPC_FIELDS = { "fields" => [
    { "key" => "hp", "label" => "Points de vie", "type" => "resource", "receives_damage" => true,
      "section" => "Combat" },
    { "key" => "dexterity", "label" => "Dextérité", "abbreviation" => "DEX", "type" => "ability", "min" => 1,
      "max" => 30, "modifier" => "half_above_ten", "section" => "Caractéristiques" },
    { "key" => "skills", "label" => "Compétences", "type" => "text", "short" => true, "section" => "Compétences" }
  ] }.freeze

  setup do
    @game_master = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"].concat(CHARACTER_FIELDS)
    sheet_template.character_fields["dice_rolls"] = { "checks" => { "sides" => 20 } }
    sheet_template.npc_fields = NPC_FIELDS
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_master_participation = @game_table.participations.create!(user: @game_master, role: :game_master)
    @goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin",
                                             sheet: { "hp" => { "current" => 7, "max" => 7 }, "dexterity" => 14,
                                                      "skills" => "Discrétion +6 ; jets de sauvegarde : Dex +4" })
    @kept_aside = @game_table.characters.create!(kind: :monster, name: "Ogre", sheet: { "dexterity" => 8 })
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10, layout: room_layout)
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: @goblin, column: 1, row: 1)
  end

  test "a creature answers with its save, its skill or its ability, as its sheet writes them" do
    modifiers = %w[dexterity_save stealth acrobatics dexterity].to_h do |key|
      [key, RollRequests::CreatureModifier.new(@goblin, @game_table.character_sheet_fields.find { |field| field["key"] == key }).value]
    end

    assert_equal({ "dexterity_save" => 4, "stealth" => 6, "acrobatics" => 2, "dexterity" => 2 }, modifiers)
  end

  test "the window offers the creatures of the board only" do
    sign_in @game_master

    get game_table_roll_creatures_path(@game_table)

    assert_select "input[name='roll_request[character_ids][]'][value='#{@goblin.id}']"
    assert_select "input[name='roll_request[character_ids][]'][value='#{@kept_aside.id}']", count: 0
  end

  test "two creatures of the same name are told apart by the number of their token, as on the board" do
    second = @game_table.characters.create!(kind: :monster, name: "Gobelin", sheet: { "dexterity" => 12 })
    @game_table.board_game_map.board_tokens.create!(character: second, column: 2, row: 1, number: 2)
    sign_in @game_master

    get game_table_roll_creatures_path(@game_table)

    assert_select "label", text: /Gobelin\s*\z/, count: 1
    assert_select "label", text: /Gobelin 2/, count: 1
  end

  test "the server rolls a creature asked at once, for the game master alone, against the difficulty" do
    sign_in @game_master

    post game_table_roll_requests_path(@game_table),
         params: { roll_request: { field_key: "dexterity_save", difficulty: 1, character_ids: [@goblin.id] } },
         as: :turbo_stream

    assert_response :success
    answer = @game_table.roll_requests.last.answers.sole
    assert answer.rolled?
    assert_equal :success, answer.outcome
    line = @game_table.chat_messages.find_by!(event_key: "roll_answered")
    assert line.game_master_only?
    assert_equal "Gobelin", line.event_params["character"]
    assert_equal 4, line.event_params["bonus"]
    assert_nil @game_table.chat_messages.find_by(event_key: "roll_asked"), "no line to the table for creatures alone"
  end

  test "the follow-up of the game master names the creature with its result" do
    request = RollRequests::Sender.new(@game_master_participation,
                                       { field_key: "dexterity_save", difficulty: 40, character_ids: [@goblin.id] }).call
    sign_in @game_master

    get game_table_path(@game_table)

    assert_select "##{RollRequestsHelper::TRACKER_ID} li", text: /Gobelin\s*#{request.answers.sole.total}\s*Échec/
  end

  test "a creature away from the board or of another table is not asked" do
    assert_raises(RollRequests::Sender::InvalidRequest) do
      RollRequests::Sender.new(@game_master_participation,
                               { field_key: "dexterity_save", character_ids: [@kept_aside.id] }).call
    end
  end

  private

  def room_layout
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    MapTemplate::BLANK_LAYOUT.merge("floors" => floors)
  end
end
