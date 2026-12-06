require "test_helper"

# The fighting style and the weapon masteries a class gives at a level, the kinds of weapons it offers (by category or
# by kind, melee only for a barbarian), the server refusing more, and their effects on the attacks
class WeaponMasteriesTest < ActiveSupport::TestCase
  setup do
    @game_table = GameTable.create!(name: "La Crypte", template_snapshot: WeaponMasteryTemplate.snapshot)
    WeaponMasteryTemplate.add_weapons(@game_table)
    player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    @character = @game_table.characters.create!(kind: :pc, participation: participation, name: "Brunhild",
                                                sheet: { "class" => "Guerrier", "strength" => 14, "dexterity" => 14 })
  end

  test "a class offers its count of kinds, those it is trained in, melee only for a barbarian, and its styles" do
    choices = @character.weapon_mastery_choices
    assert_equal [2, %w[daggers longbows longswords]], [choices.allowed_count, choices.offered_kinds.map(&:key).sort]
    assert_equal %w[archery defense], choices.offered_styles.map(&:key)
    assert_equal ["Épées longues", "Sape", "Désavantage."],
                 choices.offered_kinds.find { |kind| kind.key == "longswords" }.to_h.values_at(:label, :mastery, :rule)

    @character.sheet = @character.sheet.merge("class" => "Barbare")
    assert_equal %w[daggers longswords], @character.weapon_mastery_choices.offered_kinds.map(&:key).sort

    @character.sheet = @character.sheet.merge("class" => "Magicien")
    assert_not_predicate @character.weapon_mastery_choices, :offered?
  end

  test "the server refuses more kinds than the class gives, a kind or a style it does not offer" do
    @character.choose_weapon_masteries("defense", %w[longswords longbows daggers])
    assert @character.tap(&:validate).errors.of_kind?(:weapon_masteries, :too_many)

    @character.sheet = @character.sheet.merge("class" => "Magicien")
    @character.choose_weapon_masteries("archery", ["longswords"])
    errors = @character.tap(&:validate).errors
    assert errors.of_kind?(:fighting_style, :not_offered)
    assert errors.of_kind?(:weapon_masteries, :not_offered)
  end

  test "Archery adds 2 to a ranged weapon, and a kind mastered names its property on the attack" do
    @character.update!(fighting_style: "archery", weapon_masteries: ["longbows"])
    @character.inventory_items.create!(name: "Arc long", properties: WeaponMasteryTemplate::WEAPONS["longbow"], equipped: true)
    @character.inventory_items.create!(name: "Épée longue", properties: WeaponMasteryTemplate::WEAPONS["longsword"], equipped: true)

    attacks = CharacterSheets::WeaponAttacks.new(@character.reload).call
    bow, sword = attacks.partition { |attack| attack["name"] == "Arc long" }.map(&:first)

    assert_equal [2 + 2, "Ralentissement"], bow.values_at("to_hit", "mastery")
    assert_nil sword["mastery"]
  end

  test "Great Weapon Fighting: a melee weapon held with two hands counts its dice from 3, never a bow nor one hand" do
    give_the_fighter_great_weapon_fighting
    @character.update!(fighting_style: "great_weapon_fighting", weapon_masteries: %w[longswords daggers])
    { "Épée à deux mains" => { "damage_dice" => "2d6", "two_handed" => true },
      "Épée longue" => { "damage_dice" => "1d8", "versatile_dice" => "1d10" },
      "Arc long" => { "damage_dice" => "1d8", "two_handed" => true, "ranged" => true } }.each do |name, properties|
      @character.inventory_items.create!(name:, properties:, equipped: true)
    end

    attacks = CharacterSheets::WeaponAttacks.new(@character.reload).call
    # The versatile sword gives a second line, with two hands (the template names neither the same here)
    assert_equal [["Épée à deux mains", 3], ["Épée longue", nil], ["Épée longue", 3], ["Arc long", nil]],
                 attacks.map { |attack| attack.values_at("name", "damage_die_minimum") }
    assert_equal({ dice: [3, 3, 5], total: 11 },
                 TurnAttacks.with_die_minimum(roll(dice: [1, 2, 5]), 3).to_h.slice(:dice, :total))
    assert_equal [1, 2, 5], TurnAttacks.with_die_minimum(roll(dice: [1, 2, 5]), nil).dice
  end

  test "going on from the step of the weapons asks for a style and every mastery, never a draft saved meanwhile" do
    @character.update!(status: :draft)
    @character.checks_weapon_masteries = true
    @character.choose_weapon_masteries(nil, ["daggers"])
    assert @character.valid?

    @character.going_on = true
    assert_not @character.valid?
    assert @character.errors.of_kind?(:fighting_style, :not_picked)
    assert @character.errors.of_kind?(:weapon_masteries, :too_few)

    @character.choose_weapon_masteries("archery", %w[daggers longbows])
    assert @character.valid?
  end

  private

  def give_the_fighter_great_weapon_fighting
    style = { "key" => "great_weapon_fighting", "label" => "Deux mains", "help" => "Un 1 ou un 2 compte 3.",
              "effects" => { "two_handed_damage_die_minimum" => 3 } }
    snapshot = @game_table.template_snapshot.deep_dup
    fields = snapshot["character_fields"]
    fields["fighting_styles"] += [style]
    fields["fields"].first["effects"]["Guerrier"]["fighting_style"]["options"] += ["great_weapon_fighting"]
    @game_table.update!(template_snapshot: snapshot)
  end

  # A roll of 3d6+0 with these dice
  def roll(dice:)
    DiceRolls::Roller::Result.new(count: dice.size, sides: 6, bonus: 0, mode_key: nil, dice:, kept: dice,
                                  total: dice.sum)
  end
end
