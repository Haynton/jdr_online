require "test_helper"

# FieldTypes::Attacks#damage_type_named: the type of a damage written as a text, read by its name in the template,
# plural or not
class AttacksDamageTypeTest < ActiveSupport::TestCase
  FIELD = { "key" => "attacks", "type" => "attacks", "damage_types" => %w[slashing thunder fire],
            "damage_type_labels" => %w[tranchant tonnerre feu] }.freeze

  test "the name of a type in the damage gives its key" do
    attacks = FieldTypes.of(FIELD)

    assert_equal "slashing", attacks.damage_type_named("tranchants", FIELD)
    assert_equal "thunder", attacks.damage_type_named("de Tonnerre", FIELD)
    assert_equal "fire", attacks.damage_type_named("de feu, puis la cible brûle", FIELD)
    assert_nil attacks.damage_type_named("puis tient sa proie", FIELD)
  end
end
