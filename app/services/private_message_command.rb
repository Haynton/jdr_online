# Reads a message typed in the chat of the game room: « /mp Aria Le coffre est piégé » (or « /w », in any language)
# is a private message to Aria, read by its author and her only (decision of 1 December). Who it is for is named
# by the name the table knows them by (their character, else their username) or their username; the game master by
# « MJ » or « GM ». A name may have spaces (« Aria la Rouge »): the longest name found at the start wins. Anything
# else is a message to the whole table
class PrivateMessageCommand
  PREFIXES = %w[/mp /w].freeze

  # recipient: the participation it is for; unknown_name: the name typed when nobody at the table has it ("" when
  # the command names nobody)
  Result = Data.define(:recipient, :text, :unknown_name)

  def initialize(author, typed)
    @author = author
    @typed = typed.to_s
  end

  def call
    prefix, rest = @typed.strip.split(/\s+/, 2)
    return Result.new(recipient: nil, text: @typed, unknown_name: nil) unless command?(prefix)

    rest = rest.to_s
    recipient, name = named_at_start(rest)
    return Result.new(recipient: nil, text: rest, unknown_name: rest.split.first.to_s) unless recipient

    Result.new(recipient: recipient, text: rest[name.length..].strip, unknown_name: nil)
  end

  private

  def command?(prefix)
    PREFIXES.include?(prefix.to_s.downcase)
  end

  # [participation, the name it was called by], the longest name first
  def named_at_start(rest)
    names_of_the_others.sort_by { |(_, name)| -name.length }
                       .find { |(_, name)| rest.match?(/\A#{Regexp.escape(name)}(\s|\z)/i) }
  end

  def names_of_the_others
    others = @author.game_table.participations.accepted.where.not(id: @author.id).includes(:character, :user)
    others.flat_map { |participation| names_of(participation).map { |name| [participation, name] } }
  end

  def names_of(participation)
    names = [participation.played_name, participation.user.username]
    names += game_master_names if participation.game_master?
    names.uniq
  end

  def game_master_names
    I18n.available_locales.map { |language| I18n.t("game_tables.roles.game_master", locale: language) }
  end
end
