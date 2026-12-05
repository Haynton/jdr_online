# The spell a character holds by its concentration (decision of Anthony, 4 December: cast from the window « Sorts »
# of the card of the turn, ended by a new one or by hand), its name as the spell copied in the character says it
class AddConcentrationSpellToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :concentration_spell, :string
  end
end
