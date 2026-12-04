# The buttons of the card of a player's turn that open a window of the mock-up (« Attaquer », « Sorts », « Actions »,
# « Objets »; game_rooms/turn_panel/_drawers): squares side by side, as many as are offered, drawn again together
# whenever the actions of the turn change (each greys once the actions it spends are used)
module TurnDrawersHelper
  def turn_drawers_offered?(token)
    [turn_attack_offered?(token), general_actions_offered?(token), item_uses_offered?(token),
     spell_casts_offered?(token)].any?
  end

  # A line between these squares and those of the panels of the card, when both are there
  def turn_tools_separated?(token, panels)
    panels.any? && turn_drawers_offered?(token)
  end
end
