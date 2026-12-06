# A line of the feed of a game room (decision of 26 November: one table for what the table reads, in its order). A
# message is typed by someone at the table; an event is written by the server when something happens (an item given),
# kept as a key and its values and translated when it is shown, so that each reader sees it in their language. The
# feed is only read and written through feed_of and record_event: if the AI calls get their own table one day
# (ai_requests), nothing else changes. Each new line is sent live to the table (GameTableChannel); a line for the
# game master only (a hidden roll of dice) goes to the stream of the game master, and is never read by a player. Sent
# live, a line is rendered once for everyone: an event then carries its text in every language (GameRoomChatHelper)
class ChatMessage < ApplicationRecord
  KINDS = %w[message event].freeze
  BODY_MAX_LENGTH = 1000
  FEED_SIZE = 50
  EVENT_KEYS = %w[
    item_given item_handed_over item_transferred money_given spells_changed dice_rolled dice_rolled_by_game_master
    initiative_rolled initiative_typed death_save_success death_save_failure death_save_critical_failure
    death_save_revived death_save_stable death_save_dead death_save_hit resource_used resource_pool_used
    spell_slot_spent hit_die_spent weapon_masteries_changed level_granted level_reached level_reached_rolled
    class_choices_changed spell_copied experience_given experience_taken map_event_triggered entered_room
    game_master_entered_room creature_attack_rolled creature_attack_hit creature_attack_missed creature_damage_rolled
    creature_damage_dealt roll_asked roll_answered free_dice_answered weapon_attack_hit weapon_attack_critical
    weapon_attack_missed general_action_taken improvised_action_taken item_used weapon_drawn weapon_stowed spell_cast
    spell_cast_with_slot concentration_ended reaction_ignored stance_taken stance_ended
  ].freeze
  FEED_TARGET = "game-room-chat-feed".freeze

  belongs_to :game_table
  belongs_to :user, optional: true
  # Who a private message is for (PrivateMessageCommand); their name stays on the line (recipient_name)
  belongs_to :recipient, class_name: "User", optional: true

  # Set by post: what was typed (given back in the field when the message is refused), and the name typed after « /mp »
  # when nobody at the table has it, or when two people have it
  attr_accessor :typed_text, :unknown_recipient, :shared_recipient

  validates :kind, inclusion: { in: KINDS }
  # Before the text: « /mp » alone has no text either, and the name is what is missing
  validate :recipient_known, if: :message?
  validates :body, presence: true, length: { maximum: BODY_MAX_LENGTH }, if: :message?
  validates :event_key, inclusion: { in: EVENT_KEYS }, if: :event?

  normalizes :body, with: lambda(&:strip)

  after_create_commit :send_to_table

  # The last lines of the feed of a table, the oldest first (the order in which they are read). A private message only
  # for its author and the one it is for (reader)
  def self.feed_of(game_table, game_master: false, reader: nil)
    lines = game_table.chat_messages
    lines = lines.where(game_master_only: false) unless game_master
    visible = lines.where(recipient_name: nil)
    visible = visible.or(lines.where(user: reader)).or(lines.where(recipient: reader)) if reader
    visible.order(created_at: :desc, id: :desc).limit(FEED_SIZE).includes(:user).reverse
  end

  # The author is written under the name of their character (« MJ » for the game master, shown in each language);
  # « /mp Aria … » is a private message to Aria (PrivateMessageCommand)
  def self.post(game_table, user, typed)
    author = game_table.participations.includes(:character).find_by!(user: user)
    command = PrivateMessageCommand.new(author, typed).call
    game_table.chat_messages.create(kind: "message", user: user, body: command.text, typed_text: typed,
                                    author_name: author.played_name, author_game_master: author.game_master?,
                                    **recipient_attributes(command), unknown_recipient: command.unknown_name,
                                    shared_recipient: command.shared_name)
  end

  def self.recipient_attributes(command)
    recipient = command.recipient
    return {} unless recipient

    { recipient: recipient.user, recipient_name: recipient.played_name,
      recipient_game_master: recipient.game_master? }
  end
  private_class_method :recipient_attributes

  # between: [author, reader], two participations: a line only they read, like a private message (the result of a roll
  # the game master asked, kept between the player and them: RollRequests::Audience)
  def self.record_event(game_table, event_key, game_master_only: false, between: nil, **event_params)
    game_table.chat_messages.create!(kind: "event", event_key: event_key.to_s, event_params: event_params,
                                     game_master_only: game_master_only, **private_event_attributes(between))
  end

  def self.private_event_attributes(between)
    return {} unless between

    author, reader = between
    { user: author.user, author_name: author.played_name, author_game_master: author.game_master?,
      recipient: reader.user, recipient_name: reader.played_name, recipient_game_master: reader.game_master? }
  end
  private_class_method :private_event_attributes

  def message?
    kind == "message"
  end

  def event?
    kind == "event"
  end

  def private?
    recipient_name.present?
  end

  # Undone by the game master (FeedUndos): struck through in the feed
  def undone?
    undone_at.present?
  end

  # A line changed (undone): drawn again in the feed of those who read it
  def send_again_to_table
    game_table.in_its_language do
      audiences.each do |audience|
        Turbo::StreamsChannel.broadcast_replace_to(*audience, target: ActionView::RecordIdentifier.dom_id(self),
                                                              partial: "game_rooms/chat_line", locals: { line: self })
      end
    end
  end

  private

  def send_to_table
    game_table.in_its_language do
      audiences.each do |audience|
        Turbo::StreamsChannel.broadcast_append_to(*audience, target: FEED_TARGET, partial: "game_rooms/chat_line",
                                                             locals: { line: self })
      end
    end
  end

  # A private message goes to the stream of its author and to the one of who it is for: their own participation for a
  # player, the stream of the game master for the game master (GameTableChannel)
  def audiences
    return [[game_table, GameTableChannel::GAME_MASTER_AUDIENCE]] if game_master_only?
    return [[game_table]] unless private?

    game_table.participations.where(user_id: [user_id, recipient_id]).map { |participation| audience_of(participation) }
  end

  def audience_of(participation)
    participation.game_master? ? [game_table, GameTableChannel::GAME_MASTER_AUDIENCE] : [game_table, participation]
  end

  # « /mp » with a name nobody at the table has, with no name, or with a name two people have
  def recipient_known
    return errors.add(:body, :shared_recipient, name: shared_recipient) if shared_recipient
    return if unknown_recipient.nil?

    errors.add(:body, unknown_recipient.empty? ? :no_recipient : :unknown_recipient, name: unknown_recipient)
  end
end
