# The table of the tests of a weapon attack on a turn and of its undo from the feed (TurnAttacks::WeaponAttack,
# FeedUndos::WeaponAttack): a game master, Grom with an axe and a short bow on a hall of 40 × 40 cells, a goblin beside
# him and another 45 m away, and dice that give the faces asked
module TurnAttackBoard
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

  # The table, its game master, the board and its tokens (@grom_token, @goblin, @far_goblin)
  def build_the_table
    @game_master = create_user("maitre")
    @player = create_user("joueur")
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, template_snapshot: {
                                      "character_fields" => CHARACTER_FIELDS, "npc_fields" => NPC_FIELDS
                                    })
    @game_table.participations.create!(user: @game_master, role: :game_master)
    build_the_board
  end

  def build_the_board
    goblin = @game_table.characters.create!(kind: :monster, name: "Gobelin",
                                            sheet: { "armor_class" => 12, "hp" => { "current" => 10, "max" => 10 } })
    hall = build_the_hall
    @grom_token = hall.board_tokens.create!(character: build_grom, column: 1, row: 1, hidden: false)
    @goblin = hall.board_tokens.create!(character: goblin, column: 2, row: 2, hidden: false)
    @far_goblin = hall.board_tokens.create!(character: creature_like(goblin), column: 31, row: 1, hidden: false,
                                            number: 2)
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

  # « Lancer les dégâts » after a hit (TurnAttacks::WeaponDamage), with the dice left of the attack: its line, complete
  # The player attacks then rolls the damage of a hit, both from the same dice
  def attack_and_roll_damage(token, line_index, target_id, dice)
    roll_the_damage(TurnAttacks::WeaponAttack.new(token, line_index, target_id, random: dice).call, dice)
  end

  def roll_the_damage(result, dice = Random.new)
    line = result.chat_message
    return line unless line.event_params["damage_pending"]

    attacker = BoardToken.find(line.event_params["attacker_token_id"])
    TurnAttacks::WeaponDamage.new(attacker, line.id, random: dice).call.chat_message
  end

  def create_user(username)
    User.create!(email: "#{username}@example.com", username:, locale: "fr",
                 password: ActiveSupport::TestCase::TEST_PASSWORD)
  end
end
