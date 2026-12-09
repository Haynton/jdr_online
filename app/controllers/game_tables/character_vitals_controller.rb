# What changes on a player's character during the game, saved (decision of 26 November): its hit points, its temporary
# hit points and its switches granted in play (the inspiration), changed by the game master from the quick sheet of any
# player, or by a player on their own panel « Ma fiche »; a number the template lets the game master adjust (the bonus
# to the armour class), the hit dice left (one more or one fewer) and a long rest, by the game master only
# (CharacterVitals); at 0 hit points, a death saving throw by either (CharacterDeathSaves), written in the feed with
# what a hit at 0 does (DeathSaveEvents); a short rest by the game master (the resources that come back,
# CharacterResources). Anyone else gets a 404. The new values go to the whole table at once (GameTableChannel): the hit
# points and the temporary ones, the bar, the ring of the portrait, the switches (game_tables/character_vitals/_streams)
module GameTables
  class CharacterVitalsController < ApplicationController
    include SharesCharacterVitals
    include AnswersInTheRoom
    include TypedHitPoints

    before_action { find_character_of_table(params[:id]) }

    # Brought to 0 hit points, it can no longer concentrate (Character#concentration_ended_by_fall) nor hold its stance
    # (CharacterStances#stance_ended_by_fall): written in the feed
    def update
      apply_changes
      ended = @character.concentration_ended_by_fall
      stance = @character.stance_ended_by_fall
      save_and_share do
        ChatMessage.record_event(@game_table, "concentration_ended", fighter: @character.name, spell: ended) if ended
        if stance
          ChatMessage.record_event(@game_table, "stance_ended", fighter: @character.name, stance: stance["label"])
        end
      end
    end

    def long_rest
      raise ActiveRecord::RecordNotFound unless @participation.game_master?

      @character.take_long_rest
      save_and_share
    end

    # Each resource comes back as its template declares (CharacterResources#take_short_rest)
    def short_rest
      raise ActiveRecord::RecordNotFound unless @participation.game_master?

      @character.take_short_rest
      save_and_share
    end

    # A hit die spent to heal (CharacterHitDice), whenever the player wants: written in the chat for everyone
    def hit_die
      spent = @character.spend_hit_die
      return head(:unprocessable_content) unless spent

      save_and_share do
        ChatMessage.record_event(@game_table, :hit_die_spent, character: @character.name, sides: spent.sides,
                                                              roll: spent.roll, modifier: signed(spent.modifier),
                                                              healed: spent.healed)
      end
    end

    # A death saving throw, rolled by the server, for a character at 0 hit points who is neither stable nor dead, once
    # on its turn during the turns (CharacterSheets::DeathSaveTurn). Its die falls in the window of its player
    # (game_rooms/vitals/_death_saves_window), for who rolled only
    def death_save
      raise ActiveRecord::RecordNotFound unless @character.dying?
      unless CharacterSheets::DeathSaveTurn.new(@character).allowed?
        return answer_in_the_room(alert: t("game_tables.character_vitals.death_save_not_now"))
      end

      result = DiceRolls::Roller.new(count: 1, sides: @character.death_saves_settings["sides"]).call
      save_and_share(roll: result.total, outcome: @character.take_death_save(result.total),
                     roller_streams: death_save_card(result))
    end

    private

    def death_save_card(result)
      turbo_stream.update("character-#{@character.id}-death-save-stage",
                          partial: "shared/dice_roll_card",
                          locals: { roll: DiceRolls::Animation.params(result).stringify_keys, bare: true,
                                    stays: true }).to_s
    end

    def apply_changes
      hit_points_delta = params[:hit_points_delta]&.to_i || typed_hit_points_delta
      @character.change_hit_points(hit_points_delta) if hit_points_delta
      if params[:temporary_hit_points_delta]
        @character.change_temporary_hit_points(params[:temporary_hit_points_delta].to_i)
      end
      @character.switch(params[:switch], params[:switched_on] == "true") if params[:switch]
      adjust_for_game_master if params[:adjust]
      change_hit_dice_for_game_master if params[:hit_dice_delta]
    end

    def signed(number)
      number.negative? ? number.to_s : "+#{number}"
    end

    # Only the game master adjusts a number (the bonus to the armour class)
    def adjust_for_game_master
      raise ActiveRecord::RecordNotFound unless @participation.game_master?

      @character.adjust(params[:adjust], params[:adjust_delta].to_i)
    end

    def change_hit_dice_for_game_master
      raise ActiveRecord::RecordNotFound unless @participation.game_master?

      @character.change_hit_dice_left(params[:hit_dice_delta].to_i.clamp(-1, 1))
    end
  end
end
