# Who a player's character may hand something to (HandOverReach), asked again each time a window « Donner » opens: the
# tokens move between two openings. kind: item (one receiver, a radio) or coins (several, boxes). A player accepted at
# the table only, for their own character; anyone else gets a 404
module GameTables
  class HandOverReceiversController < ApplicationController
    KINDS = %w[item coins].freeze

    def show
      participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      kind = KINDS.include?(params[:kind]) ? params[:kind] : raise(ActiveRecord::RecordNotFound)
      render partial: "game_rooms/hand_over_receivers",
             locals: { game_room: GameRoom.new(participation), giver: participation.character, kind: }
    end
  end
end
