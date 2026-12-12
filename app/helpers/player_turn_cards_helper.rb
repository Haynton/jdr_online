# The card of a player during the turns (game_rooms/_player_turn_card, mockup docs/prototypes/turn-bottom.html, its
# measures in turn-card-handoff.md): the same shape in its three situations, my turn, another plays, down. What is
# left of the turn is read on one line (a gem and a word), the verbs are the only buttons of the turn, the foot alone
# changes. Sent whole to its player alone, by morphing, when something on it changes (TurnByTurns::TurnCardSender)
module PlayerTurnCardsHelper
  CARD_ID = "game-room-player-turn-card".freeze
  # The foot of the card in each situation, written whole so that a search of the file finds it
  FOOT_PARTIALS = {
    free: "game_rooms/player_turn_card/foot_free", playing: "game_rooms/player_turn_card/foot_playing",
    waiting: "game_rooms/player_turn_card/foot_waiting", down: "game_rooms/player_turn_card/foot_down"
  }.freeze
  # 456 px (D7); the border in gold while it is my turn. The hand of spells floats 16 px above it
  CARD_CLASSES = %w[
    pointer-events-auto relative flex w-128 max-w-full min-w-0 flex-col rounded-xl border bg-surface px-3.5 py-3
    shadow-lg
  ].join(" ").freeze
  CARD_BORDER_CLASSES = {
    playing: "border-chosen-line", waiting: "border-line", down: "border-line", free: "border-line"
  }.freeze
  # At least 40 px: a template without short words for its actions writes them on two lines, which grow it
  HEAD_CLASSES = "flex min-h-10 items-center gap-2.5 max-md:min-h-14".freeze
  # In the game master's window, the head moves the window (window_drag_controller.js)
  MOVED_HEAD_CLASSES = "touch-none md:cursor-grab md:active:cursor-grabbing".freeze
  # The portrait opens « Ma fiche », its mask in the corner saying so (D4: 36 px, corners of 10 px)
  PORTRAIT_CLASSES = "size-9 rounded-lg".freeze
  PORTRAIT_BUTTON_CLASSES = %w[
    group/portrait relative shrink-0 cursor-pointer rounded-lg
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  PORTRAIT_RING_CLASSES = %w[
    pointer-events-none absolute -inset-1 rounded-xl ring-2 ring-chosen-line opacity-0 transition-opacity
    group-hover/portrait:opacity-100
  ].join(" ").freeze
  SHEET_BADGE_CLASSES = %w[
    absolute -bottom-1.5 -left-1.5 grid size-5 place-items-center rounded-full border border-line bg-surface text-ink
  ].join(" ").freeze
  NAME_CLASSES = "truncate text-[15px] leading-5 font-bold text-ink".freeze
  # What is left of the turn: a gem and a word, the spent ones hollow and muted (D2: 12 px instead of 11.5, its line
  # kept at 14 px like the mockup)
  RESERVES_CLASSES = %w[
    mt-1.5 flex flex-wrap items-center gap-x-2.5 gap-y-0.5 text-xs leading-3.5 font-semibold text-ink
  ].join(" ").freeze
  RESERVE_CLASSES = {
    left: "inline-flex items-center gap-1.25 whitespace-nowrap",
    spent: "inline-flex items-center gap-1.25 whitespace-nowrap font-medium text-muted",
    down: "inline-flex items-center gap-1.25 whitespace-nowrap text-error-ink"
  }.freeze
  GEM_CLASSES = {
    left: "size-1.75 shrink-0 rotate-45 bg-brass",
    spent: "size-1.75 shrink-0 rotate-45 ring-[1.5px] ring-field-line ring-inset",
    down: "size-1.75 shrink-0 rotate-45 bg-error-ink"
  }.freeze
  # A left action is a button: a click marks it played in the story (decision of 4 December)
  RESERVE_BUTTON_CLASSES = "cursor-pointer underline-offset-4 hover:underline".freeze
  # The figures as wide as they are written, like the mockup; the word 4 px under them, where its line set it there
  STAT_VALUE_CLASSES = "block text-[17px] leading-[1.1] font-extrabold".freeze
  STAT_LABEL_CLASSES = "mt-1 text-[9px] leading-[normal] tracking-wider text-muted uppercase".freeze
  STATES_CLASSES = "mt-2 flex h-5.5 min-w-0 items-center gap-2".freeze
  STATES_LIST_CLASSES = "flex min-w-0 items-center gap-1".freeze
  FOOT_CLASSES = "mt-2.5 flex items-center gap-2".freeze
  # « Finir mon tour », « Réagir »: 32 px like every button of a card (WindowControlsHelper), their text 12 px (D2)
  FOOT_BUTTON_CLASSES = %w[
    ml-auto inline-flex h-8 shrink-0 cursor-pointer items-center rounded-lg border text-xs font-semibold
    whitespace-nowrap transition-colors disabled:cursor-default disabled:opacity-50
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  FOOT_BUTTON_TONE_CLASSES = %w[
    border-line bg-surface text-ink hover:bg-surface-raised disabled:hover:bg-surface
    aria-expanded:border-chosen-line aria-expanded:bg-primary-soft aria-expanded:text-primary-soft-ink
  ].join(" ").freeze
  # Once every verb is spent, the plate of the main button: all that is left to do
  END_TURN_CLASSES = {
    left: "#{FOOT_BUTTON_CLASSES} #{FOOT_BUTTON_TONE_CLASSES} px-3",
    nothing_left: "#{FOOT_BUTTON_CLASSES} px-3 border-transparent bg-primary text-primary-ink " \
                  "hover:bg-primary-hover"
  }.freeze
  REACT_CLASSES = "#{FOOT_BUTTON_CLASSES} #{FOOT_BUTTON_TONE_CLASSES} gap-1.5 px-3".freeze
  WHO_PLAYS_CLASSES = "inline-flex h-8 min-w-0 items-center gap-1.5 text-xs font-semibold text-muted".freeze
  DEATH_SAVES_CLASSES = "inline-flex h-8 items-center gap-2 text-xs text-muted".freeze
  DEATH_PIP_CLASSES = {
    empty: "size-2.75 rotate-45 rounded-[2px] ring-[1.5px] ring-field-line ring-inset",
    successes: "size-2.75 rotate-45 rounded-[2px] bg-health",
    failures: "size-2.75 rotate-45 rounded-[2px] bg-error-ink"
  }.freeze

  # :down at 0 hit points while the template counts death saves, :playing on its own turn, else :waiting
  def player_turn_card_situation(character, token)
    return :down if character.death_saves_settings && character.at_zero_hit_points?

    token&.its_turn? ? :playing : :waiting
  end

  # Down on its own turn, the gold of a turn that plays: its player rolls, then ends it
  def player_turn_card_classes(situation, token = nil)
    border = situation == :down && token&.its_turn? ? :playing : situation
    "#{CARD_CLASSES} #{CARD_BORDER_CLASSES.fetch(border)}"
  end

  # « Action bonus » said « Bonus » when the template gives a short word (short): one line from level 1 to 20
  def player_turn_reserve_name(turn_action)
    turn_action["short"].presence || turn_action["label"]
  end

  def player_turn_reserve(token, turn_action)
    key = turn_action["key"]
    state = turn_actions_shown_spent_count(token, key) >= token.turn_actions_available(key) ? :spent : :left
    content = safe_join([*player_turn_reserve_gems(token, key), player_turn_reserve_name(turn_action)])
    return player_turn_reserve_under_way(token, turn_action, content) if state == :left && token.turn_action_spent?(key)
    if state == :spent
      return tag.span(content, class: RESERVE_CLASSES.fetch(state), title: turn_action_name(turn_action, state),
                               data: spec_tag("turn-card.reserve-spent"))
    end
    player_turn_reserve_button(token, turn_action, content)
  end

  # « Mirelle joue », or « ? joue » for a creature the player does not see named
  def player_turn_who_plays(game_room)
    strip = room_turn_strip(game_room)
    strip&.playing&.name || "?"
  end

  def player_turn_death_pips(character, kind, count)
    Array.new(character.death_saves_needed) do |index|
      tag.span(class: DEATH_PIP_CLASSES.fetch(index < count ? kind : :empty), aria: { hidden: true })
    end
  end
end
