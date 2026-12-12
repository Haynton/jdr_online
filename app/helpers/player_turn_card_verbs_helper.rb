# The verbs of the turn card of a player (game_rooms/player_turn_card/_foot_playing), the only buttons of the turn:
# what each opens, and why it greys once all it would spend is used
module PlayerTurnCardVerbsHelper
  # The tones of the room's full buttons, pastel browns or golds of the theme, without a border (Anthony, 9 December):
  # a ground and its ink; also the squares of the card out of the turns (StoryCardsHelper)
  HUD_TONES = {
    sheet: "bg-hud-sheet text-hud-sheet-ink",
    inventory: "bg-hud-inventory text-hud-inventory-ink",
    spells: "bg-hud-spells text-hud-spells-ink",
    rules: "bg-hud-rules text-hud-rules-ink",
    dice: "bg-hud-dice text-hud-dice-ink"
  }.freeze
  # A verb of the turn, colored, its icon and its name (Anthony, 9 December: « pas de bouton coloré avec icône ? »),
  # like the game master's buttons; the name for screen readers alone on a phone
  BUTTON_CLASSES = %w[
    inline-flex h-8 shrink-0 cursor-pointer items-center gap-1.5 rounded-lg px-2.75 text-xs font-semibold
    whitespace-nowrap transition hover:brightness-110 focus-visible:outline-2
    focus-visible:outline-offset-2 focus-visible:outline-focus-ring disabled:cursor-not-allowed disabled:opacity-50
    disabled:hover:brightness-100 max-md:px-2.5
  ].join(" ").freeze
  BUTTON_TONES = {
    attack: :sheet, spells: :spells, actions: :rules, items: :inventory, react: :sheet, ask_roll: :dice
  }.freeze
  RAIL_CLASSES = "flex min-w-0 items-center gap-1.5".freeze

  # shrinks: a button whose name stays written on a phone (the game master's), cut by « … » rather than under the
  # next one
  # The attacks left in the action under way, a gold round over the corner of « Attaquer », like the number of a
  # creature's portrait
  COUNT_CLASSES = %w[
    pointer-events-none absolute -top-1.5 -right-1.5 grid size-4.5 place-items-center rounded-full bg-brass
    text-[10px] leading-none font-bold text-page tabular-nums ring-2 ring-surface
  ].join(" ").freeze

  def verb_button_classes(key, shrinks: false)
    classes = shrinks ? BUTTON_CLASSES.sub("shrink-0", "min-w-0") : BUTTON_CLASSES
    "#{classes} #{HUD_TONES.fetch(BUTTON_TONES.fetch(key))}"
  end

  # The verbs of the turn the template offers, in the order of the mockup: what each opens, and why it greys
  def player_turn_verbs(token)
    [attack_verb(token), spells_verb(token), general_actions_verb(token), item_uses_verb(token)].compact
  end

  # Every verb greyed: « Finir mon tour » is all that is left to do (the mockup's nothing-left)
  def player_turn_nothing_left?(verbs)
    verbs.any? && verbs.all? { |verb| verb[:spent] }
  end

  private

  def attack_verb(token)
    return unless turn_attack_offered?(token)

    { key: :attack, icon: "swords", label: t("game_rooms.turn_panel.attack.attack"),
      path: new_game_table_board_token_weapon_attack_path(token.character.game_table, token),
      frame: TurnAttacksHelper::FRAME, spent: (t("game_rooms.turn_panel.attack.spent") if turn_attack_spent?(token)),
      count: (attacks_left_in_the_action(token) if token.its_turn?)&.nonzero? }
  end

  # Opens the deck of the spells above the card (spell_deck_controller.js), with JavaScript only
  def spells_verb(token)
    return unless spell_casts_offered?(token)

    { key: :spells, icon: "grimoire", label: t("game_rooms.turn_panel.spells.spells"), deck: true,
      spent: (t("game_rooms.turn_panel.spells.spent") if spell_casts_spent?(token)) }
  end

  def general_actions_verb(token)
    return unless general_actions_offered?(token)

    { key: :actions, icon: "zap", label: t("game_rooms.turn_panel.general_actions.actions"),
      path: new_game_table_board_token_general_action_path(token.character.game_table, token),
      frame: GeneralActionsHelper::FRAME,
      spent: (t("game_rooms.turn_panel.general_actions.spent") if general_actions_spent?(token)) }
  end

  def item_uses_verb(token)
    return unless item_uses_offered?(token)

    { key: :items, icon: "adventurer_pack", label: t("game_rooms.turn_panel.item_uses.items"),
      path: new_game_table_board_token_item_use_path(token.character.game_table, token),
      frame: ItemUsesHelper::FRAME, spent: item_uses_greyed_reason(token) }
  end
end
