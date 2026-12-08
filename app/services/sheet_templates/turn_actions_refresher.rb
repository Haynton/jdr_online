# The actions of a turn copied again from its template into the tables made before (8 December: « Bonus », the short
# word of « Action bonus », keeps the turn card on one line). Only in a table whose copy has the same actions, in the
# same order: the turns of a game in progress read them by their key. Returns the number of tables changed
module SheetTemplates
  class TurnActionsRefresher
    def call
      GameTable.where.not(sheet_template_id: nil).includes(:sheet_template).count do |game_table|
        refresh(game_table)
      end
    end

    private

    def refresh(game_table)
      template_actions = Array(game_table.sheet_template.character_fields.to_h["turn_actions"])
      copied_actions = Array(game_table.template_snapshot.to_h.dig("character_fields", "turn_actions"))
      return false if template_actions.empty? || copied_actions == template_actions
      return false unless keys_of(copied_actions) == keys_of(template_actions)

      game_table.template_snapshot["character_fields"]["turn_actions"] = template_actions
      game_table.update_columns(template_snapshot: game_table.template_snapshot)
    end

    def keys_of(turn_actions)
      turn_actions.map { |turn_action| turn_action["key"] }
    end
  end
end
