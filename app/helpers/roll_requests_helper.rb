# The rolls the game master asks from the game room (RollRequest): the window of the player and the follow-up of the
# game master (the window where they ask: RollRequestDialogHelper)
module RollRequestsHelper
  PROMPT_ID = "game-room-roll-request".freeze
  TRACKER_ID = "game-room-roll-tracker".freeze
  # The faces shown before the roll: one per die the request rolls (two with advantage), at most five
  MOST_DICE_SHOWN = 5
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

  def roll_request_based_on(request)
    field = request.field
    RollRequestChoices.new(request.game_table).based_on(field)&.fetch("label") if field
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

  # A big die of the window: a face, or « ? » before the roll; the dropped one of a mode fades
  def roll_prompt_die_classes(kept)
    base = "flex size-14 items-center justify-center rounded-xl bg-field text-2xl font-bold text-ink tabular-nums"
    kept ? base : "#{base} opacity-40 line-through"
  end

  # The faces rolled, or one « ? » per die before the roll, and when the game master keeps the result
  def roll_prompt_faces(answer, shown:)
    return roll_answer_faces(answer) if answer.rolled? && shown

    Array.new(roll_request_dice_count(answer.roll_request)) { ["?", true] }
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

  # The kept dice stand out; the dropped one of a mode (advantage) fades
  def roll_answer_faces(answer)
    kept = Array(answer.dice).dup
    mode = answer.roll_request.mode
    kept = [answer.dice.public_send(DiceRolls::Roller::KEPT_DIE.fetch(mode["keep"]))] if mode
    answer.dice.first(MOST_DICE_SHOWN).map do |value|
      index = kept.index(value)
      kept.delete_at(index) if index
      [value, !index.nil?]
    end
  end
end
