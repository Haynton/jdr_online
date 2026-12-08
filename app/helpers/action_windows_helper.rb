# The window of the game master's actions for one fighter of the turns (game_tables/board_tokens/action_windows/show),
# above his card (game_rooms/_game_master_turn_bottom): the card of a player's turn, the same parts
module ActionWindowsHelper
  DIALOG_ID = "game-room-action-window".freeze
  FRAME = "game-room-action-window-frame".freeze
  DOCK_ID = "game-room-game-master-dock".freeze
  TOKEN_PLACEHOLDER = "__TOKEN__".freeze

  # Its address for any token, the id written by the page (act_window_controller.js)
  def action_window_url_template(game_table)
    game_table_board_token_action_window_path(game_table, TOKEN_PLACEHOLDER)
  end

  # What is left of its turn as on a player's card (a gem and a word), but each one a button: the game master marks
  # an action used or gives it back
  def action_window_reserve(token, turn_action)
    state = token.turn_action_spent?(turn_action["key"]) ? :spent : :left
    classes = "#{PlayerTurnCardsHelper::RESERVE_CLASSES.fetch(state)} #{PlayerTurnCardsHelper::RESERVE_BUTTON_CLASSES}"
    options = { method: TurnPanelHelper::TURN_ACTION_METHODS.fetch(state), class: classes, form: { class: "contents" },
                title: t(TurnPanelHelper::TURN_ACTION_TITLE_KEYS.fetch(state)),
                aria: { label: turn_action_name(turn_action, state) } }
    button_to(turn_action_path(token, turn_action, state), options) do
      safe_join([tag.span(class: PlayerTurnCardsHelper::GEM_CLASSES.fetch(state), aria: { hidden: true }),
                 player_turn_reserve_name(turn_action)])
    end
  end

  # The verbs of a creature in the rail of a player's card (game_rooms/player_turn_card/_verb): « Attaquer » opens its
  # window, where all its attacks are listed, greyed with the reason once none is left on its turn
  def action_window_verbs(token)
    return [] if token.creature_attacks.empty?

    [{ key: :attack, icon: "swords", label: t("game_rooms.turn_panel.attack.attack"),
       path: new_game_table_board_token_attack_roll_path(token.character.game_table, token),
       frame: TurnAttacksHelper::FRAME,
       spent: (t("game_rooms.action_window_verbs.no_attack_left") unless token.creature_attack_left?) }]
  end
end
