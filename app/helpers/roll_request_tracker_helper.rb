# What the follow-up of the game master says (game_rooms/_roll_request_tracker): under its title, the difficulty, the
# mode, the bonus, the damage at stake and how many wait; on each line, its own difficulty and its outcome
module RollRequestTrackerHelper
  # Under the title of the follow-up
  def roll_request_details(request)
    [roll_request_difficulty_text(request), request.mode&.fetch("label"), roll_request_bonus_text(request),
     roll_request_damage_text(request), roll_request_awaited_text(request)].compact.join(" · ")
  end

  # The damage the difficulty decides (RollRequests::SaveDamage): « 16d6 feu, moitié sur une réussite »
  def roll_request_damage_text(request)
    return if request.damage.blank?

    key = request.half_on_success ? "damage_half" : "damage"
    t("game_rooms.roll_request_tracker.#{key}", damage: request.damage)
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

  OUTCOME_KEYS = { success: "game_rooms.roll_request_tracker.success",
                   failure: "game_rooms.roll_request_tracker.failure" }.freeze

  # The words of a success or a failure against the difficulty, nil without one
  def roll_answer_outcome_text(answer)
    t(OUTCOME_KEYS.fetch(answer.outcome)) if answer.outcome
  end
end
