# The buttons of the card of a player's turn that open a window of the mock-up (« Attaquer », « Actions »;
# game_rooms/turn_panel/_drawers): side by side when both are offered, drawn again together whenever the actions of
# the turn change (each greys once the action it spends is used)
module TurnDrawersHelper
  GRID_CLASSES = { 0 => "hidden", 1 => "grid", 2 => "grid grid-cols-2 gap-2" }.freeze

  def turn_drawers_offered?(token)
    turn_attack_offered?(token) || general_actions_offered?(token)
  end

  def turn_drawers_grid_classes(token)
    GRID_CLASSES.fetch([turn_attack_offered?(token), general_actions_offered?(token)].count(true))
  end
end
