# Usernames suggested while a user types the one of somebody else (a player to invite, a friend to add):
# a few, beginning with what was typed, never the excluded users.
# With friends_first_of, the friends of that user come first, and are suggested before anything is typed
# (they are few, and the most likely to be invited); the other users only from MINIMUM_TYPED_LENGTH letters
class UsernameSuggester
  # Below two letters, almost every user would match
  MINIMUM_TYPED_LENGTH = 2
  SUGGESTIONS_LIMIT = 8
  Suggestion = Data.define(:user, :friend)

  def initialize(typed_text:, excluded_users:, friends_first_of: nil)
    @typed_text = typed_text.to_s.strip
    @excluded_users = excluded_users
    @friends_first_of = friends_first_of
  end

  def call
    suggested_users.map(&:username)
  end

  # The same users, in the same order, with their avatar, and whether each is a friend (the list of the invitation of
  # a player shows them with their picture under « Vos amis »). Read once: never a username looked up again
  def suggestions
    friend_ids = friends_among(suggested_users).ids
    suggested_users.map { |user| Suggestion.new(user: user, friend: friend_ids.include?(user.id)) }
  end

  private

  def suggested_users
    @suggested_users ||= (users_among(friends) + other_users).uniq.first(SUGGESTIONS_LIMIT)
  end

  def friends
    @friends_first_of ? @friends_first_of.friends : User.none
  end

  def friends_among(users)
    friends.where(id: users.map(&:id))
  end

  def other_users
    return [] if @typed_text.length < MINIMUM_TYPED_LENGTH

    users_among(User.all)
  end

  def users_among(users)
    users.username_starting_with(@typed_text).where.not(id: @excluded_users)
         .with_attached_avatar.order(:username).limit(SUGGESTIONS_LIMIT).to_a
  end
end
