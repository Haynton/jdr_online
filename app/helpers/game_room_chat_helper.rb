# What the chat of the game room shows of a line of its feed (ChatMessage), and its field
module GameRoomChatHelper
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
    "improvised_action_taken" => "game_rooms.chat.events.improvised_action_taken",
    "improvised_reaction_taken" => "game_rooms.chat.events.improvised_reaction_taken",
    "item_used" => "game_rooms.chat.events.item_used", "weapon_drawn" => "game_rooms.chat.events.weapon_drawn",
    "weapon_stowed" => "game_rooms.chat.events.weapon_stowed", "spell_cast" => "game_rooms.chat.events.spell_cast",
    "spell_cast_with_slot" => "game_rooms.chat.events.spell_cast_with_slot",
    "concentration_ended" => "game_rooms.chat.events.concentration_ended",
    "stance_taken" => "game_rooms.chat.events.stance_taken", "stance_ended" => "game_rooms.chat.events.stance_ended",
    "reaction_ignored" => "game_rooms.chat.events.reaction_ignored",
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
    "level_granted" => "game_rooms.chat.events.level_granted",
    "map_event_triggered" => "game_rooms.chat.events.map_event_triggered",
    "hidden_creature_bumped" => "game_rooms.chat.events.hidden_creature_bumped",
    "level_reached" => "game_rooms.chat.events.level_reached",
    "hit_die_spent" => "game_rooms.chat.events.hit_die_spent", "entered_room" => "game_rooms.chat.events.entered_room",
    "level_reached_rolled" => "game_rooms.chat.events.level_reached_rolled",
    "class_choices_changed" => "game_rooms.chat.events.class_choices_changed",
    "experience_given" => "game_rooms.chat.events.experience_given",
    "experience_taken" => "game_rooms.chat.events.experience_taken",
    "game_master_entered_room" => "game_rooms.chat.events.game_master_entered_room"
  }.freeze

  # A message in a bubble, rectangular with rounded corners (decision): the others on surface-raised, the reader's own
  # in gold (primary-soft) with a fine gold contour inside, like the game master badge (without it, the dark gold
  # barely stood out from the chat). Only ink in a bubble: muted would fall under 4.5 on them
  BUBBLE_CLASSES = %w[
    max-w-[85%] rounded-xl bg-surface-raised px-3.5 py-2 text-sm break-words whitespace-pre-wrap text-ink
    group-data-own:bg-primary-soft group-data-own:ring-1 group-data-own:ring-primary-soft-ink/50
    group-data-own:ring-inset
  ].join(" ").freeze

  # An event stands out from the messages (decision): the whole width, on the page color, framed, in ink. The total of
  # a roll of dice is its only number in bold, a size up (decision of 1 December: its dice and arrow were unreadable)
  EVENT_CLASSES = %w[
    flex items-start gap-2 rounded-lg border border-line bg-page px-3 py-2 text-xs leading-5 text-ink
    [&_strong]:text-sm [&_strong]:font-bold
  ].join(" ").freeze

  # Over the bottom of the feed, while the reader is further up and new lines came
  NEW_MESSAGES_BUTTON_CLASSES = %w[
    absolute bottom-2 left-1/2 flex -translate-x-1/2 items-center gap-1 rounded-full border border-line bg-surface
    px-3 py-1 text-xs font-semibold whitespace-nowrap text-ink shadow-md hover:bg-surface-raised
  ].join(" ").freeze

  # The look of the other fields, without their fixed height (the text area grows with its text, up to 128 px)
  FIELD_CLASSES = (
    (SimpleFormFieldClasses::INPUT.split - %w[h-10 py-1.5]) +
    %w[min-h-10 max-h-32 min-w-0 flex-1 resize-none py-[9px] leading-5]
  ).join(" ").freeze

  # An eye crossed out for a line the game master alone reads, a padlock for one between a player and them
  def chat_event_icon(line)
    return "shared/icons/eye_off" if line.game_master_only?
    return "shared/icons/lock" if line.private?

    "shared/icons/scroll_text"
  end

  # A line for the game master only (a hidden roll, a spell slot spent) begins by saying so, and so does a line
  # between a player and the game master (the result of a roll they asked)
  # A line undone by the game master (FeedUndos) says so first, its words struck through
  def chat_event_sentence(line)
    notices = [(t("game_rooms.chat.undo.done") if line.undone?), chat_event_notice(line)].compact
    text = line.undone? ? tag.s(chat_event_text(line), class: "text-muted") : chat_event_text(line)
    return text if notices.empty?

    safe_join([*notices.map { |notice| tag.span(notice, class: "font-semibold") }, text], " · ")
  end

  def chat_event_notice(line)
    return t("game_rooms.chat.game_master_only") if line.game_master_only?

    t("game_rooms.chat.between_player_and_game_master") if line.private?
  end

  # A list among the values (the dice of a roll) reads « 7, 15 »
  def chat_event_text(line)
    values = line.event_params.transform_values { |value| value.is_a?(Array) ? value.join(", ") : value }
    # count stays a number, for the plural; count_text is written in the numbers of the reader (« 23 000 »)
    values["count_text"] = number_with_delimiter(values["count"]) if values["count"].is_a?(Integer)
    values.merge!(chat_event_added_texts(line.event_params))
    t(weapon_damage_pending_text_key(line) || CHAT_EVENT_TEXTS.fetch(line.event_key), **values.symbolize_keys)
  end

  # The name of the author, kept on the line: the line stays when the account is deleted. The game master is « MJ »,
  # in the language of the table
  def chat_author_name(line)
    return t("game_tables.roles.game_master") if line.author_game_master?

    line.author_name.presence || t("game_rooms.chat.former_player")
  end

  # Who a private message is for: « MJ » for the game master, in the language of the text around it
  def chat_recipient_name(line)
    line.recipient_game_master? ? t("game_tables.roles.game_master") : line.recipient_name
  end

  def chat_field_described_by(refused_message)
    ["game-room-chat-hint", ("game-room-chat-error" if refused_message)].compact.join(" ")
  end
end
