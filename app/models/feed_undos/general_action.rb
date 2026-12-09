module FeedUndos
  # A general action undone by the game master (GeneralActions::Take, decisions of 4 December): the action of the turn
  # comes back, and its effect is undone while that turn lasts (« Foncer »: the speed added to the moves taken away,
  # GeneralActionEffects); its use, its heal and the condition it gave, even after that turn. A reaction described by
  # a player (GeneralActions::React) only gives its reaction back
  class GeneralAction < Base
    EVENT_KEYS = %w[general_action_taken general_action_healed improvised_action_taken improvised_reaction_taken].freeze
    QUESTION_KEYS = {
      "improvised_action_taken" => "improvised", "improvised_reaction_taken" => "improvised_reaction"
    }.freeze
    SCOPE = "game_rooms.chat.undo.general_action".freeze

    # One paid by a resource alone (Action Surge) keeps its resource instead
    def self.undoable?(params) = super || params.key?("resource")

    def self.question(line)
      params = line.event_params
      key = params["turn_action"] ? QUESTION_KEYS.fetch(line.event_key, "question") : "resource"
      ["#{SCOPE}.#{key}",
       { fighter: params["fighter"], action: params["action"], turn_action: turn_action_label(line) }]
    end

    private

    def put_back
      fighter = locked_token("fighter_token_id")
      undo_the_line
      return Result.new(fighter:) unless fighter

      undo_what_lasted_its_turn(fighter)
      character = give_back_the_use(fighter)
      holder = take_back_the_condition(fighter)
      Result.new(fighter:, character: holder || character, healed: take_back_the_healed(character))
    end

    # The action of the turn and what lasted only that turn (« Foncer », an action gained); a use, a heal and a
    # condition come back whenever it is undone
    def undo_what_lasted_its_turn(fighter)
      GeneralActionEffects.find(@params["effect"])&.undo(fighter, @params) if action_given_back?(fighter)
    end

    # An action that spends no action of the turn (Action Surge) is undone while its fighter plays
    def action_given_back?(fighter)
      @params["turn_action"] ? give_back_the_action(fighter) : fighter.its_turn?
    end

    def give_back_the_use(fighter)
      return unless @params["resource"]

      character = fighter.character.lock!
      resource = character.resource(@params["resource"])
      character.change_resource(resource, -1) if resource
      character.save!
      character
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
