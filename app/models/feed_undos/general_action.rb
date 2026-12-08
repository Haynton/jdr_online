module FeedUndos
  # A general action undone by the game master (GeneralActions::Take, decisions of 4 December): the action of the turn
  # comes back, and its effect is undone while that turn lasts (« Foncer »: the speed added to the moves taken away,
  # GeneralActionEffects), the condition it gave taken away. A reaction described by a player (GeneralActions::React)
  # only gives its reaction back
  class GeneralAction < Base
    EVENT_KEYS = %w[general_action_taken improvised_action_taken improvised_reaction_taken].freeze
    QUESTION_KEYS = {
      "improvised_action_taken" => "improvised", "improvised_reaction_taken" => "improvised_reaction"
    }.freeze
    SCOPE = "game_rooms.chat.undo.general_action".freeze

    def self.question(line)
      params = line.event_params
      key = QUESTION_KEYS.fetch(line.event_key, "question")
      ["#{SCOPE}.#{key}",
       { fighter: params["fighter"], action: params["action"], turn_action: turn_action_label(line) }]
    end

    private

    def put_back
      fighter = locked_token("fighter_token_id")
      undo_the_line
      return Result.new(fighter:) unless give_back_the_action(fighter)

      GeneralActionEffects.find(@params["effect"])&.undo(fighter)
      Result.new(fighter:, character: take_back_the_condition(fighter))
    end

    def take_back_the_condition(fighter)
      return unless @params["condition"]

      holder = fighter.conditions_holder.lock!
      holder.remove_condition(@params["condition"])
      holder.save!
      holder
    end
  end
end
