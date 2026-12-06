require "test_helper"

# The card of a player in the middle of the bottom of the room while no turn by turn runs (game_rooms/_story_card,
# decision of 4 December): their character, the rest of the party half on each side; the strip of the fighters for
# the game master and during the turn by turn
class StoryCardTest < ActionDispatch::IntegrationTest
  HIT_POINTS = { "key" => "hp", "label" => "Points de vie", "abbreviation" => "PV", "type" => "resource",
                 "at_creation" => false, "receives_damage" => true, "section" => "Combat" }.freeze
  INSPIRATION = { "key" => "inspiration", "label" => "Inspiration héroïque", "type" => "boolean",
                  "at_creation" => false, "section" => "Combat" }.freeze
  # Two values of « Ma fiche »: the speed the grid moves by, shown on the card too, and the initiative, left there
  SPEED = { "key" => "speed", "label" => "Vitesse", "abbreviation" => "VIT.", "type" => "number",
            "at_creation" => false, "section" => "Combat", "game_room" => ["quick_stat"] }.freeze
  INITIATIVE = { "key" => "initiative", "label" => "Initiative", "type" => "number", "at_creation" => false,
                 "section" => "Combat", "game_room" => ["quick_stat"] }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    sheet_template.character_fields["fields"] += [HIT_POINTS, INSPIRATION, SPEED, INITIATIVE]
    sheet_template.character_fields["grid"] = { "cell_length" => 1.5, "unit" => "m", "speed_from" => "speed" }
    sheet_template.save!
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template:,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: @game_master, role: :game_master)
    @aria = create_character(@player, "Aria")
    %w[Brom Cora Dag].each { |name| create_character(create_user(name.downcase), name) }
  end

  test "in the narration a player sees their card in the middle, the party around it" do
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-combat-strip" do
      assert_select "#game-room-story-card h2", text: "Aria"
      assert_select "#game-room-story-card button[data-panel-id='game-room-panel-character']"
      assert_select "#game-room-story-card a[data-panel-id='game-room-panel-character']"
      assert_select "#game-room-story-card a[aria-label=Inventaire][data-game-room-panels-tab-param='game-room-panel-inventory']"
      assert_select "#character-#{@aria.id}-story-stats"
      assert_select "ol[data-party-fit-target=list]", count: 2
      assert_select "[data-party-fit-target=more][hidden] button[aria-controls]", count: 2
      assert_select "ol:first-of-type [title=Brom]"
      assert_select "ol[data-controller=scroll-to-end]", count: 1
      assert_select "ol[data-controller=scroll-to-end] [title=Brom]"
      assert_select "ol:last-of-type [title=Cora]"
      assert_select "ol:last-of-type [title=Dag]"
      assert_select "ol[data-party-fit-target=list] [title=Aria]", count: 0
    end
  end

  test "the settings and the way out are in the small island at the top left, never on the card" do
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-exits button[data-game-room-panels-target=settingsOpener]", count: 1
    assert_select "#game-room-exits form[data-game-room-panels-target=leaveForm]", count: 1
    assert_select "#game-room-story-card [data-game-room-panels-target=settingsOpener]", count: 0
    assert_select "#game-room-story-card form[data-game-room-panels-target=leaveForm]", count: 0
  end

  test "beside the name, neither the speed (« Déplacement » says it on their turn) nor the other values" do
    @aria.update!(sheet: @aria.sheet.merge("speed" => 9, "initiative" => 2))
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#character-#{@aria.id}-story-stats" do
      assert_select "[title=Vitesse]", count: 0
      assert_select "[title=Initiative]", count: 0
    end
  end

  test "around the card, the players only: never a creature of the board" do
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin")
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, tavern).call
    tavern.board_tokens.create!(character: goblin, column: 1, row: 1, hidden: false)
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-story-card", count: 1
    assert_select "#game-room-combat-strip [data-side=enemy]", count: 0
    assert_select "#game-room-combat-strip [title=Gobelin]", count: 0
  end

  test "its hit points green above half, red at half or under, and the inspiration under the name once granted" do
    @aria.update!(sheet: @aria.sheet.merge("hp" => { "current" => 9, "max" => 10 }))
    sign_in @player

    get game_table_path(@game_table)
    assert_select "#character-#{@aria.id}-story-stats dd.text-health", text: "9"
    assert_select "#character-#{@aria.id}-story-badges", text: ""

    @aria.update!(sheet: @aria.sheet.merge("hp" => { "current" => 5, "max" => 10 }, "inspiration" => true))
    get game_table_path(@game_table)
    assert_select "#character-#{@aria.id}-story-stats dd.text-error-ink", text: "5"
    assert_select "#character-#{@aria.id}-story-badges", text: "Inspiration héroïque"
  end

  test "its concentration beside its numbers, a click ends it, never a line that makes the card taller" do
    @aria.update!(concentration_spell: "Bénédiction")
    sign_in @player

    get game_table_path(@game_table)

    assert_select "#game-room-story-card #character-#{@aria.id}-concentration-badge form[action=?] button[title=?]",
                  game_table_character_vital_concentration_path(@game_table, @aria), "Concentration : Bénédiction"
    assert_select "#game-room-story-card #character-#{@aria.id}-concentration", count: 0
  end

  test "the turn by turn brings the strip back; the game master always has it" do
    @game_table.create_turn_by_turn!(status: :preparing)
    sign_in @player
    get game_table_path(@game_table)
    assert_select "#game-room-story-card", count: 0
    assert_select "#game-room-combat-strip [role=group]"

    @game_table.turn_by_turn.destroy!
    sign_in @game_master
    get game_table_path(@game_table)
    assert_select "#game-room-story-card", count: 0
  end

  private

  def create_character(user, name)
    @game_table.participations.create!(user:, role: :player)
               .create_character!(game_table: @game_table, kind: :pc, status: :complete, name:)
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
