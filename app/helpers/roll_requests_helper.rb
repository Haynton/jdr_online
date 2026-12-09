# The rolls the game master asks from the game room (RollRequest): the window of the player and the follow-up of the
# game master (the window where they ask: RollRequestDialogHelper)
module RollRequestsHelper
  PROMPT_ID = "game-room-roll-request".freeze
  TRACKER_ID = "game-room-roll-tracker".freeze
  # The faces shown before the roll: one per die the request rolls (two with advantage), at most five
  MOST_DICE_SHOWN = 5
  # The window of the player, framed like the big card of a spell: gold lines (--line-art) read by its inner line and
  # its corners
  PROMPT_CARD_CLASSES = "relative flex flex-col items-center rounded-[18px] border border-line bg-surface px-8 " \
                        "pt-7 pb-8 text-center shadow-2xl " \
                        "[--line-art:color-mix(in_srgb,var(--color-brass)_55%,transparent)]".freeze
  # A die of the window before the roll, or kept by the game master
  ROLL_PROMPT_HIDDEN_DIE_CLASSES =
    "flex size-14 items-center justify-center rounded-xl bg-field text-2xl font-bold text-muted".freeze

  # What a saving throw of concentration says once rolled (RollRequests::ConcentrationSave): kept or lost
  CONCENTRATION_OUTCOMES = { success: "game_rooms.roll_request_prompt.concentration_kept",
                             failure: "game_rooms.roll_request_prompt.concentration_lost" }.freeze

  # Over the title of the window: who asks it, or why the server does (« Garder votre concentration »)
  def roll_prompt_reason(request)
    t(request.concentration? ? "game_rooms.roll_request_prompt.concentration" : "game_rooms.roll_request_prompt.asked")
  end

  # The difficulty of a roll of the game master stays theirs; the one of a concentration is the rule's, said
  def roll_prompt_difficulty(answer)
    return t("game_rooms.roll_request_prompt.difficulty_kept") unless answer.roll_request.concentration?

    t("game_rooms.roll_request_prompt.difficulty", value: answer.difficulty)
  end

  # « Vous gardez votre concentration. » once a saving throw of concentration is rolled, nil for the others
  def roll_prompt_concentration_outcome(answer)
    key = CONCENTRATION_OUTCOMES[answer.outcome] if answer.roll_request.concentration?
    t(key) if key
  end

  # The roll a player still has to make when the room opens; nil for the game master
  def awaited_roll_answer(game_room)
    RollRequestAnswer.awaited_by(game_room.participation) unless game_room.game_master?
  end

  # The request the game master follows when the room opens: the last one still open
  def followed_roll_request(game_room)
    return unless game_room.game_master?

    game_room.game_table.roll_requests.open.includes(answers: [:character, { participation: %i[user character] }]).last
  end

  # « Demander un jet » of the dock of the game master (game_rooms/_action_dock): in the narration and while the turns
  # run, not while the order is set (the rolls of initiative are asked then)
  def action_dock_asks_rolls?(game_room)
    game_room.game_master? && (!combat_turn_by_turn?(game_room) || combat_running?(game_room))
  end

  # The player « Demander un jet » of their quick sheet, or of the card of their turn, asks alone (nil: the whole
  # table): a player whose character is complete, like the window (decision of 5 December: no more « Jet » under each
  # portrait, which moved the whole row)
  def roll_request_sheet_player(game_room, fighter)
    return unless game_room.game_master? && fighter.side == :player

    fighter.character.participation if fighter.character.complete?
  end

  # « Perception », with the ability it rests on beside it in the window (« Sagesse »); the notation of free dice
  def roll_request_title(request)
    request.label || RollRequests::RequestLabel.new(request).text
  end

  # Left out when the title already says it (Anthony's request: « Sauvegarde de Dextérité » over « Dextérité »)
  def roll_request_based_on(request)
    field = request.field
    return unless field

    based_on = RollRequestChoices.new(request.game_table).based_on(field)&.fetch("label")
    based_on unless based_on.nil? || roll_request_title(request).downcase.include?(based_on.downcase)
  end

  # How many dice the window shows: the dice of its mode (advantage rolls two), else the dice asked
  def roll_answer_dice_count(answer)
    [answer.mode ? answer.mode["dice"] : answer.roll_request.count, MOST_DICE_SHOWN].min
  end

  # « +5 », « −1 », « 0 »
  def roll_request_modifier_text(modifier)
    modifier.zero? ? "0" : format("%+d", modifier).sub("-", "−")
  end

  # What the game master reads under the title of the follow-up: the difficulty, the mode, the bonus, how many wait
  def roll_request_details(request)
    [roll_request_difficulty_text(request), request.mode&.fetch("label"), roll_request_bonus_text(request),
     roll_request_awaited_text(request)].compact.join(" · ")
  end

  # Each answer against its own: said on its line (roll_answer_own_difficulty_text)
  def roll_request_difficulty_text(request)
    return if request.answers.any?(&:own_difficulty?) && request.difficulty.nil?
    return t("game_rooms.roll_request_tracker.no_difficulty") unless request.difficulty

    t("game_rooms.roll_request_tracker.difficulty", value: request.difficulty)
  end

  # « DD 14 » on the line of an answer when the answers of its request have their own
  def roll_answer_own_difficulty_text(answer)
    return if answer.roll_request.difficulty || !answer.own_difficulty?

    t("game_rooms.roll_request_tracker.difficulty", value: answer.difficulty)
  end

  def roll_request_bonus_text(request)
    return if request.bonus.zero?

    t("game_rooms.roll_request_tracker.bonus", value: roll_request_modifier_text(request.bonus))
  end

  def roll_request_awaited_text(request)
    awaited = request.answers.count(&:awaited?)
    return t("game_rooms.roll_request_tracker.all_rolled") if awaited.zero?

    t("game_rooms.roll_request_tracker.awaited", count: awaited)
  end

  # One « ? » per die before the roll, and when the game master keeps the result
  def roll_prompt_hidden_faces(answer)
    Array.new(roll_answer_dice_count(answer), "?")
  end

  # Where the result went, under the total
  def roll_prompt_result_note(request)
    return t("game_rooms.roll_request_prompt.sent_to_game_master") if request.result_seen_by == "roller"

    t("game_rooms.roll_request_prompt.written_in_chat")
  end

  # « Redemander »: the same roll, to the same players and creatures
  def roll_request_again_params(request)
    asked = request.slice(:field_key, :sides, :count, :bonus, :mode_key, :difficulty, :result_seen_by).compact
    { roll_request: asked.merge(participation_ids: request.answers.filter_map(&:participation_id),
                                character_ids: request.answers.filter_map(&:character_id),
                                own: request.own_rolls) }
  end

  OUTCOME_KEYS = { success: "game_rooms.roll_request_tracker.success",
                   failure: "game_rooms.roll_request_tracker.failure" }.freeze

  # The words of a success or a failure against the difficulty, nil without one
  def roll_answer_outcome_text(answer)
    t(OUTCOME_KEYS.fetch(answer.outcome)) if answer.outcome
  end

  # The roll of a player, for the card of the project that rolls its dice in the window (shared/_dice_roll_card,
  # like DiceRolls::Animation.params): read again from the answer, the faces of the server
  def roll_prompt_animation(answer)
    { "dice" => answer.dice, "total" => answer.total, "sides" => answer.roll_request.sides,
      "kept" => roll_answer_kept_dice(answer), "bonus" => answer.modifier }
  end

  # The dice that count: all of them, or the best or the worst one with a mode (advantage)
  def roll_answer_kept_dice(answer)
    mode = answer.mode
    return Array(answer.dice) unless mode

    [answer.dice.public_send(DiceRolls::Roller::KEPT_DIE.fetch(mode["keep"]))]
  end
end
