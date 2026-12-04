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
  # The pill « Jet » under a player in the strip of the game master, out of the turns (the narration)
  STRIP_ROLL_BUTTON_CLASSES = "mt-1 flex h-6 cursor-pointer items-center gap-1 rounded-full border border-line " \
                              "bg-surface px-2 text-[11px] font-semibold whitespace-nowrap text-ink " \
                              "hover:bg-surface-raised focus-visible:outline-2 focus-visible:outline-focus-ring".freeze

  # The roll a player still has to make when the room opens; nil for the game master
  def awaited_roll_answer(game_room)
    RollRequestAnswer.awaited_by(game_room.participation) unless game_room.game_master?
  end

  # The request the game master follows when the room opens: the last one still open
  def followed_roll_request(game_room)
    return unless game_room.game_master?

    game_room.game_table.roll_requests.open.includes(answers: { participation: %i[user character] }).last
  end

  # The game master asks a roll from the strip of the fighters while no turn by turn runs
  def roll_requests_from_strip?(game_room)
    game_room.game_master? && !combat_turn_by_turn?(game_room)
  end

  # The player the pill « Jet » under their portrait asks: a player whose character is complete, like the window
  def roll_request_strip_player(game_room, group)
    return unless roll_requests_from_strip?(game_room) && group.side == :player

    character = group.fighters.first.character
    character.participation if character.complete?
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

  # How many dice the window shows: the dice of a mode (advantage rolls two), else the dice asked
  def roll_request_dice_count(request)
    [request.mode ? request.mode["dice"] : request.count, MOST_DICE_SHOWN].min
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

  def roll_request_difficulty_text(request)
    return t("game_rooms.roll_request_tracker.no_difficulty") unless request.difficulty

    t("game_rooms.roll_request_tracker.difficulty", value: request.difficulty)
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
    Array.new(roll_request_dice_count(answer.roll_request), "?")
  end

  # Where the result went, under the total
  def roll_prompt_result_note(request)
    return t("game_rooms.roll_request_prompt.sent_to_game_master") if request.result_seen_by == "roller"

    t("game_rooms.roll_request_prompt.written_in_chat")
  end

  # « Redemander »: the same roll, to the same players
  def roll_request_again_params(request)
    asked = request.slice(:field_key, :sides, :count, :bonus, :mode_key, :difficulty, :result_seen_by).compact
    { roll_request: asked.merge(participation_ids: request.answers.map(&:participation_id)) }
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
    mode = answer.roll_request.mode
    return Array(answer.dice) unless mode

    [answer.dice.public_send(DiceRolls::Roller::KEPT_DIE.fetch(mode["keep"]))]
  end

  # The kept dice stand out; the dropped one of a mode (advantage) fades
  def roll_answer_faces(answer)
    kept = roll_answer_kept_dice(answer).dup
    answer.dice.first(MOST_DICE_SHOWN).map do |value|
      index = kept.index(value)
      kept.delete_at(index) if index
      [value, !index.nil?]
    end
  end
end
