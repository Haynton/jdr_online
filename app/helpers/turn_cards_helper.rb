# The bottom of the room of a player while the turns run (decisions of 4 December, mockup
# docs/prototypes/turn-actions.html): their own card in the middle, on every turn (« ma carte au milieu », Anthony,
# 4 December: the card of another, grown big, told nothing more than its name, and took away the player's own card
# while they may need it, for their reaction), at its place in the order: the fighters before it on its left, those
# after it and those out of the fight on its right. The one whose turn it is is ringed in gold in the strip, named in
# the round pill; those who have played this round faded. On the turn of a companion the player plays, its card
# takes the middle, with what it has for its turn; without a place of their own in the fight, the card of the one
# whose turn it is. The game master has the same bottom, his own card in it, and the window of the actions of the one
# who plays or reacts above it (game_tables/board_tokens/action_windows/show).
# The order turns around the card, as the carousel of the mock-up (« tu vois ton résultat par rapport à la maquette »,
# Anthony, 5 December): half of the others on its left, the rest on its right, the order going on after the last
# with the first. When the turn passes, every picture slides one place to the left. first_key: the first of the
# order, from which the page reads the circle back when the game master drags a place (combat_strip_controller.js)
module TurnCardsHelper
  TurnStrip = Data.define(:before, :middle, :after, :in_fight, :out_of_fight, :playing, :played_keys, :first_key)
  # The round pill (« Tour 2 · Pip joue »), in gold tonal like the badge « MJ » (primary-soft-ink on primary-soft:
  # 6,05 in light, 8,24 in dark), its contour in brass; it glows three times when it comes, at each turn, since the
  # server sends the strip again then (decision of Anthony, 4 December: « pas assez visible »). Never wider than its
  # side of the strip, its text then ending in an ellipsis
  # On a phone, in the line under the card (TURN_STRIP_ON_PHONE_CLASSES)
  TURN_STATUS_PLACE_CLASSES = %w[
    pointer-events-auto absolute right-0 bottom-full mb-3 max-w-full max-md:static max-md:mb-0
  ].join(" ").freeze
  TURN_STATUS_PILL_CLASSES = %w[
    flex h-8 max-w-full items-center gap-1.5 rounded-full border border-chosen-line bg-primary-soft px-3
    @max-[8rem]:gap-1 @max-[8rem]:px-2.5 text-xs
    font-semibold whitespace-nowrap text-primary-soft-ink tabular-nums shadow-lg motion-safe:animate-turn-call
  ].join(" ").freeze
  TURN_STATUS_CLASSES = "#{TURN_STATUS_PLACE_CLASSES} #{TURN_STATUS_PILL_CLASSES}".freeze
  # The strip of the turns on a phone (decision of Anthony, 5 December: before, hidden there, and with it the card of
  # the turn: a player on a phone could neither attack nor end their turn): at the top, under the islands of the
  # settings and the way out, the card across the width, then the round pill and « +N »; the actions of the card in
  # their own island at the top left (TurnPanelHelper::TURN_ACTIONS_ON_PHONE_CLASSES), the bar of tools at the bottom
  TURN_STRIP_ON_PHONE_CLASSES = %w[
    max-md:top-16 max-md:bottom-auto max-md:flex max-md:flex-col max-md:items-stretch max-md:gap-2
  ].join(" ").freeze
  # The bottom of a player (mockup turn-bottom.html, « Essai »): their card alone, centred, set above one row, the round
  # pill then every fighter in the order of the round (« Ma carte se pose au-dessus, jamais dedans »). Only the card and
  # the row take the pointer: the box, wider, covered the foot of the windows
  PLAYER_BOTTOM_CLASSES = %w[
    pointer-events-none absolute right-4 bottom-4 left-4 z-30 flex flex-col items-center gap-2.5 md:left-22
    has-[#game-room-out-of-fight:not([hidden])]:z-50 group-data-editing-map/room:hidden!
    lg:group-has-[[data-game-room-chat]:not([hidden])]/room:right-88 max-md:right-2 max-md:bottom-21 max-md:left-2
  ].join(" ").freeze
  PLAYER_ORDER_ROW_CLASSES = %w[
    flex max-w-full min-w-0 items-end gap-2 max-md:w-full max-md:flex-col max-md:items-start max-md:gap-0
  ].join(" ").freeze
  # « Tour 2 · Pip joue », on the line of the foot of the portraits
  PLAYER_ROUND_PILL_CLASSES = "pointer-events-auto mb-1.5 shrink-0 #{TURN_STATUS_PILL_CLASSES}".freeze

  # The bottom of the game master (mockup turn-bottom.html): no card of a fighter, one row, every fighter in the order,
  # then his island, two by two (decision of Anthony, 8 December): « Agir » and the round, « Demander un jet » and
  # « Tour suivant », as wide as their words; on a phone, across the width
  GAME_MASTER_ROW_CLASSES = %w[
    flex max-w-full min-w-0 items-end gap-2.5 max-md:w-full max-md:flex-col max-md:items-stretch max-md:gap-2
  ].join(" ").freeze
  # The game master's card while the turns run, the shape of a player's (PlayerTurnCardsHelper, decisions of Anthony,
  # 8 December): its head, the round, who plays and « Fin du tour par tour »; its foot as a player's. As wide as a
  # player's card: sized by its words, it pushed the portraits beside it when the turn passed
  GAME_MASTER_DOCK_CLASSES = %w[
    pointer-events-auto relative flex w-114 max-w-full shrink-0 flex-col rounded-xl border border-line bg-surface px-3.5
    py-3 shadow-lg max-md:w-full
  ].join(" ").freeze
  GAME_MASTER_ROUND_ICON_CLASSES = %w[
    grid size-9 shrink-0 place-items-center rounded-[10px] bg-primary-soft text-primary-soft-ink
  ].join(" ").freeze
  # Above « Agir » while the game master picks the creature that reacts (act_window_controller.js); in the dock on a
  # phone
  REACTING_HINT_CLASSES = %w[
    absolute right-0 bottom-[calc(100%+0.5rem)] rounded-full border border-chosen-line bg-primary-soft px-3 py-1.25
    text-xs leading-[normal] font-semibold whitespace-nowrap text-primary-soft-ink shadow-md max-md:static
    max-md:basis-full max-md:text-center max-md:whitespace-normal max-md:shadow-none
  ].join(" ").freeze

  # « +N » beside the pill on a phone, like the one at the end of a side of the card (game_rooms/_story_party_more)
  PHONE_OTHERS_BUTTON_CLASSES = %w[
    pointer-events-auto flex h-9 min-w-10 shrink-0 cursor-pointer items-center justify-center rounded-xl border
    border-line bg-surface px-2 text-sm font-bold text-ink tabular-nums shadow-lg transition-colors
    hover:bg-surface-raised focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
    md:hidden
  ].join(" ").freeze

  # « Agir » says what it does (decision of Anthony, 8 December): play the creature whose turn it is, or, while a
  # player plays, pick the creature that reacts
  def game_master_act_label(middle)
    return t("game_rooms.combat_strip.make_react") if middle.fighters.first.side == :player

    t("game_rooms.combat_strip.play_creature", name: middle.name)
  end

  # What « Agir » needs to know (act_window_controller.js): the token of the one who plays, whether a player plays
  # (then « Agir » picks the creature that reacts), the place of that player, the address of the window of a token
  def act_window_data(game_room, middle)
    { act_window_url_value: action_window_url_template(game_room.game_table),
      act_window_playing_token_value: middle.fighters.first.token&.id,
      act_window_player_plays_value: middle.fighters.first.side == :player,
      act_window_playing_key_value: middle.key }.compact
  end

  # nil where the strip of the fighters stays: while the order is set, or without a fighter whose turn it is in sight
  def room_turn_strip(game_room)
    return unless combat_running?(game_room)

    in_fight, out_of_fight = combat_order_parts(game_room)
    current_index = in_fight.index { |group| combat_current?(game_room, group) }
    return unless current_index

    half = in_fight.size / 2
    around = in_fight.rotate(turn_strip_middle_index(game_room, in_fight, current_index) - half)
    TurnStrip.new(before: around.first(half), middle: around[half], after: around.drop(half + 1), in_fight:,
                  out_of_fight:, playing: in_fight[current_index],
                  played_keys: in_fight.first(current_index).map(&:key),
                  first_key: in_fight.first.key)
  end

  # « Tour 2 · Pip joue »
  def turn_strip_status_text(game_room, turn_strip)
    t("game_rooms.combat_strip.round_playing", count: game_room.game_table.turn_by_turn.round,
                                               name: turn_strip.playing.name)
  end

  # « Tour 2 » alone: the title of the game master's island (decision of Anthony, 8 December), the portrait of the one
  # who plays being lifted
  def turn_strip_round_text(game_room)
    t("game_rooms.combat_strip.round", count: game_room.game_table.turn_by_turn.round)
  end

  # The card in the middle stands for the place of its fighter in the order: the same marks as a place of the strip
  # (game_rooms/_combat_place), and the one of the fighter whose turn it is when it is theirs
  def turn_card_place_data(game_room, group)
    { group_key: group.key, side: group.side, token_id: combat_place_token_id(group),
      current: ("" if combat_current?(game_room, group)) }
  end

  private

  # The token whose turn it is played by the player (their character, a companion): its card; else their own. The
  # game master has none of his own: the one whose turn it is
  def turn_strip_middle_index(game_room, in_fight, current_index)
    return current_index if player_turn_token(game_room)

    in_fight.index { |group| combat_own_place?(game_room, group) } || current_index
  end
end
