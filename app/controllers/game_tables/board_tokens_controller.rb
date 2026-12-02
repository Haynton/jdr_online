module GameTables
  class BoardTokensController < ApplicationController
    include TableOfGameMaster
    include BoardMapOfTable

    before_action :set_board_map

    def create
      character = @game_table.characters.placeable_on_the_board.find(params.require(:character_id))
      token = @board_map.board_tokens.build(character:, column: params[:column], row: params[:row],
                                            hidden: BoardToken.hidden_at_first?(character))
      return head :unprocessable_content unless token.save_on_its_cell

      visibility = TurnByTurns::Visibility.new(token)
      visibility.put
      answer_with_the_tokens(token, visibility)
    end

    def update
      token = @board_map.board_tokens.find(params[:id])
      visibility = TurnByTurns::Visibility.new(token)
      changed = params.key?(:hidden) ? visibility.change(hidden: params[:hidden]) : token.update(params.permit(:name))
      return head :unprocessable_content unless changed

      answer_with_the_tokens(token, visibility)
    end

    def destroy
      token = @board_map.board_tokens.find(params[:id])
      visibility = TurnByTurns::Visibility.new(token)
      visibility.leave
      answer_with_the_tokens(token.destroy!, visibility)
    end

    private

    def answer_with_the_tokens(token, visibility)
      send_tokens_to_players([token.character])
      send_the_strips(token, visibility)
      render :show, formats: :turbo_stream
    end

    def send_the_strips(token, visibility)
      rolled = CombatStrip.place_key(token.character, token) if visibility.rolled?
      TurnByTurns::StripSender.new(@game_table).after_board_change(rolled:)
    end
  end
end
