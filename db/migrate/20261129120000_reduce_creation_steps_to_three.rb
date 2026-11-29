# The creation of a table has three steps since the decision of 29 November (GameTable::CREATION_STEPS: details,
# summary, preparation), instead of six (details, settings, catalog, npcs, maps, summary). creation_step holds the
# number of the step reached: a draft past its first step resumes at the invitation (summary, now the second), a
# table ready has reached the last step
class ReduceCreationStepsToThree < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL.squish
      UPDATE game_tables SET creation_step = CASE
        WHEN status <> 'draft' THEN 3
        WHEN creation_step >= 2 THEN 2
        ELSE creation_step
      END
    SQL
  end

  # The steps in between are gone: a draft at the invitation goes back to the old summary
  def down
    execute <<~SQL.squish
      UPDATE game_tables SET creation_step = CASE
        WHEN status <> 'draft' THEN 6
        WHEN creation_step >= 2 THEN 6
        ELSE creation_step
      END
    SQL
  end
end
