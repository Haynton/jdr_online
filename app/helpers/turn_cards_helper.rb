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
  # The game master's pill is a button which ends the turns (game_rooms/_turn_strip): its border in full brass, thicker,
  # when hovered (its background stays: a see-through one let the light board under the gold text in dark), « Quitter
  # le tour par tour » above it (ink on page, like the tooltips of the room), after 150 ms
  END_TURNS_PILL_CLASSES = %w[
    group/end-turns relative cursor-pointer transition-colors hover:border-chosen-line hover:ring-1
    hover:ring-chosen-line
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  END_TURNS_TOOLTIP_CLASSES = %w[
    pointer-events-none absolute bottom-full left-0 mb-2 rounded-md bg-ink px-2 py-1 text-xs font-medium
    whitespace-nowrap text-page opacity-0 shadow-md transition-opacity group-hover/end-turns:opacity-100
    group-hover/end-turns:delay-150 group-focus-visible/end-turns:opacity-100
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

  # The bottom of the game master (mockup turn-bottom.html): no card of a fighter, one row, the pill which ends the
  # turns and every fighter in the order, then three buttons stacked in their island, 220 px (« Agir », « Demander un
  # jet », « Tour suivant »); on a phone, the row then the buttons on one line
  GAME_MASTER_ROW_CLASSES = %w[
    flex max-w-full min-w-0 items-end gap-2.5 max-md:w-full max-md:flex-col max-md:items-stretch max-md:gap-2
  ].join(" ").freeze
  GAME_MASTER_DOCK_CLASSES = %w[
    pointer-events-auto relative flex w-55 shrink-0 flex-col gap-1.5 rounded-xl border border-line bg-surface p-2
    shadow-lg max-md:w-full max-md:flex-row max-md:flex-wrap
  ].join(" ").freeze
  # Above « Agir » while the game master picks the creature that reacts (act_window_controller.js); in the dock on a
  # phone
  REACTING_HINT_CLASSES = %w[
    absolute right-0 bottom-[calc(100%+0.5rem)] rounded-full border border-chosen-line bg-primary-soft px-3 py-1.25
    text-xs leading-[normal] font-semibold whitespace-nowrap text-primary-soft-ink shadow-md max-md:static
    max-md:basis-full max-md:text-center max-md:whitespace-normal max-md:shadow-none
  ].join(" ").freeze
  # « Agir »: the card of the one who plays, as a window above the row, the island of the dock its anchor
  GAME_MASTER_ACT_WINDOW_CLASSES = %w[
    pointer-events-auto absolute right-0 bottom-full mb-2 max-w-[calc(100vw-1rem)] max-md:right-auto max-md:left-0
  ].join(" ").freeze

  # « +N » beside the pill on a phone, like the one at the end of a side of the card (game_rooms/_story_party_more)
  PHONE_OTHERS_BUTTON_CLASSES = %w[
    pointer-events-auto flex h-9 min-w-10 shrink-0 cursor-pointer items-center justify-center rounded-xl border
    border-line bg-surface px-2 text-sm font-bold text-ink tabular-nums shadow-lg transition-colors
    hover:bg-surface-raised focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
    md:hidden
  ].join(" ").freeze

  # What « Agir » needs to know of the one who plays (act_window_controller.js): a player, their place and their token
  def act_window_data(middle)
    fighter = middle.fighters.first
    return {} unless fighter.side == :player

    { act_window_player_plays_value: true, act_window_playing_key_value: middle.key,
      act_window_playing_token_value: fighter.token&.id }.compact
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
