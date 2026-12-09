# The marks before the name of an action of the turn: one for each of that action a fighter has on this turn (two
# after Action Surge, TokenTurnActions#turn_actions_available). A diamond on a card (filled while left), a box in the
# panel of the turn (filled once used): drawn, never a check box of its own, the button around it is the control
# On the card, an action of attacks under way (Extra Attack) stays left until its last attack
module TurnActionMarksHelper
  def player_turn_reserve_gems(token, key)
    left = token.turn_actions_available(key) - turn_actions_shown_spent_count(token, key)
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

  # The attacks left in the action under way (Extra Attack: 3 by action, 2 made, 1 left); 0 when none is under way
  def attacks_left_in_the_action(token)
    per_action = token.attacks_per_action
    made = token.attacks_made % per_action
    made.zero? ? 0 : per_action - made
  end

  # Spent, as the card of its player shows it: the action of an attack still under way is not yet
  def turn_actions_shown_spent_count(token, key)
    under_way = key == token.attack_turn_action && attacks_left_in_the_action(token).positive?
    token.turn_actions_spent_count(key) - (under_way ? 1 : 0)
  end

  # The action of an attack under way: left until its last attack, said, never a button that would spend another one
  def player_turn_reserve_under_way(token, turn_action, content)
    left = attacks_left_in_the_action(token)
    tag.span(content, class: PlayerTurnCardsHelper::RESERVE_CLASSES.fetch(:left),
                      title: "#{turn_action['label']}, #{t('game_rooms.player_turn_card.attacks_left', count: left)}",
                      data: spec_tag("turn-card.reserve-under-way"))
  end

  def player_turn_reserve_button(token, turn_action, content)
    button_to(turn_action_path(token, turn_action, :left),
              class: "#{PlayerTurnCardsHelper::RESERVE_CLASSES.fetch(:left)} #{PlayerTurnCardsHelper::RESERVE_BUTTON_CLASSES}",
              form: { class: "contents" }, title: t(TurnPanelHelper::TURN_ACTION_TITLE_KEYS.fetch(:left)),
              aria: { label: turn_action_name(turn_action, :left) }, data: spec_tag("turn-card.reserve")) { content }
  end
end
