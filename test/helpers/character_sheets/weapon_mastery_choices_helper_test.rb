require "test_helper"

# The weapon masteries grouped by property, one line each in the order of the properties
module CharacterSheets
  class WeaponMasteryChoicesHelperTest < ActionView::TestCase
    include CharacterSheets::WeaponMasteryChoicesHelper

    Kind = CharacterSheets::WeaponMasteries::Kind

    test "each property is one group, its rule said once" do
      kinds = [Kind.new(key: "dagger", label: "Dagues", mastery: "Coup", rule: "Court."),
               Kind.new(key: "sickle", label: "Serpes", mastery: "Coup", rule: "Court.")]
      assert_equal [["Coup", "Court.", kinds]], weapon_kinds_by_mastery(kinds)
    end

    test "the properties come in their order, without accents" do
      kinds = [Kind.new(key: "b", label: "Bâtons", mastery: "Sape", rule: "Court."),
               Kind.new(key: "a", label: "Arcs", mastery: "Écorchure", rule: "Court."),
               Kind.new(key: "c", label: "Cimeterres", mastery: "Coup double", rule: "Court.")]

      assert_equal ["Coup double", "Écorchure", "Sape"], weapon_kinds_by_mastery(kinds).map(&:first)
    end
  end
end
