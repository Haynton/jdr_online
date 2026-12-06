require "test_helper"

# The Martial Arts of the monk (ChoiceEffects::MartialArts, Anthony's bug 11 of 6 December), read by
# CharacterSheets::WeaponAttacks
class MartialArtsTest < ActiveSupport::TestCase
  SPEAR = { "damage_dice" => "1d6", "training" => "simple-weapons" }.freeze

  setup do
    snapshot = { "character_fields" => { "fields" => WeaponAttacksTest::FIELDS.deep_dup,
                                         "weapon_attacks" => WeaponAttacksTest::SETTINGS },
                 "level_thresholds" => [{ "level" => 1, "experience" => 0, "proficiency_bonus" => 2 }] }
    @game_table = GameTable.create!(name: "Le Monastère", template_snapshot: snapshot)
    player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    @character = @game_table.characters.create!(kind: :pc, participation: participation, name: "Lin",
                                                sheet: { "class" => "Guerrier", "level" => 1, "strength" => 16,
                                                         "dexterity" => 14 })
    become_a_monk
  end

  test "a monk without armour nor shield attacks with Dexterity and rolls the die of the Martial Arts when bigger" do
    hold("Lance", SPEAR)
    hold("Dague", { "damage_dice" => "1d4", "finesse" => true, "training" => "simple-weapons" })
    hold("Bâton", { "damage_dice" => "1d6", "versatile_dice" => "1d8", "training" => "simple-weapons" })

    assert_equal [{ "name" => "Lance", "to_hit" => 5, "damage" => "1d6+3" },
                  { "name" => "Dague", "to_hit" => 5, "damage" => "1d6+3" },
                  { "name" => "Bâton", "to_hit" => 5, "damage" => "1d6+3" },
                  { "name" => "Bâton, à deux mains", "to_hit" => 5, "damage" => "1d8+3" }], attacks_without_types
  end

  test "the die of the Martial Arts grows with the level of the monk, in the class it multiclassed into too" do
    snapshot = @game_table.template_snapshot.deep_dup
    snapshot["character_fields"]["multiclassing"] = { "class_from" => "class" }
    snapshot["character_fields"]["fields"].find { |field| field["key"] == "level" }["from_table"] = "starting_level"
    @game_table.update!(template_snapshot: snapshot)
    hold("Lance", SPEAR)
    become_a_fighter_and_monk(level: 5)
    assert_equal "1d6+3", attacks.first["damage"]

    become_a_fighter_and_monk(level: 6)
    assert_equal "1d8+3", attacks.first["damage"]
  end

  test "no Martial Arts in armour, with a shield, with a weapon out of their list or shot from afar" do
    hold("Lance", SPEAR)
    hold("Épée longue", WeaponAttacksTest::LONGSWORD.except("versatile_dice"))
    hold("Arc court", { "damage_dice" => "1d4", "ranged" => true, "training" => "simple-weapons" })
    assert_equal ["1d6+3", "1d8 tranchants", "1d4+3"], attacks.pluck("damage")

    hold("Bouclier", { "armor_bonus" => 2 })
    assert_equal "1d6", attacks.first["damage"]
  end

  test "without a weapon, a monk strikes with the die of the Martial Arts, and again for a bonus action" do
    give_the_unarmed_strike

    # Without a name for its type of damage in the template, its key
    strike = { "name" => "Frappe à mains nues", "to_hit" => 5, "damage_kind" => "bludgeoning",
               "damage" => "1d6+3 bludgeoning" }
    assert_equal [strike, strike.merge("name" => "Frappe à mains nues, action bonus", "turn_action" => "bonus_action")],
                 attacks_without_types
  end

  test "anyone else strikes unarmed for 1 plus the modifier of Strength, without dice nor a second strike" do
    give_the_unarmed_strike
    @character.update!(sheet: @character.sheet.merge("class" => "Guerrier", "strength" => 16))

    assert_equal [{ "name" => "Frappe à mains nues", "to_hit" => 5, "damage_kind" => "bludgeoning",
                    "damage" => "4 bludgeoning", "damage_flat" => 4 }], attacks_without_types
  end

  private

  def give_the_unarmed_strike
    snapshot = @game_table.template_snapshot.deep_dup
    fields = snapshot["character_fields"]
    fields["weapon_attacks"] = fields["weapon_attacks"].merge(
      "unarmed_strike" => { "name" => "Frappe à mains nues", "damage" => 1, "damage_type" => "bludgeoning" }
    )
    fields["turn_actions"] = [{ "key" => "bonus_action", "label" => "Action bonus" }]
    fields["fields"].first["effects"]["Moine"]["martial_arts"]["bonus_strike_action"] = "bonus_action"
    @game_table.update!(template_snapshot: snapshot)
  end

  # A monk of Strength 10 and Dexterity 16, with the Martial Arts of the template (a d6, then a d8 from level 5)
  def become_a_monk
    martial_arts = { "weapons" => %w[simple-weapons shortswords], "ability" => "dexterity",
                     "dice" => ([6] * 4) + ([8] * 6) + ([10] * 6) + ([12] * 4) }
    snapshot = @game_table.template_snapshot.deep_dup
    class_field = snapshot["character_fields"]["fields"].first
    class_field["options"] += ["Moine"]
    class_field["effects"]["Moine"] = { "training" => %w[simple-weapons shortswords], "martial_arts" => martial_arts }
    @game_table.update!(template_snapshot: snapshot)
    @character.update!(sheet: @character.sheet.merge("class" => "Moine", "strength" => 10, "dexterity" => 16))
  end

  # A fighter at level 1, a monk at every level after
  def become_a_fighter_and_monk(level:)
    @character.update!(sheet: @character.sheet.merge("class" => "Guerrier", "level" => level),
                       multiclass_levels: (2..level).to_h { |monk_level| [monk_level.to_s, "Moine"] })
  end

  def hold(name, properties)
    @character.inventory_items.create!(name: name, properties: properties, equipped: true)
  end

  def attacks
    CharacterSheets::WeaponAttacks.new(@character.reload).call
  end

  def attacks_without_types
    attacks.map { |line| line.except("damage_type", "ability") }
  end
end
