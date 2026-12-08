# The deck of spells of a player, out of a fight and on their turn (game_rooms/_spell_deck)
module SpellDecksHelper
  # The targets of a spell that heals and how many it heals at most; « Tous » when those it reaches all fit
  SpellDeckTargets = Data.define(:most, :targets) do
    def whole_group? = most > 1 && targets.count(&:offered?).between?(2, most)
  end
  # unavailable: why it is greyed (UNAVAILABLE_TARGET_LABELS), nil when it may be chosen
  SpellDeckTarget = Data.define(:character, :unavailable) do
    def offered? = unavailable.nil?
  end
  UNAVAILABLE_TARGET_LABELS = { dead: "game_rooms.spell_deck.dead", out_of_range: "game_rooms.spell_deck.out_of_range" }
                              .freeze
  DECK_ID = "game-room-spell-deck".freeze
  FORM_ID = "game-room-spell-deck-form".freeze
  # Why a cast was refused (TurnSpells::Cast::Refused#reason), as its big card says it
  REFUSED_MESSAGES = { refused: "game_rooms.spell_deck.refused", no_target: "game_rooms.spell_deck.no_target",
                       dead_targets: "game_rooms.spell_deck.dead_targets" }.freeze
  # The square of the card that opens the deck, in place of the panel « Sorts » out of a fight
  DECK_PANEL = "spells".freeze
  # The cards of a pile side by side, 8 px apart, when they fit within the width of the card of the player (512 px less
  # its 12 px sides); laid over each other when there are more, so that the deck never grows wider
  CARD_WIDTH = 96
  DECK_WIDTH = 488
  MOST_SHOWN = CARD_WIDTH + 8
  # A card of the deck: the art of the cards of the step, smaller (96 × 117, the ratio 41/50), its words centred like
  # those of the big card (decision of Anthony, 4 December: the cost centred under words on the left looked off); it
  # rises on hover and once chosen, over its neighbours; one that cannot be cast now, its words faded on a card still
  # opaque (data-refused; the whole card faded let the board show through)
  DECK_CARD_CLASSES = %w[
    group/face relative flex aspect-[41/50] w-24 shrink-0 cursor-pointer flex-col items-center overflow-hidden
    rounded-[11px] border border-line bg-surface px-2 pt-2.5 pb-4 text-center text-ink shadow-md
    [--line-art:color-mix(in_srgb,var(--tone)_55%,transparent)] motion-safe:transition motion-safe:duration-150
    hover:z-10 hover:-translate-y-3 hover:border-field-line aria-pressed:z-10 aria-pressed:-translate-y-5
    aria-pressed:border-chosen-line aria-pressed:[--line-art:var(--color-brass)] data-refused:*:opacity-45
    focus-visible:z-10 focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze
  # The big card, in the middle of the screen (decision of Anthony, 4 December; spell_deck_controller.js#place sets its
  # top and its height): the frame of the big card of the Spells step (spells/_card_dialog), the ratio of a tarot card
  BIG_CARD_CLASSES = %w[
    fixed left-1/2 z-50 flex aspect-[7/12] max-w-[calc(100vw-2rem)] -translate-x-1/2 flex-col overflow-hidden
    rounded-[18px] border border-line bg-surface text-ink shadow-2xl
    [--line-art:color-mix(in_srgb,var(--tone)_55%,transparent)]
  ].join(" ").freeze

  # The frame that holds the deck once it is opened (game_rooms/_spell_deck_on_opening)
  CONTENT_FRAME_ID = "game-room-spell-deck-content".freeze

  # The deck above the card, hidden until « Sorts » opens it (open: drawn again open on a refused spell); hand: the
  # hand of the turn card (game_rooms/_spell_hand_region), its row alone above the card
  def spell_deck_region(open: false, hand: false, &)
    tag.div(id: DECK_ID, hidden: !open, role: "region", aria: { label: t("game_rooms.spell_deck.title") },
            class: ["absolute inset-x-0 bottom-full z-30 flex flex-col items-center",
                    hand ? SpellHandsHelper::REGION_CLASSES : "gap-3"],
            data: { spell_deck_target: "deck" }, &)
  end

  # Where the frame of the deck asks for it: the character, and on their turn the token that casts; hand: for the hand
  # of the turn card, the big cards and « Grimoire » without the piles
  def spell_deck_frame_url(character, token: nil, hand: false)
    game_table_spell_deck_path(character.game_table, character_id: character.id, board_token_id: token&.id,
                                                     hand: (true if hand))
  end

  def spell_deck_spells(character)
    castable_spell_groups(character).flat_map { |_title, spells| spells }
  end

  # The spells of the deck by level, the cantrips first: one pile a level, the one of the tab chosen shown
  def spell_deck_piles(spells)
    spells.group_by { |spell| spell["level"].to_i }.sort.to_h
  end

  # The left margin that lays a card over the one before it (a style: the margin depends on how many there are)
  def spell_deck_card_style(index, count)
    return if index.zero?

    shown = [MOST_SHOWN, (DECK_WIDTH - CARD_WIDTH) / (count - 1)].min
    "margin-left: #{shown - CARD_WIDTH}px"
  end

  # Where the big card sends its spell: on the turn of the token, cast with an action of the turn (TurnSpells::Cast);
  # out of a fight, used in the story (TurnSpells::NarrationCast)
  def spell_deck_url(character, token)
    return game_table_board_token_spell_cast_path(character.game_table, token) if token

    game_table_spell_use_path(character.game_table)
  end

  def spell_deck_submit_label(token)
    t(token ? "game_rooms.spell_deck.cast" : "game_rooms.spell_deck.use")
  end

  # What the foot of a small card says: on the turn, the action of the turn it spends (« Action bonus »), else its
  # casting time
  def spell_deck_cost(character, spell, token)
    turn_action = character.game_table.spell_casting.turn_action_of(spell) if token
    return general_action_cost(character.game_table, turn_action) if turn_action

    spell_card_casting_time(summary_spell_entry(spell))
  end

  # Why the spell cannot be cast before it is tried: on the turn, its action used or a casting time that is no action
  # of a turn; a spell of level 1 or more with no slot left to pay it
  def spell_deck_refusal(character, spell, token)
    refusal = spell_cast_refusal(token, spell) if token
    return refusal if refusal

    t("game_rooms.spell_deck.no_slot") if spell["level"].to_i.positive? && spell_deck_slots(character, spell).empty?
  end

  # A spell that needs concentration while another one is held: casting it ends the one held
  def spell_deck_ends_concentration?(character, spell)
    character.concentration_spell.present? && character.game_table.spell_casting.concentration?(spell)
  end

  # Who a spell that heals may be cast on (SpellCasting#healing_of): the characters of the players, the caster first;
  # on a turn, those that fight on the board. The dead greyed (TurnSpells::Healing never heals them), and on a turn
  # those out of its range (TurnSpells::Reach). nil for a spell that heals nothing
  def spell_deck_healing_targets(character, spell, token)
    healing = character.game_table.spell_casting.healing_of(spell, spell["level"])
    return unless healing

    characters = character.game_table.characters.pc.complete.order(:name)
                          .sort_by { |target| target == character ? 0 : 1 }
    targets = characters.map { |target| spell_deck_target(target, reached: true) } unless token
    SpellDeckTargets.new(healing.targets, targets || spell_deck_targets_on_the_board(characters, token, spell))
  end

  def spell_deck_targets_on_the_board(characters, token, spell)
    tokens = token.game_map.board_tokens.where(character_id: characters.map(&:id)).index_by(&:character_id)
    reach = TurnSpells::Reach.new(token, spell)
    characters.filter_map do |target|
      spell_deck_target(target, reached: reach.reaches?(tokens[target.id])) if tokens[target.id]
    end
  end

  def spell_deck_target(character, reached:)
    return SpellDeckTarget.new(character, :dead) if character.dead?

    SpellDeckTarget.new(character, (:out_of_range unless reached))
  end

  def spell_deck_unavailable_label(target)
    t(UNAVAILABLE_TARGET_LABELS.fetch(target.unavailable)) unless target.offered?
  end

  def spell_deck_refused_message(reason)
    t(REFUSED_MESSAGES.fetch(reason, REFUSED_MESSAGES[:refused]))
  end

  def spell_deck_card_id(spell)
    "spell-deck-card-#{spell['key'].to_s.parameterize}"
  end
end
