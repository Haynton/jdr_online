# The marks before the name of an action of the turn: one for each of that action a fighter has on this turn (two
# after Action Surge, TokenTurnActions#turn_actions_available). A diamond on a card (filled while left), a box in the
# panel of the turn (filled once used): drawn, never a check box of its own, the button around it is the control
module TurnActionMarksHelper
  def player_turn_reserve_gems(token, key)
    left = token.turn_actions_available(key) - token.turn_actions_spent_count(key)
    Array.new(token.turn_actions_available(key)) do |index|
      tag.span(class: PlayerTurnCardsHelper::GEM_CLASSES.fetch(index < left ? :left : :spent), aria: { hidden: true })
    end
  end

  def turn_action_boxes(token, key)
    spent = token.turn_actions_spent_count(key)
    Array.new(token.turn_actions_available(key)) do |index|
      state = index < spent ? :spent : :left
      tag.span(class: TurnPanelHelper::TURN_ACTION_BOX_CLASSES.fetch(state), aria: { hidden: true })
    end
  end
end
