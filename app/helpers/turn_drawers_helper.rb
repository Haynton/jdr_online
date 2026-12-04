# The buttons of the card of a player's turn that open a window of the mock-up (« Attaquer », « Actions »,
# « Objets », « Sorts »; game_rooms/turn_panel/_drawers): side by side, as many as are offered (four in two lines: one
# line was too narrow for their names), drawn again together whenever the actions of the turn change (each greys once
# the actions it spends are used)
module TurnDrawersHelper
  GRID_CLASSES = {
    0 => "hidden", 1 => "grid", 2 => "grid grid-cols-2 gap-2", 3 => "grid grid-cols-3 gap-2",
    4 => "grid grid-cols-2 gap-2"
  }.freeze

  def turn_drawers_offered?(token)
    offered_drawers(token).any?
  end

  def turn_drawers_grid_classes(token)
    GRID_CLASSES.fetch(offered_drawers(token).count(true))
  end

  private

  def offered_drawers(token)
    [turn_attack_offered?(token), general_actions_offered?(token), item_uses_offered?(token),
     spell_casts_offered?(token)]
  end
end
