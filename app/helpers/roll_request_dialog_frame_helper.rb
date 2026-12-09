# The look of the window « Demander un jet » (game_rooms/_roll_request_dialog), apart from what it offers
# (RollRequestDialogHelper): its golden frame, the kinds of roll as the tabs of a binder, the difficulties offered
module RollRequestDialogFrameHelper
  # The window, framed in gold like the card of a roll (RollRequestsHelper::PROMPT_CARD_CLASSES), the tone of its lines
  # in --line-art
  DIALOG_CLASSES = %w[
    relative m-auto max-h-[calc(100dvh-2rem)] w-[min(560px,calc(100vw-2rem))] flex-col overflow-hidden rounded-[18px]
    border border-line bg-surface p-0 text-ink shadow-2xl outline-none backdrop:bg-black/40 open:flex
    [--line-art:color-mix(in_srgb,var(--color-brass)_55%,transparent)]
  ].join(" ").freeze
  # The kinds of roll (Caractéristiques, Jets de sauvegarde, Compétences, Dés libres) as the tabs of a binder, like
  # those of the windows (WindowTabsHelper; Anthony, 6 December: « système d'onglet peut être plus clair »): the
  # chosen one joined to the page of its fields under it, the others muted, as if behind
  KIND_TAB_LIST_CLASSES = %w[
    flex items-end gap-1 overflow-x-auto px-7 shadow-[inset_0_-1px_0_var(--color-line)] no-scrollbar
  ].join(" ").freeze
  KIND_TAB_CLASSES = %w[
    flex h-8 shrink-0 cursor-pointer items-center rounded-t-lg border border-transparent px-3 text-xs font-medium
    whitespace-nowrap text-muted transition-colors hover:text-ink has-checked:border-line has-checked:border-b-page
    has-checked:bg-page has-checked:font-semibold has-checked:text-ink
    has-focus-visible:ring-2 has-focus-visible:ring-focus-ring has-focus-visible:ring-inset
  ].join(" ").freeze
  # A difficulty offered under the number (game_tables/roll_difficulties/index): a small pill, its number in bold
  DIFFICULTY_OFFER_CLASSES = %w[
    inline-flex h-6 cursor-pointer items-center gap-1 rounded-full border border-line px-2.5 text-[11px] text-ink
    whitespace-nowrap transition-colors hover:border-chosen-line hover:bg-primary-soft
    aria-pressed:border-chosen-line aria-pressed:bg-primary-soft aria-pressed:text-primary-soft-ink
  ].join(" ").freeze

  # The difficulty a creature's texts write (« DD 13 »), put in the window opened from its turn card: only when it
  # writes one, several leave the choice to the game master
  def roll_request_opener_difficulty(game_table, fighter)
    return if fighter.side == :player

    difficulties = RollRequests::Difficulties.new(game_table).written_by(fighter.character)
    difficulties.first if difficulties.one?
  end

  # The creature whose turn it is, its action spent by a damage asked from its card (RollRequests::CreatureActionSpent)
  def roll_request_opener_actor(fighter)
    token = fighter.token
    return {} if fighter.side == :player || token.nil? || token.attack_turn_action.nil?

    { actor_token_id: token.id }
  end

  def roll_request_dialog_classes
    DIALOG_CLASSES
  end

  def roll_request_difficulty_offer_classes
    DIFFICULTY_OFFER_CLASSES
  end

  def roll_request_kind_tab_list_classes
    KIND_TAB_LIST_CLASSES
  end

  def roll_request_kind_tab_classes
    KIND_TAB_CLASSES
  end
end
