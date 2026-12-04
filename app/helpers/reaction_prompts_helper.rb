# The window of a player whose character a creature hit, out of its turn (game_rooms/_reaction_prompt, ReactionOffers,
# decisions of Anthony, 4 December): who hits and how, against what, and the spells to answer with
module ReactionPromptsHelper
  PROMPT_ID = "game-room-reaction".freeze

  # The line « En attente de la réaction de Mirelle » of a creature (game_rooms/_reaction_wait)
  def self.wait_id(token) = "reaction-wait-#{token.id}"

  def awaited_reaction_line(game_room)
    ReactionOffers.awaited_line_for(game_room.participation) unless game_room.game_master?
  end

  # The hit of this creature a player still answers, nil without
  def creature_awaited_reaction(token)
    ReactionOffers.awaited_line_of_creature(token)
  end

  def reaction_target(line)
    BoardToken.find_by(id: line.event_params["target_token_id"])
  end

  # The spells to cast now (ReactionOffers::Choices), none for a token removed since
  def reaction_choices(token)
    token ? ReactionOffers::Choices.new(token).call : []
  end

  # « Réaction »: the action of the turn the spells spend, in the words of the template
  def reaction_action_label(token, choices)
    key = choices.first&.turn_action
    token.turn_actions.find { |turn_action| turn_action["key"] == key }&.dig("label") if key
  end

  # « Cimeterre : 18 contre votre CA de 12. », the armour class named as the template shortens it
  def reaction_hit_text(line, token)
    field = token&.character&.defense_field.to_h
    params = line.event_params
    t("game_rooms.reaction_prompt.roll", attack: params["attack"], total: params["total"],
                                         defense: field["abbreviation"].presence || field["label"],
                                         armor_class: params["armor_class"])
  end

  # What the spell spends: « Votre réaction et un emplacement de niveau 1. »
  def reaction_cost_text(choice, action_label)
    action = action_label.to_s.downcase_first
    return t("game_rooms.reaction_prompt.cost", action:) unless choice.slot_level

    t("game_rooms.reaction_prompt.cost_with_slot", action:, level: choice.slot_level)
  end
end
