# Multiclassing, second part (decision of 28 November, SRD 5.2.1): the subclass of a class taken after the first one,
# picked when its level in that class reaches it ({ "Magicien" => "Évocateur" }), and the way of working out the armour
# class without armour a character keeps when two of its classes give one (the option of the class: « Moine »)
class AddMulticlassSubclasses < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :multiclass_subclasses, :jsonb, default: {}, null: false
    add_column :characters, :unarmored_defense_from, :string
  end
end
