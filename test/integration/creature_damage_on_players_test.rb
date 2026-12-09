require "test_helper"
require "turbo/broadcastable/test_helper"

# The damage of a creature taken from the hit points of the player's character it hits (decision of Anthony,
# 5 December; TurnAttacks::DamageTaken): its temporary hit points first, its resistances applied, its new hit points
# sent to the whole table, the game master giving them back from the feed (FeedUndos::CreatureDamage)
class CreatureDamageOnPlayersTest < ActionDispatch::IntegrationTest
  include TurnAttackBoard
  include Turbo::Broadcastable::TestHelper

  ATTACKS = [{ "name" => "Cimeterre", "to_hit" => 4, "damage" => "1d6+2 tranchants", "damage_type" => "slashing" }].freeze

  setup do
    build_the_table
    give_grom_hit_points
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => ATTACKS))
    sign_in @game_master
  end

  test "the damage rolled against Grom comes off his hit points, sent to the whole table" do
    broadcasts = capture_turbo_stream_broadcasts(@game_table) { roll_the_damage }

    assert_response :ok
    line = @game_table.chat_messages.find_by!(event_key: "creature_damage_dealt")
    damage = line.event_params["total"]
    assert_equal [damage, damage, 0], line.event_params.values_at("damage", "hit_points_taken",
                                                                  "temporary_hit_points_taken")
    assert_equal 20 - damage, grom.hit_points["current"]
    assert line.game_master_only?
    assert(broadcasts.any? { |stream| stream["targets"] == "#character-#{grom.id}-hit-points" })
    assert_select "turbo-stream[target=creature-attack-roll] p[role=status]", text: /Grom perd #{damage} PV/

    told = @game_table.chat_messages.find_by!(event_key: TurnAttacks::CreatureAttackTold::STRUCK)
    assert_not told.game_master_only?
    assert_equal [damage, line.id], told.event_params.values_at("damage", "told_line_id")
    assert_not told.event_params.key?("notation")
  end

  test "his temporary hit points go first, and his resistance halves the damage" do
    # The smallest roll, 3, still leaves 1 once halved: the temporary hit point always goes
    grom.update!(sheet: grom.sheet.merge("temp_hp" => { "current" => 1, "max" => 1 }, "resistances" => ["slashing"]))

    roll_the_damage

    line = @game_table.chat_messages.find_by!(event_key: "creature_damage_dealt")
    rolled = line.event_params["total"]
    assert_equal [rolled / 2, ["resistance"], rolled],
                 line.event_params.values_at("damage", "defenses", "rolled_damage")
    assert_equal [(rolled / 2) - 1, 1], line.event_params.values_at("hit_points_taken", "temporary_hit_points_taken")
    assert_equal 0, grom.temporary_hit_points
  end

  test "an attack saved without its type is read from its damage, and the resistance still halves it" do
    untyped = ATTACKS.map { |attack| attack.except("damage_type") }
    @goblin.character.update!(sheet: @goblin.character.sheet.merge("attacks" => untyped))
    grom.update!(sheet: grom.sheet.merge("resistances" => ["slashing"]))

    roll_the_damage

    line = @game_table.chat_messages.find_by!(event_key: "creature_damage_dealt")
    assert_equal [line.event_params["total"] / 2, ["resistance"]], line.event_params.values_at("damage", "defenses")
  end

  test "the game master undoes it: Grom gets back his hit points and his temporary hit points" do
    grom.update!(sheet: grom.sheet.merge("temp_hp" => { "current" => 2, "max" => 2 }))
    roll_the_damage
    line = @game_table.chat_messages.find_by!(event_key: "creature_damage_dealt")
    assert FeedUndos.offered?(line)

    post game_table_chat_message_undoing_path(@game_table, line), as: :turbo_stream

    assert_response :ok
    assert line.reload.undone?
    assert @game_table.chat_messages.find_by!(event_key: TurnAttacks::CreatureAttackTold::STRUCK).undone?
    assert_equal [20, 2], [grom.hit_points["current"], grom.temporary_hit_points]
  end

  test "a companion of Grom loses the hit points of its sheet, sent to the game master" do
    wolf = @game_table.characters.create!(kind: :companion, name: "Loup", owner_character: grom,
                                          sheet: { "armor_class" => 13, "hp" => { "current" => 11, "max" => 11 } })
    wolf_token = @grom_token.game_map.board_tokens.create!(character: wolf, column: 3, row: 2, hidden: false)

    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part: "damage", target: wolf_token.id, from: "window" }, as: :turbo_stream

    damage = @game_table.chat_messages.find_by!(event_key: "creature_damage_dealt").event_params["damage"]
    assert_equal 11 - damage, wolf.reload.sheet["hp"]["current"]
  end

  test "a creature without a target only rolls its damage" do
    post game_table_board_token_attack_roll_path(@game_table, @goblin), params: { attack: 0, part: "damage" }

    assert_equal "creature_damage_rolled", @game_table.chat_messages.last.event_key
    assert_equal 20, grom.hit_points["current"]
  end

  private

  def grom
    @grom_token.character.reload
  end

  def roll_the_damage
    post game_table_board_token_attack_roll_path(@game_table, @goblin),
         params: { attack: 0, part: "damage", target: @grom_token.id, from: "window" }, as: :turbo_stream
  end

  def give_grom_hit_points
    @game_table.update!(template_snapshot: { "character_fields" => character_fields_with_hit_points,
                                             "npc_fields" => npc_fields_with_attacks })
    @grom_token.character.update!(sheet: @grom_token.character.sheet.merge("hp" => { "current" => 20, "max" => 20 }))
  end

  def character_fields_with_hit_points
    fields = CHARACTER_FIELDS["fields"] + [
      { "key" => "hp", "label" => "PV", "type" => "resource", "receives_damage" => true },
      { "key" => "temp_hp", "label" => "PV temp.", "type" => "resource", "absorbs_damage_for" => "hp" },
      { "key" => "resistances", "label" => "Résistances", "type" => "picks", "options" => ["slashing"],
        "damage_defense" => "resistance" }
    ]
    CHARACTER_FIELDS.merge("fields" => fields)
  end

  def npc_fields_with_attacks
    { "fields" => NPC_FIELDS["fields"] + [{ "key" => "attacks", "label" => "Attaques", "type" => "attacks",
                                            "damage_types" => ["slashing"], "damage_type_labels" => ["tranchant"] }] }
  end
end
