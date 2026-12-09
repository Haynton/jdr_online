# « Lancer » on the big card of the deck of spells of a player, on their turn (game_rooms/_spell_deck, decisions of
# Anthony, 4 December): TurnSpells::Cast spends the action of the turn its casting time spends, the slot chosen in the
# band, the concentration, and writes a line in the feed. Only the player of the token whose turn it is: anyone else
# is a 404 (TokenOfPlayer). A cast one draws again what is left of the turn and the deck, closed; its slots and its
# concentration go to the whole table; the hand above the turn card is drawn again (game_rooms/_spell_hand_region);
# a spell that heals shows its dice to its caster (spell_casts/_heal_window). A refused one (out of its turn, its
# action or its slot used, a casting time that is no action of a turn) draws the deck again open on that card, saying
# why, a 422
module GameTables
  module BoardTokens
    class SpellCastsController < ApplicationController
      include TokenOfPlayer
      include SharesCharacterChanges
      include SharesSpellHealing
      include WaitsForAReaction

      before_action :wait_for_the_game_master_reaction, only: :create

      def create
        spell = params.require(:spell)
        line = TurnSpells::Cast.new(@token, spell, params[:slot]).healing(chosen_targets(spell)).call
        @token.reload
        TurnByTurns::TurnActionsSender.new(@game_table).after_click(@token, by_game_master: false)
        render turbo_stream: [render_to_string(:create, formats: :turbo_stream), render_the_deck,
                              share_the_cast(line)].join
      rescue TurnSpells::Cast::Refused, ActionController::ParameterMissing => error
        render turbo_stream: render_the_deck(refused_spell: params[:spell].to_s, refused_reason: refused_reason(error)),
               status: :unprocessable_content
      end

      private

      # Its new values to the table, its heal to its targets, and its dice to the caster
      def share_the_cast(line)
        shared = share_the_new_values(@token.character.reload)
        share_the_healed(line)
        [shared, heal_window(line)].join
      end

      # Its dice and what each target got back, to the caster (spell_casts/_heal_window); nothing for a spell that heals
      # nobody
      def heal_window(line)
        return if line.event_params["healed"].blank?

        turbo_stream.update(CreatureAttacksHelper::ROLL_WINDOW_ID,
                            partial: "game_tables/board_tokens/spell_casts/heal_window",
                            locals: { line:, caster_name: @token.character.name })
      end

      def render_the_deck(refused_spell: nil, refused_reason: nil)
        turbo_stream.replace(SpellDecksHelper::DECK_ID, partial: "game_rooms/spell_hand_region",
                                                        locals: { character: @token.character, token: @token,
                                                                  loaded: true, refused_spell:, refused_reason: })
      end
    end
  end
end
