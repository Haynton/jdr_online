# « Ignorer » on the game master's card when the character who plays left the reach of creatures
# (game_rooms/_make_react): none of them strikes it. The card goes, from every page of the game master
module GameTables
  class CreatureReactionsController < ApplicationController
    include TableOfGameMaster

    def destroy
      ActiveRecord::Base.transaction do
        ReactionOffers.creature_lines_awaited(@game_table).each do |line|
          ReactionOffers.close(line, ReactionOffers::IGNORED)
        end
      end
      ReactionOffers::Screens.new(@game_table).make_react
      render turbo_stream: turbo_stream.replace(ReactionPromptsHelper::MAKE_REACT_ID,
                                                partial: "game_rooms/make_react", locals: { game_table: @game_table })
    end
  end
end
