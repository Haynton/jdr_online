# The experience points of a character, given by the game master in the game room (decision of 29 November): kept in a
# column of their own, like the other values of the game (resources_used, hit_point_rolls), not in the sheet, so that
# a table made before keeps its copy of the template and still counts them
class AddExperiencePointsToCharacters < ActiveRecord::Migration[8.1]
  def change
    add_column :characters, :experience_points, :integer, default: 0, null: false
  end
end
