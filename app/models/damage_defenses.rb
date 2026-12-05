# What the defenses of a creature do to a damage of a type (decision of Anthony, 5 December: the types of damage are
# read by the server). Its sheet lists them in its fields marked damage_defense (FieldTypes::Picks), as keys of the
# damage types of its template: immune (no damage), resistant (halved, rounded down), vulnerable (doubled). As the
# rules of the template say (« Résistance, vulnérabilité, immunité »): the resistance first, then the vulnerability;
# twice the same counts once. A damage without a type, or a sheet without these fields (a table made before them),
# is taken as it is. granted: those a player's character has from elsewhere than its sheet, by kind (its species, its
# magic items, its rage: CharacterDamageDefenses)
class DamageDefenses
  KINDS = %w[immunity resistance vulnerability].freeze

  # total: the damage once the defenses applied; defenses: the kinds that changed it, in the order of KINDS
  Result = Data.define(:total, :defenses)

  # By kind, the types read (as many times as they are listed)
  attr_reader :types_by_kind

  def initialize(fields, sheet, granted = {})
    @types_by_kind = KINDS.index_with do |kind|
      listed = fields.select { |field| field["damage_defense"] == kind }.flat_map { |field| Array(sheet[field["key"]]) }
      listed + Array(granted[kind])
    end
  end

  def apply(total, damage_type)
    defenses = KINDS.select { |kind| @types_by_kind[kind].include?(damage_type.to_s) }
    Result.new(total: adjusted(total, defenses), defenses:)
  end

  private

  def adjusted(total, defenses)
    return 0 if defenses.include?("immunity")

    halved = defenses.include?("resistance") ? total / 2 : total
    defenses.include?("vulnerability") ? halved * 2 : halved
  end
end
