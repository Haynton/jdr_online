# The window of a player whose character may react, out of its turn (game_rooms/_reaction_prompt, ReactionOffers,
# decisions of Anthony, 4 and 9 December): what happened (ReactionTriggers), and what answers it
module ReactionPromptsHelper
  PROMPT_ID = "game-room-reaction".freeze
  # 288 px in the middle of the screen, placed by roll_request_prompt_controller.js; on a phone, 16 px from each side
  DIALOG_CLASSES = %w[
    fixed z-40 m-0 w-72 max-w-[calc(100vw-1.5rem)] overflow-visible border-0 bg-transparent p-0 text-ink outline-none
  ].join(" ").freeze
  # The art of the cards outlined in gold, its halo breathing until the player answers (animate-asking). What it says
  # scrolls inside its frame (BODY_CLASSES), the frame and its corners staying still
  CARD_CLASSES = %w[
    relative flex max-h-[inherit] flex-col overflow-hidden rounded-[18px] border border-chosen-line bg-surface px-5.5
    pt-6 pb-5.5 text-center shadow-lg motion-safe:animate-asking
    [--line-art:color-mix(in_srgb,var(--color-brass)_55%,transparent)]
  ].join(" ").freeze
  # Room for the focus rings of its buttons, which a scrolling box would cut
  BODY_CLASSES = "-m-1 flex min-h-0 flex-col items-center overflow-y-auto p-1".freeze
  MAKE_REACT_ID = "game-room-make-react".freeze
  # The title of the window, by trigger
  TITLE_KEYS = { "hit" => "game_rooms.reaction_prompt.hit", "damage" => "game_rooms.reaction_prompt.damage",
                 "leaves_reach" => "game_rooms.reaction_prompt.leaves_reach",
                 "spell_cast" => "game_rooms.reaction_prompt.spell_cast",
                 "fall" => "game_rooms.reaction_prompt.fall" }.freeze
  # The line under it, by trigger; the hit says its roll (reaction_hit_text)
  DETAIL_KEYS = { "damage" => "game_rooms.reaction_prompt.damage_detail",
                  "leaves_reach" => "game_rooms.reaction_prompt.leaves_reach_detail",
                  "spell_cast" => "game_rooms.reaction_prompt.spell_cast_detail",
                  "fall" => "game_rooms.reaction_prompt.fall_detail" }.freeze

  # The line « En attente de la réaction de Mirelle » of a creature (game_rooms/_reaction_wait)
  def self.wait_id(token) = "reaction-wait-#{token.id}"

  def awaited_reaction_line(game_room)
    ReactionOffers.awaited_line_for(game_room.participation) unless game_room.game_master?
  end

  # The hit of this creature a player still answers, nil without
  def creature_awaited_reaction(token)
    ReactionOffers.awaited_line_of_creature(token)
  end

  # The creatures that may strike the character who plays (game_rooms/_make_react), one line each
  def make_react_lines(game_table)
    ReactionOffers.creature_lines_awaited(game_table).to_a.uniq { |line| line.event_params["creature_token_id"] }
  end

  # « Réaction »: the action an attack of opportunity spends, in the words of the template
  def make_react_action_label(line)
    token = BoardToken.find_by(id: line.event_params["creature_token_id"])
    key = line.game_table.weapon_attack_rules["opportunity_turn_action"]
    token&.turn_actions&.find { |turn_action| turn_action["key"] == key }&.dig("label") if key
  end

  def reaction_target(line)
    BoardToken.find_by(id: line.event_params["target_token_id"])
  end

  def reaction_trigger(line) = ReactionOffers.trigger_of(line)

  # « Gobelin vous touche »
  def reaction_title(line)
    t(TITLE_KEYS.fetch(reaction_trigger(line)), creature: line.event_params["creature"])
  end

  # « Cimeterre : 18 contre votre CA de 12. », « Cimeterre : 7 dégâts. »
  def reaction_detail(line, token)
    trigger = reaction_trigger(line)
    return reaction_hit_text(line, token) if trigger == ReactionTriggers::Hit::KEY

    t(DETAIL_KEYS.fetch(trigger), attack: line.event_params["attack"], damage: line.event_params["damage"])
  end

  # The spells to cast now (ReactionOffers::Choices), those that answer the trigger when one is given; none for a token
  # removed since
  def reaction_choices(token, trigger: nil)
    token ? ReactionOffers::Choices.new(token, trigger:).call : []
  end

  def reaction_opportunity_lines(token, line)
    token ? ReactionOffers::Choices.new(token, trigger: reaction_trigger(line)).opportunity_lines : []
  end

  # « Réaction »: the action of the turn the answers spend, in the words of the template
  def reaction_action_label(token, choices, opportunity_lines = [])
    key = choices.first&.turn_action
    key ||= token.character.game_table.weapon_attack_rules["opportunity_turn_action"] if opportunity_lines.any?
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
