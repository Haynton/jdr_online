# The game master makes a magic item a player carries sentient, from the sheet of that character in the game room
# (decision of 28 November, SRD 5.2.1): its persona in a form in the window of the sheet (edit), rolled by the server
# with « Tirer au hasard » (roll), saved (update), or taken away (destroy). Only an item the template lets become
# sentient (Sentient#may_become_sentient?: never a potion nor a scroll); anything else is a 404
module GameTables
  class ItemSentiencesController < ApplicationController
    include ItemOfPlayersCharacter
    include VariesOnTurboFrame

    before_action :require_sentient_items

    def edit
      values = @inventory_item.sentience || SentientItems::Roller.new(@declaration).call
      @item_sentience = ItemSentience.new(@declaration, values)
    end

    def update
      @item_sentience = ItemSentience.new(@declaration, sentience_params)
      return roll_again if params[:roll]
      return render(:edit, status: :unprocessable_content) unless @item_sentience.valid?

      @inventory_item.update!(sentience: @item_sentience.to_h)
      back_to_the_sheet
    end

    def destroy
      @inventory_item.update!(sentience: nil)
      back_to_the_sheet
    end

    private

    def require_sentient_items
      raise ActiveRecord::RecordNotFound unless @inventory_item.may_become_sentient?

      @declaration = @game_table.sentient_items
    end

    # A new persona from the tables; its notes and whether it is shown are kept
    def roll_again
      rolled = SentientItems::Roller.new(@declaration).call
      @item_sentience = ItemSentience.new(@declaration, rolled.merge("notes" => @item_sentience.notes,
                                                                     "shown" => @item_sentience.shown))
      render :edit
    end

    def sentience_params
      params.fetch(:item_sentience, {}).permit(:notes, :shown, abilities: {}, traits: {})
    end
  end
end
