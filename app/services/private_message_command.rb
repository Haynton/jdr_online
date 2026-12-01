# Reads a message typed in the chat of the game room: « /mp Aria Le coffre est piégé » (or « /w », in any language)
# is a private message to Aria, read by its author and her only (decision of 1 December). Who it is for is named by
# the name the table knows them by (Participation#played_name: their character, else their username while they have
# none), the game master by « MJ » or « GM »; compared without the case nor the accents (PlayedName). A name may have
# spaces (« Aria la Rouge »): the longest name found at the start wins. A name two people share (a character saved
# before the rule, a username) is refused rather than guessed (Julien's review of 1 December). Anything else is a
# message to the whole table
class PrivateMessageCommand
  PREFIXES = %w[/mp /w].freeze

  # recipient: the participation it is for; unknown_name: the name typed when nobody at the table has it ("" when
  # the command names nobody); shared_name: the name typed when two people have it
  Result = Data.define(:recipient, :text, :unknown_name, :shared_name)

  def initialize(author, typed)
    @author = author
    @typed = typed.to_s
  end

  def call
    prefix, rest = @typed.strip.split(/\s+/, 2)
    return result(text: @typed) unless command?(prefix)

    words = rest.to_s.split(/(\s+)/)
    name_words = longest_name_at_start(words)
    return result(text: rest.to_s, unknown_name: words.first.to_s) unless name_words

    named(name_words, words)
  end

  private

  def command?(prefix)
    PREFIXES.include?(prefix.to_s.downcase)
  end

  def named(name_words, words)
    name = words.first(name_words).join
    text = words.drop(name_words).join.strip
    recipients = people_named[PlayedName.key(name)]
    return result(text: text, shared_name: name) if recipients.size > 1

    result(recipient: recipients.first, text: text)
  end

  # How many pieces of the text (words and the spaces between them) make the longest name of the table at its start
  def longest_name_at_start(words)
    word_counts = (1..words.size).step(2).to_a.reverse
    word_counts.find { |count| people_named.key?(PlayedName.key(words.first(count).join)) }
  end

  # The people of the table but the author, by the key of each of their names
  def people_named
    @people_named ||= others.each_with_object(Hash.new { |hash, key| hash[key] = [] }) do |participation, names|
      names_of(participation).each { |name| names[PlayedName.key(name)] |= [participation] }
    end
  end

  def others
    @author.game_table.participations.accepted.where.not(id: @author.id).includes(:character, :user)
  end

  def names_of(participation)
    participation.game_master? ? PlayedName.game_master_names : [participation.played_name]
  end

  def result(text:, recipient: nil, unknown_name: nil, shared_name: nil)
    Result.new(recipient:, text:, unknown_name:, shared_name:)
  end
end
