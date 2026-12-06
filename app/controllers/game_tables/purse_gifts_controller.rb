# A player gives coins of their purse to one or several characters (decision of Anthony, 6 December: « le joueur ne
# devrait pas pouvoir s'ajouter de pièce, juste en enlever ou en donner à un ou plusieurs joueurs »), each within reach
# (GameRoom#coin_receivers: one cell around, seen): the coin and the amount chosen in the purse, that much to each,
# all or nothing (never more than the purse holds, never above the most of the coin of a receiver). Said in the chat
# (to the game master alone for a creature), the purses sent to the table and the inventories to the receivers
# (ShowsAGift); the answer redraws the panel in place, the error under the form
module GameTables
  class PurseGiftsController < ApplicationController
    include ShowsAGift

    def create
      @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      @giver = @participation.character
      @field = @giver&.complete? && @giver.currency_field(params[:coin])
      raise ActiveRecord::RecordNotFound unless @field

      error = Character.transaction do
        hold_the_purses
        gift_error || give
      end
      answer(error)
    end

    private

    # Read again under a lock, in a fixed order: two gifts sent at once never spend the same coins twice
    def hold_the_purses
      [@giver, *receivers].sort_by(&:id).each(&:lock!)
    end

    def asked_ids
      @asked_ids ||= Array(params[:character_ids]).compact_blank.map(&:to_i).uniq
    end

    def receivers
      @receivers ||= GameRoom.new(@participation).coin_receivers(@giver).select do |character|
        asked_ids.include?(character.id)
      end
    end

    def amount
      @amount ||= Integer(params[:amount].to_s, exception: false)
    end

    # The error to show before anything changes, nil when the gift may go
    def gift_error
      return t(".no_receiver") if asked_ids.empty?
      return t(".out_of_reach") if receivers.size != asked_ids.size
      return t(".invalid_amount") unless amount&.positive?

      purse_error || receiver_error
    end

    def purse_error
      error = @giver.change_money(@field, -amount * receivers.size)
      t(".#{error}", count: @giver.reload.coins_of(@field), coin: coin) if error
    end

    def receiver_error
      too_rich = receivers.find { |receiver| receiver.change_money(@field, amount) }
      return unless too_rich

      t(".too_much", character: too_rich.name, max: @field["max"] || CharacterMoney::MONEY_LIMIT, coin: coin)
    end

    # nil once given
    def give
      Character.transaction { [@giver, *receivers].each(&:save!) }
      receivers.each do |receiver|
        ChatMessage.record_event(@giver.game_table, :money_handed_over, game_master_only: !receiver.pc?,
                                                                        giver: @giver.name, count: amount, coin: coin,
                                                                        receiver: receiver.name)
        show_the_gift(receiver)
      end
      share_the_new_values(@giver)
      nil
    end

    def coin
      @field["abbreviation"] || @field["label"]
    end

    def answer(error)
      locals = { game_room: GameRoom.new(@participation), purse_error: error, purse_coin: @field["key"] }
      render turbo_stream: turbo_stream.replace("game-room-inventory", partial: "game_rooms/panels/inventory",
                                                                       locals: locals),
             status: error ? :unprocessable_content : :ok
    end
  end
end
