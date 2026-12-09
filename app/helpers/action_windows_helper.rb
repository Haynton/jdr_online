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

  # « Attaquer » of a creature, opened with its card by the gold card of a reaction
  def creature_attack_url_template(game_table)
    new_game_table_board_token_attack_roll_path(game_table, TOKEN_PLACEHOLDER)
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
      safe_join([*player_turn_reserve_gems(token, turn_action["key"]), player_turn_reserve_name(turn_action)])
    end
  end

  # The verbs of a creature in the rail of a player's card (game_rooms/player_turn_card/_verb): « Attaquer » opens its
  # window, where all its attacks are listed, greyed with the reason once none is left on its turn; between two attacks
  # of its « Attaques multiples », those left over its corner
  def action_window_verbs(token)
    [attack_verb_of_creature(token), spell_announcement_verb(token)].compact
  end

  private

  def attack_verb_of_creature(token)
    return if token.creature_attacks.empty?

    { key: :attack, icon: "swords", label: t("game_rooms.turn_panel.attack.attack"),
      path: new_game_table_board_token_attack_roll_path(token.character.game_table, token),
      frame: TurnAttacksHelper::FRAME,
      spent: (t("game_rooms.action_window_verbs.no_attack_left") unless token.creature_attack_left?),
      count: (attacks_left_in_the_action(token) if token.creature_attacks_counted?)&.nonzero? }
  end

  # « Lance un sort », only while a player may react to it (ReactionOffers::InRange: Counterspell within its range)
  def spell_announcement_verb(token)
    return if ReactionOffers::InRange.new(token, ReactionTriggers::SpellCast::KEY).reacting_tokens.empty?

    { key: :spells, icon: "grimoire", label: t("game_rooms.action_window_verbs.cast_spell"),
      post: game_table_board_token_spell_announcement_path(token.character.game_table, token) }
  end
end
