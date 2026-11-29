# What the rules read about a character beside its sheet (CharacterSheets::SheetReader): the hit dice rolled for the
# levels after the first (Character#kept_hit_point_rolls: nil for their average, HitPointMethods::Roll::NOT_ROLLED while
# a roll the table imposes is still to make), and the values of what it wears and holds (Equippable: its armour, its
# shield; Character#equipped_item_properties), the effects of its fighting styles (Defense: a bonus to the armour
# class while armoured), and what its feats give (CharacterFeats: the points they add to the abilities, kept apart from
# the score typed like the bonus of the background; their other effects, the proficiency to the initiative of Alert),
# and what its magic items give (Character#magic_effects: a bonus to the armour class, abilities set to a score),
# whether the way of the table gives the gold of its starting equipment (StartingEquipmentMethods#keeps_gold?), and
# the class taken at each level gained in another class (multiclass_levels: { "5" => "Magicien" }) with the subclass
# picked for it (multiclass_subclasses), and the effects of the unarmored defense it keeps when two of its classes give
# one (unarmored_effects: those of the class chosen, Character#unarmored_effects; nil: its first class)
module CharacterSheets
  PlayState = Data.define(:hit_point_rolls, :equipped_items, :fighting_style_effects, :ability_increases,
                          :feat_effects, :magic_effects, :starting_gold_kept, :multiclass_levels,
                          :multiclass_subclasses, :unarmored_effects) do
    def initialize(hit_point_rolls: nil, equipped_items: [], fighting_style_effects: {}, ability_increases: {},
                   feat_effects: {}, magic_effects: {}, starting_gold_kept: true, multiclass_levels: {},
                   multiclass_subclasses: {}, unarmored_effects: nil)
      super
    end
  end
end
