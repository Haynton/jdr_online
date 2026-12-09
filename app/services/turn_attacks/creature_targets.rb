module TurnAttacks
  # Who a creature of the game master may attack (decision of Anthony, 4 December: the target chosen before « Toucher »
  # on its quick sheet): the characters of the players and their companions shown on the board, nearest first, each
  # with its distance in the unit of the grid (GridDistance) and its armour class (nil when its sheet has none). How far
  # each attack of the creature strikes it (status: :normal, :long or :out, CreatureReach; decision of Anthony,
  # 5 December: a target out of reach greyed, refused by the server). reacting_to: the line of a character that left its
  # reach (ReactionOffers::CreatureReachLeft), measured from the cell it left
  class CreatureTargets
    Target = Data.define(:token, :distance, :cell_length) do
      def status(attack)
        CreatureReach.new(attack, cell_length).status(distance)
      end

      # A player's character works it out from what it wears; a companion reads it on the sheet it plays with. Read
      # only for the target chosen: the list of the quick sheet never needs it
      def armor_class
        character = token.character
        value = character.pc? ? character.armor_class_shown : token.sheet_in_play[character.defense_field&.dig("key")]
        value.presence&.to_i
      end
    end

    def initialize(creature, reacting_to: nil)
      @creature = creature
      @reacting_to = reacting_to
      @cell_length = creature.character.game_table.grid["cell_length"]
    end

    def call
      player_side_tokens.map do |token|
        Target.new(token:, distance: GridDistance.between(@creature, place_of(token), @cell_length),
                   cell_length: @cell_length)
      end.sort_by(&:distance)
    end

    def find(token_id)
      call.find { |target| target.token.id == token_id.to_i }
    end

    private

    def place_of(token)
      params = @reacting_to&.event_params
      return token unless params && params["target_token_id"] == token.id

      ReactionOffers::ReachLeft::Cell.new(column: params["left_column"], row: params["left_row"])
    end

    def player_side_tokens
      @creature.game_map.board_tokens.includes(:character).where(hidden: false).where.not(id: @creature.id)
               .select { |token| token.character.pc? || token.character.companion? }
    end
  end
end
