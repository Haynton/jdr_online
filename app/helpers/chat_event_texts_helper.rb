# The text of a line of the feed written by the server, in the language of each reader: the key of its translation
# for each key of a line (ChatMessage::EVENT_KEYS), its values written in it (GameRoomChatHelper#chat_event_sentence)
module ChatEventTextsHelper
  # The text of each event, written once (a key per event, never built from its name)
  CHAT_EVENT_TEXTS = {
    "item_given" => "game_rooms.chat.events.item_given", "money_given" => "game_rooms.chat.events.money_given",
    "item_handed_over" => "game_rooms.chat.events.item_handed_over",
    "money_handed_over" => "game_rooms.chat.events.money_handed_over",
    "item_transferred" => "game_rooms.chat.events.item_transferred",
    "spells_changed" => "game_rooms.chat.events.spells_changed",
    "spell_copied" => "game_rooms.chat.events.spell_copied", "dice_rolled" => "game_rooms.chat.events.dice_rolled_html",
    "dice_rolled_by_game_master" => "game_rooms.chat.events.dice_rolled_by_game_master_html",
    "initiative_rolled" => "game_rooms.chat.events.initiative_rolled_html",
    "initiative_typed" => "game_rooms.chat.events.initiative_typed_html",
    "creature_attack_rolled" => "game_rooms.chat.events.creature_attack_rolled_html",
    "creature_attack_hit" => "game_rooms.chat.events.creature_attack_hit_html",
    "creature_attack_missed" => "game_rooms.chat.events.creature_attack_missed_html",
    "creature_damage_rolled" => "game_rooms.chat.events.creature_damage_rolled_html",
    "creature_damage_dealt" => "game_rooms.chat.events.creature_damage_dealt_html",
    "roll_asked" => "game_rooms.chat.events.roll_asked_html", "resource_used" => "game_rooms.chat.events.resource_used",
    "roll_answered" => "game_rooms.chat.events.roll_answered_html",
    "free_dice_answered" => "game_rooms.chat.events.free_dice_answered_html",
    "weapon_attack_hit" => "game_rooms.chat.events.weapon_attack_hit_html",
    "weapon_attack_critical" => "game_rooms.chat.events.weapon_attack_critical_html",
    "weapon_attack_missed" => "game_rooms.chat.events.weapon_attack_missed_html",
    "general_action_taken" => "game_rooms.chat.events.general_action_taken",
    "general_action_healed" => "game_rooms.chat.events.general_action_healed_html",
    "save_damage_rolled" => "game_rooms.chat.events.save_damage_rolled_html",
    "save_damage_failed" => "game_rooms.chat.events.save_damage_failed_html",
    "save_damage_halved" => "game_rooms.chat.events.save_damage_halved_html",
    "save_damage_avoided" => "game_rooms.chat.events.save_damage_avoided_html",
    "improvised_action_taken" => "game_rooms.chat.events.improvised_action_taken",
    "improvised_reaction_taken" => "game_rooms.chat.events.improvised_reaction_taken",
    "item_used" => "game_rooms.chat.events.item_used", "weapon_drawn" => "game_rooms.chat.events.weapon_drawn",
    "weapon_stowed" => "game_rooms.chat.events.weapon_stowed", "spell_cast" => "game_rooms.chat.events.spell_cast",
    "spell_cast_with_slot" => "game_rooms.chat.events.spell_cast_with_slot",
    "concentration_ended" => "game_rooms.chat.events.concentration_ended",
    "stance_taken" => "game_rooms.chat.events.stance_taken", "stance_ended" => "game_rooms.chat.events.stance_ended",
    "reaction_ignored" => "game_rooms.chat.events.reaction_ignored",
    "reach_left" => "game_rooms.chat.events.reach_left",
    "creature_reach_left" => "game_rooms.chat.events.creature_reach_left",
    "creature_spell_announced" => "game_rooms.chat.events.creature_spell_announced",
    "fall_announced" => "game_rooms.chat.events.fall_announced",
    "told_opportunity_miss" => "game_rooms.chat.events.told_opportunity_miss_html",
    "told_opportunity_hit" => "game_rooms.chat.events.told_opportunity_hit_html",
    "told_creature_miss" => "game_rooms.chat.events.told_creature_miss_html",
    "told_creature_hit" => "game_rooms.chat.events.told_creature_hit_html",
    "death_save_success" => "game_rooms.chat.events.death_save_success",
    "death_save_failure" => "game_rooms.chat.events.death_save_failure",
    "death_save_critical_failure" => "game_rooms.chat.events.death_save_critical_failure",
    "death_save_revived" => "game_rooms.chat.events.death_save_revived",
    "death_save_stable" => "game_rooms.chat.events.death_save_stable",
    "death_save_hit" => "game_rooms.chat.events.death_save_hit",
    "death_save_dead" => "game_rooms.chat.events.death_save_dead",
    "resource_pool_used" => "game_rooms.chat.events.resource_pool_used",
    "spell_slot_spent" => "game_rooms.chat.events.spell_slot_spent",
    "weapon_masteries_changed" => "game_rooms.chat.events.weapon_masteries_changed",
    "map_event_triggered" => "game_rooms.chat.events.map_event_triggered",
    "hidden_creature_bumped" => "game_rooms.chat.events.hidden_creature_bumped",
    "level_granted" => "game_rooms.chat.events.level_granted",
    "level_reached" => "game_rooms.chat.events.level_reached",
    "hit_die_spent" => "game_rooms.chat.events.hit_die_spent", "entered_room" => "game_rooms.chat.events.entered_room",
    "level_reached_rolled" => "game_rooms.chat.events.level_reached_rolled",
    "class_choices_changed" => "game_rooms.chat.events.class_choices_changed",
    "experience_given" => "game_rooms.chat.events.experience_given",
    "experience_taken" => "game_rooms.chat.events.experience_taken",
    "game_master_entered_room" => "game_rooms.chat.events.game_master_entered_room"
  }.freeze

  # A list among the values (the dice of a roll) reads « 7, 15 »
  def chat_event_text(line)
    values = line.event_params.transform_values { |value| value.is_a?(Array) ? value.join(", ") : value }
    # count stays a number, for the plural; count_text is written in the numbers of the reader (« 23 000 »)
    values["count_text"] = number_with_delimiter(values["count"]) if values["count"].is_a?(Integer)
    values.merge!(chat_event_added_texts(line.event_params))
    t(weapon_damage_pending_text_key(line) || CHAT_EVENT_TEXTS.fetch(line.event_key), **values.symbolize_keys)
  end
end
