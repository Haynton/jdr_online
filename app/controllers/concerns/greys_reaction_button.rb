# « Réaction » of the card of a player drawn again once a reaction is spent (GameTables::BoardTokens::
# OpportunityAttacksController, ReactionCastsController, GameTables::ChatMessages::ReactionsController), greyed
# when nothing is left to spend
module GreysReactionButton
  extend ActiveSupport::Concern

  private

  def reaction_button(token)
    turbo_stream.replace(helpers.turn_reaction_button_id(token),
                         partial: "game_rooms/turn_panel/reaction", locals: { token: token })
  end
end
