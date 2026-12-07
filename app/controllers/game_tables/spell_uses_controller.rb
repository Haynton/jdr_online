# « Utiliser » on a card of the deck of spells of a player, out of a fight (game_rooms/_spell_deck, decision of
# Anthony, 4 December): TurnSpells::NarrationCast spends the slot chosen and the concentration, and writes the line in
# the feed. Only a player accepted at the table, for their own complete character; anyone else gets a 404. Its slots
# and its concentration go to the whole table (SharesCharacterChanges); the deck is drawn again, closed, with what is
# left. A refused one (a turn by turn running, no slot left) draws it again open on that card, saying why, a 422
module GameTables
  class SpellUsesController < ApplicationController
    include SharesCharacterChanges
    include SharesSpellHealing

    def create
      @participation = current_user.participations.accepted.player.find_by!(game_table_id: params[:game_table_id])
      character = @participation.character
      raise ActiveRecord::RecordNotFound unless character&.complete?

      share_the_healed(cast(character))
      render turbo_stream: [render_the_deck(character), share_the_new_values(character.reload)].join
    rescue TurnSpells::Cast::Refused, ActionController::ParameterMissing => error
      render turbo_stream: render_the_deck(character, refused_spell: params[:spell].to_s,
                                                      refused_reason: refused_reason(error)),
             status: :unprocessable_content
    end

    private

    def cast(character)
      spell = params.require(:spell)
      TurnSpells::NarrationCast.new(character, spell, params[:slot]).healing(chosen_targets(spell)).call
    end

    def render_the_deck(character, refused_spell: nil, refused_reason: nil)
      turbo_stream.replace(SpellDecksHelper::DECK_ID, partial: "game_rooms/spell_deck",
                                                      locals: { character:, token: nil, refused_spell:,
                                                                refused_reason: })
    end
  end
end
