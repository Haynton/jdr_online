# What the chat of the game room shows of a line of its feed (ChatMessage), and its field
module GameRoomChatHelper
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
