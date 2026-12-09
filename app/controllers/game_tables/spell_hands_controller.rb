module GameTables
  # A spell put in the hand of a player or taken out, from « Grimoire » (game_rooms/spell_hand/_grimoire_row): their
  # own character only, a spell they may cast, eight at most (SpellHand). Answers in place: the hand and the list of
  # « Grimoire », by morphing
  class SpellHandsController < ApplicationController
    plays_in_table_language

    def update
      participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
      character = participation.character
      raise ActiveRecord::RecordNotFound unless character&.pc?

      change_the_hand(character)
      render turbo_stream: redraw_the_hand(character, turn_token(participation, character))
    end

    private

    def change_the_hand(character)
      hand = helpers.spell_hand(character)
      key = params.require(:spell)
      ActiveModel::Type::Boolean.new.cast(params[:held]) ? hand.pin(key) : hand.unpin(key)
    end

    # The token of their turn, which says what a spell costs now; none out of their turn
    def turn_token(participation, character)
      token = helpers.player_turn_token(GameRoom.new(participation))
      token if token&.character == character
    end

    def redraw_the_hand(character, token)
      spells = helpers.spell_deck_spells(character)
      piles = helpers.spell_deck_piles(spells)
      list = { character:, token:, spells:, piles:, tabs: helpers.spell_deck_tabs(character, piles),
               changeable: helpers.own_spells_changeable?(character) }
      [turbo_stream.replace(SpellHandsHelper::HAND_ID, partial: "game_rooms/spell_hand", method: :morph,
                                                       locals: { character:, token: }),
       turbo_stream.replace(SpellHandsHelper::GRIMOIRE_LIST_ID, partial: "game_rooms/spell_hand/grimoire_list",
                                                                method: :morph, locals: list)].join
    end
  end
end
