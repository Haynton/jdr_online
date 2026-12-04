require "test_helper"

# A weapon attack of a player on their turn (decisions of 4 December): the window « Attaquer » lists the weapons held
# and the creatures each reaches (TurnAttacks::Targets); the server rolls, takes the hit points of a creature hit and
# spends the action of the turn (TurnAttacks::WeaponAttack, GameTables::BoardTokens::WeaponAttacksController)
class TurnWeaponAttacksTest < ActionDispatch::IntegrationTest
  # The faces the dice give, in order: never a random roll in these tests
  class FixedDice
    def initialize(*faces)
      @faces = faces
    end

    def rand(_range)
      @faces.shift
    end
  end

  RULES = { "melee_ability" => "strength", "ranged_ability" => "dexterity", "turn_action" => "action",
            "long_range_mode" => "disadvantage", "critical_hit" => 20, "critical_miss" => 1 }.freeze
  CHARACTER_FIELDS = {
    "fields" => [{ "key" => "strength", "label" => "Force", "type" => "ability", "modifier" => "half_above_ten" },
                 { "key" => "dexterity", "label" => "Dextérité", "type" => "ability", "modifier" => "half_above_ten" }],
    "grid" => { "cell_length" => 1.5, "unit" => "m" },
    "turn_actions" => [{ "key" => "action", "label" => "Action" }],
    "dice_rolls" => { "modes" => [{ "key" => "disadvantage", "label" => "Désavantage", "dice" => 2,
                                    "keep" => "lowest" }] },
    "weapon_attacks" => RULES
  }.freeze
  NPC_FIELDS = { "fields" => [
    { "key" => "armor_class", "label" => "CA", "type" => "number", "game_room" => ["defense"] },
    { "key" => "hp", "label" => "PV", "type" => "resource", "receives_damage" => true }
  ] }.freeze

  setup do
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, template_snapshot: {
                                      "character_fields" => CHARACTER_FIELDS, "npc_fields" => NPC_FIELDS
                                    })
    @game_table.participations.create!(user: @game_master, role: :game_master)
    build_the_board
  end

  test "the window lists the weapons held and the creatures, nearest first, with how each weapon reaches them" do
    start_the_turns
    sign_in @player

    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)

    assert_response :ok
    assert_select "label", text: /Hache.*\+3 · 1d8\+3 tranchants · Corps à corps 1,5 m/m
    assert_select "label", text: %r{Arc court.*24/96 m}m
    assert_select "[data-line='0'] label", count: 2 do |labels|
      assert_match(/Gobelin\s.*1,5 m · À portée/m, labels.first.text)
      assert_match(/Gobelin 2.*45 m · Hors de portée/m, labels.last.text)
    end
    assert_select "[data-line='1'] label", text: /Gobelin 2.*45 m · Longue portée : désavantage/m
    assert_select "#turn-attack-0-target-#{@far_goblin.id}[disabled]"
  end

  test "a hit takes the hit points of the creature and spends the action; a second attack is refused" do
    start_the_turns
    sign_in @player

    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id },
                                                                              as: :turbo_stream

    assert_response :ok
    line = @game_table.chat_messages.last
    assert_includes %w[weapon_attack_hit weapon_attack_critical weapon_attack_missed], line.event_key
    taken = line.event_params["hit_points_taken"]
    assert_equal 10 - taken, @goblin.reload.hit_points["current"]
    assert_equal ["action"], @grom_token.reload.turn_actions_spent

    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id },
                                                                              as: :turbo_stream
    assert_response :unprocessable_content
    assert_equal 1, @game_table.chat_messages.where(event_key: line.event_key).count
  end

  test "a creature out of reach, out of its turn, or the game master: no attack" do
    start_the_turns
    sign_in @player
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token),
         params: { line: 0, target: @far_goblin.id }
    assert_response :unprocessable_content
    assert_empty @grom_token.reload.turn_actions_spent

    sign_in @game_master
    get new_game_table_board_token_weapon_attack_path(@game_table, @grom_token)
    assert_response :not_found

    @game_table.turn_by_turn.update!(current_board_token: @goblin)
    sign_in @player
    post game_table_board_token_weapon_attack_path(@game_table, @grom_token), params: { line: 0, target: @goblin.id }
    assert_response :unprocessable_content
    assert_equal 10, @goblin.reload.hit_points["current"]
  end

  test "the armour class decides; a 20 always hits with its dice twice, a 1 always misses" do
    start_the_turns

    attack(FixedDice.new(9, 4)) # 9 + 3 = 12, the goblin's armour class: hit, 4 + 3 damage
    assert_equal ["weapon_attack_hit", 7], last_outcome
    attack(FixedDice.new(20, 4, 5)) # critical: 1d8 twice
    assert_equal ["weapon_attack_critical", 12], last_outcome
    attack(FixedDice.new(8)) # 8 + 3 = 11
    assert_equal ["weapon_attack_missed", 0], last_outcome
    @goblin.update!(sheet: @goblin.sheet.merge("armor_class" => 30, "hp" => { "current" => 10, "max" => 10 }))
    attack(FixedDice.new(20, 1, 1)) # beyond any total, still a hit
    assert_equal ["weapon_attack_critical", 5], last_outcome
  end

  test "at long range the template's mode rolls two dice and keeps the lowest" do
    start_the_turns

    TurnAttacks::WeaponAttack.new(@grom_token, 1, @far_goblin.id, random: FixedDice.new(18, 3)).call

    line = @game_table.chat_messages.last
    assert_equal "weapon_attack_missed", line.event_key
    assert_equal 3 + 2, line.event_params["to_hit"]
    assert line.event_params["long_range"]
  end

  private

  def build_the_board
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin",
                                            sheet: { "armor_class" => 12, "hp" => { "current" => 10, "max" => 10 } })
    hall = build_the_hall
    @grom_token = hall.board_tokens.create!(character: build_grom, column: 1, row: 1, hidden: false)
    @goblin = hall.board_tokens.create!(character: goblin, column: 2, row: 2, hidden: false)
    @far_goblin = hall.board_tokens.create!(character: goblin, column: 31, row: 1, hidden: false, number: 2)
  end

  # An axe in melee, a short bow that shoots 24 m, 96 m at long range
  def build_grom
    participation = @game_table.participations.create!(user: @player, role: :player)
    grom = @game_table.characters.create!(kind: :pc, participation:, status: :complete, name: "Grom",
                                          sheet: { "strength" => 16, "dexterity" => 14 })
    grom.inventory_items.create!(name: "Hache", equipped: true,
                                 properties: { "damage_dice" => "1d8", "damage_type" => "tranchants" })
    grom.inventory_items.create!(name: "Arc court", equipped: true, properties: {
                                   "damage_dice" => "1d6", "ranged" => true, "range_normal" => 24, "range_long" => 96
                                 })
    grom
  end

  def build_the_hall
    floors = (0..39).to_a.product((0..39).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    hall = @game_table.game_maps.create!(name: "Salle", columns: 40, rows: 40,
                                         layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors))
    BoardMapChanger.new(@game_table, hall).call
    hall
  end

  def start_the_turns
    [@grom_token, @goblin, @far_goblin].each_with_index { |token, position| token.update!(turn_position: position) }
    @game_table.create_turn_by_turn!(status: :running, current_board_token: @grom_token)
  end

  # A new action for each attack: the rolls only are checked here
  def attack(dice)
    @grom_token.update!(turn_actions_spent: [])
    TurnAttacks::WeaponAttack.new(@grom_token.reload, 0, @goblin.id, random: dice).call
  end

  def last_outcome
    line = @game_table.chat_messages.last
    [line.event_key, line.event_params["damage"]]
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, password: TEST_PASSWORD, locale: "fr")
  end
end
