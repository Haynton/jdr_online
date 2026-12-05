require "test_helper"

# What the defenses of a creature do to a damage of a type: none for an immunity, halved (rounded down) for a
# resistance, doubled for a vulnerability, the resistance before the vulnerability
class DamageDefensesTest < ActiveSupport::TestCase
  FIELDS = [
    { "key" => "immunities", "type" => "picks", "options" => %w[poison fire cold], "damage_defense" => "immunity" },
    { "key" => "resistances", "type" => "picks", "options" => %w[poison fire cold], "damage_defense" => "resistance" },
    { "key" => "vulnerabilities", "type" => "picks", "options" => %w[poison fire cold],
      "damage_defense" => "vulnerability" },
    { "key" => "languages", "type" => "picks", "options" => %w[fire] }
  ].freeze
  SHEET = { "immunities" => ["poison"], "resistances" => %w[fire cold], "vulnerabilities" => ["cold"],
            "languages" => ["fire"] }.freeze

  test "an immunity takes it all, a resistance halves it rounded down, both resistance and vulnerability cancel out" do
    defenses = DamageDefenses.new(FIELDS, SHEET)

    assert_equal DamageDefenses::Result.new(total: 0, defenses: ["immunity"]), defenses.apply(12, "poison")
    assert_equal DamageDefenses::Result.new(total: 4, defenses: ["resistance"]), defenses.apply(9, "fire")
    assert_equal DamageDefenses::Result.new(total: 8, defenses: %w[resistance vulnerability]), defenses.apply(9, "cold")
  end

  test "a type it does not withstand, a damage without a type or a sheet without defenses: the damage as it is" do
    defenses = DamageDefenses.new(FIELDS, SHEET)

    assert_equal DamageDefenses::Result.new(total: 9, defenses: []), defenses.apply(9, "acid")
    assert_equal DamageDefenses::Result.new(total: 9, defenses: []), defenses.apply(9, nil)
    assert_equal 9, DamageDefenses.new([], SHEET).apply(9, "fire").total
  end

  test "only a vulnerability doubles it" do
    defenses = DamageDefenses.new(FIELDS, { "vulnerabilities" => ["fire"] })

    assert_equal 18, defenses.apply(9, "fire").total
  end
end
