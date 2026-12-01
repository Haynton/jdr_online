# The removal of a player from the settings of the game room (game_rooms/settings/_participants)
module GameRoomParticipantsHelper
  # What the confirmation window asks: an invitation taken back, or a player removed with their character, named
  def participant_removal_question(participation)
    username = participation.user.username
    scope = "game_rooms.settings.participants"
    return t("#{scope}.cancel_invitation_question", username: username) if participation.pending?

    character_name = participation.character&.name
    return t("#{scope}.remove_question", username: username) if character_name.blank?

    t("#{scope}.remove_with_character_question", username: username, character: character_name)
  end
end
