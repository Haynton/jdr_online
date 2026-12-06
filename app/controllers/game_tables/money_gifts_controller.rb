# The game master gives money to one or several players at once (loot, a reward): all or nothing, never above the
# most of the coin
module GameTables
  class MoneyGiftsController < ApplicationController
    include TableOfGameMaster
    include AnswersInTheRoom
    include ShowsAGift

    AMOUNTS = (1..CharacterMoney::MONEY_LIMIT)

    def create
      characters = @game_table.characters.pc.complete.where(id: Array(params[:character_ids])).order(:id).to_a
      raise ActiveRecord::RecordNotFound if characters.size != Array(params[:character_ids]).uniq.size
      return answer_in_the_room(alert: t(".no_receiver")) if characters.empty?

      field = characters.first.currency_field(params.require(:coin))
      raise ActiveRecord::RecordNotFound unless field

      Character.transaction do
        characters.each(&:lock!)
        give(characters, field, params[:amount].to_i.clamp(AMOUNTS.min, AMOUNTS.max))
      end
    end

    private

    # All or nothing: a purse that would go over the most of its coin stops the gift for everyone
    def give(characters, field, amount)
      coin = field["abbreviation"] || field["label"]
      too_rich = characters.find { |character| character.change_money(field, amount) }
      return refuse(too_rich, field, coin) if too_rich

      Character.transaction { characters.each(&:save!) }
      characters.each { |character| share_the_gift(character, amount, coin) }
      answer_in_the_room(notice: given_message(characters, amount, coin))
    end

    def share_the_gift(character, amount, coin)
      ChatMessage.record_event(@game_table, :money_given, count: amount, coin: coin, character: character.name)
      show_the_gift(character)
    end

    def given_message(characters, amount, coin)
      names = characters.map(&:name).to_sentence
      return t(".given", count: amount, coin: coin, character: names) if characters.one?

      t(".given_to_each", count: amount, coin: coin, characters: names)
    end

    def refuse(character, field, coin)
      answer_in_the_room(alert: t(".too_much", max: field["max"] || CharacterMoney::MONEY_LIMIT, coin: coin,
                                               character: character.name))
    end
  end
end
