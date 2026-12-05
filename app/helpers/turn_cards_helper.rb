# The bottom of the room of a player while the turns run (decisions of 4 December, mockup
# docs/prototypes/turn-actions.html): their own card in the middle, on every turn (« ma carte au milieu », Anthony,
# 4 December: the card of another, grown big, told nothing more than its name, and took away the player's own card
# while they may need it, for their reaction), at its place in the order: the fighters before it on its left, those
# after it and those out of the fight on its right. The one whose turn it is is ringed in gold in the strip, named in
# the round pill; those who have played this round faded. On the turn of a companion the player plays, its card
# takes the middle, with what it has for its turn; without a place of their own in the fight, the card of the one
# whose turn it is. The game master has the same bottom (decision of Anthony, 5 December: « le MJ doit avoir aussi la
# carte de ses PNJ et ennemis quand il joue »), the card of the one whose turn it is in the middle, on every turn
# (game_rooms/_game_master_turn_card).
# The order turns around the card, as the carousel of the mock-up (« tu vois ton résultat par rapport à la maquette »,
# Anthony, 5 December): half of the others on its left, the rest on its right, the order going on after the last
# with the first. When the turn passes, every picture slides one place to the left. first_key: the first of the
# order, from which the page reads the circle back when the game master drags a place (combat_strip_controller.js)
module TurnCardsHelper
  TurnStrip = Data.define(:before, :middle, :after, :out_of_fight, :playing, :played_keys, :first_key)
  # The round pill (« Tour 2 · Pip joue »), in gold tonal like the badge « MJ » (primary-soft-ink on primary-soft:
  # 6,05 in light, 8,24 in dark), its contour in brass; it glows three times when it comes, at each turn, since the
  # server sends the strip again then (decision of Anthony, 4 December: « pas assez visible »). Never wider than its
  # side of the strip, its text then ending in an ellipsis
  TURN_STATUS_PLACE_CLASSES = "pointer-events-auto absolute bottom-full left-0 mb-3 max-w-full".freeze
  TURN_STATUS_PILL_CLASSES = %w[
    flex h-9 max-w-full items-center gap-2 rounded-xl border border-brass/70 bg-primary-soft px-3.5 @max-[8rem]:gap-1
    @max-[8rem]:px-2.5 text-sm
    font-semibold whitespace-nowrap text-primary-soft-ink tabular-nums shadow-lg motion-safe:animate-turn-call
  ].join(" ").freeze
  # « Fin du tour par tour » in the menu of the round of the game master (game_rooms/_turn_status_menu): a line of a
  # menu, not a button set in a box
  TURN_MENU_ITEM_CLASSES = "flex h-9 w-full cursor-pointer items-center rounded-lg px-3 text-sm font-medium " \
                           "whitespace-nowrap text-ink hover:bg-surface-raised focus-visible:outline-2 " \
                           "focus-visible:outline-focus-ring".freeze
  # The columns of the strip of the turns: the side before the card, the card, the side after it; the dock of the game
  # master last, against the chat (game_rooms/_action_dock)
  TURN_STRIP_COLUMNS = { true => "grid-cols-[1fr_auto_1fr_auto]", false => "grid-cols-[1fr_auto_1fr]" }.freeze
  TURN_STATUS_CLASSES = "#{TURN_STATUS_PLACE_CLASSES} #{TURN_STATUS_PILL_CLASSES}".freeze

  # nil where the strip of the fighters stays: while the order is set, or without a fighter whose turn it is in sight
  def room_turn_strip(game_room)
    return unless combat_running?(game_room)

    in_fight, out_of_fight = combat_order_parts(game_room)
    current_index = in_fight.index { |group| combat_current?(game_room, group) }
    return unless current_index

    half = in_fight.size / 2
    around = in_fight.rotate(turn_strip_middle_index(game_room, in_fight, current_index) - half)
    TurnStrip.new(before: around.first(half), middle: around[half], after: around.drop(half + 1), out_of_fight:,
                  playing: in_fight[current_index], played_keys: in_fight.first(current_index).map(&:key),
                  first_key: in_fight.first.key)
  end

  # « Tour 2 · Pip joue »
  def turn_strip_status_text(game_room, turn_strip)
    t("game_rooms.combat_strip.round_playing", count: game_room.game_table.turn_by_turn.round,
                                               name: turn_strip.playing.name)
  end

  # The card in the middle stands for the place of its fighter in the order: the same marks as a place of the strip
  # (game_rooms/_combat_place), and the one of the fighter whose turn it is when it is theirs
  # « Tour 2 » alone, where the side of the strip is too narrow for the whole sentence
  def turn_strip_round_text(game_room)
    t("game_rooms.combat_strip.round", count: game_room.game_table.turn_by_turn.round)
  end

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
