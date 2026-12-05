# The enemies copied from the bestiary before they got the weapons of their attacks (Catalogs::CreatureWeapons,
# decision of Anthony, 5 December: « ajoute aussi les armes aux créatures déjà créées »): each gets them now, the ones
# it already carries left out. Nothing to undo: the game master may take them away
class GiveWeaponsToCreatures < ActiveRecord::Migration[8.1]
  def up
    Character.monster.includes(:game_table).find_each do |creature|
      Catalogs::CreatureWeapons.new(creature.game_table).call(creature)
    end
  end

  def down
  end
end
