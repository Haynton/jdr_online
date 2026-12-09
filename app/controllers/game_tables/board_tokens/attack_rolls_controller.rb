# An attack of an NPC or an enemy on the board rolled from its quick sheet, « Toucher » or « Dégâts » (decision of
# Anthony, 2 December; DiceRolls::CreatureAttackRecorder). The game master only: anyone else, a player's token or a
# token off the board is a 404, an attack the sheet of the token does not have too, a target that is not a character of
# the players on the board too (TurnAttacks::CreatureTargets; none chosen: the roll alone); a damage without dice to
# roll is refused. The line goes to the feed of the game master alone, and the big die to their page; a hit on a
# player's character offers them their reaction (ReactionOffers::Offer). new: the window « Attaquer » of the card of
# its turn (decision of Anthony, 5 December: « choisir l'arme puis la cible comme le joueur »), its attacks then the
# characters of the players nearest first, worked out when it opens. Rolled from it (from: "window"), the answer moves
# the window on: « Lancer les dégâts » after a hit (or a roll without an armour class to compare), closed after a miss
# or the damage (game_tables/board_tokens/attack_rolls/_next_step). Decisions of Anthony, 5 December: a target out of
# the reach of the attack is a 422 (TurnAttacks::CreatureReach), and on its turn « Toucher » is counted, its first
# attack spending its action, no more than its « Attaques multiples » (TurnAttacks::CreatureAttackCount, else a 422).
# Its damage taken from the hit points of its target (TurnAttacks::DamageTaken, decision of Anthony, 5 December): those
# of a player's character go to the whole table (game_tables/character_vitals/_streams), those of a companion to the
# game master (game_tables/board_tokens/hit_points/_streams), as when the game master changes them by hand; a player's
# character that concentrates then makes its saving throw (RollRequests::ConcentrationSave). A character that left
# its reach on its turn is measured from the cell it left, and its attack answers the gold card of the game master
# (ReactionOffers::CreatureReachLeft). Opened by that card (opportunity), only its melee attacks: a ranged one is a 422.
# A miss or a damage on a character told to the whole table without the dice (TurnAttacks::CreatureAttackTold)
module GameTables
  module BoardTokens
    class AttackRollsController < ApplicationController
      include BoardMapOfTable

      before_action :set_game_master_and_token

      def new
        set_choices
      end

      def create
        part = params[:part].presence_in(DiceRolls::CreatureAttackRecorder::PARTS) or raise ActiveRecord::RecordNotFound
        @attack = attack
        @target = target(part)
        return head :unprocessable_content if @target&.status(@attack) == :out
        return head :unprocessable_content if params[:opportunity].present? && !melee?(@attack)

        record_the_attack(part)
        follow_the_attack
        render formats: :turbo_stream
      rescue DiceRolls::Roller::InvalidRoll, TurnAttacks::CreatureAttackCount::Refused, TurnAttacks::WeaponAttack::Refused
        head :unprocessable_content
      end

      private

      # Its attacks with their place in the sheet, and the characters of the players on the board (attack_rolls/_choose)
      # The attack asked by its tile in the window of actions, else the first
      def set_choices
        reaction = ReactionOffers.creature_line_for(@token)
        @opportunity = params[:opportunity].present? && reaction.present?
        @attacks = @token.creature_attacks
        @attacks = @attacks.select { |attack, _index| melee?(attack) } if @opportunity
        asked = Integer(params[:attack], exception: false)
        @targets = TurnAttacks::CreatureTargets.new(@token, reacting_to: reaction).call
        @aimed = reaction&.event_params&.dig("target_token_id")
        @chosen_attack = chosen_attack(asked)
      end

      # Opened by the gold card of a reaction, its attack of opportunity first
      def chosen_attack(asked)
        return asked if @attacks.any? { |_attack, index| index == asked }

        (melee_attack_reaching(@aimed) if @aimed) || @attacks.first&.last
      end

      # Its attack of opportunity: a melee one that reaches the character from where it left
      def melee_attack_reaching(token_id)
        target = @targets.find { |candidate| candidate.token.id == token_id }
        return unless target

        @attacks.find { |attack, _index| melee?(attack) && target.status(attack) != :out }&.last
      end

      # Struck in melee: a reach in numbers (a thrown weapon too)
      def melee?(attack) = attack["reach"].is_a?(Numeric)

      def record_the_attack(part)
        ActiveRecord::Base.transaction do
          @counted = part == "hit" && TurnAttacks::CreatureAttackCount.new(@token).call
          @chat_message = DiceRolls::CreatureAttackRecorder.new(@token, @attack, part, target: @target)
                                                           .with_choices(TurnAttacks::RollChoices.from(params)).call
          @answered = answer_the_reaction if part == "hit"
        end
        @from_window = params[:from] == "window"
      end

      # What its line brings: the hit points of its target, the reaction of a player, the lines written after it
      def follow_the_attack
        TurnAttacks::CreatureAttackTold.new(@token, @chat_message).call
        send_the_wound if @chat_message.event_key == DiceRolls::CreatureAttackRecorder::DAMAGE_EVENT_KEYS[:dealt]
        ReactionOffers::Screens.new(@game_table).make_react if @answered
        ReactionOffers::Offer.new(@chat_message).call
        @written_lines = lines_written_since(@chat_message)
      end

      # The line of the roll and those it wrote after it (its death saving throws, a saving throw asked), in their
      # order: appended again by the answer, a line already received moves to the end of the feed (Turbo)
      def lines_written_since(line) = @game_table.chat_messages.where(kind: "event", id: line.id..).order(:id).to_a

      # A player's character concentrating then makes its saving throw (RollRequests::ConcentrationSave)
      def send_the_wound
        wounded = @target.token
        return send_to_the_game_master(wounded) unless wounded.character.pc?

        send_to_the_table(wounded.character)
        RollRequests::ConcentrationSave.new(wounded.character => @chat_message.event_params["damage"]).call
      end

      def send_to_the_table(character)
        streams = render_to_string(partial: "game_tables/character_vitals/streams", formats: [:turbo_stream],
                                   locals: { character: })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, content: streams)
        TurnByTurns::TurnCardSender.to_player_of(character)
      end

      def send_to_the_game_master(token)
        streams = render_to_string(partial: "game_tables/board_tokens/hit_points/streams", formats: [:turbo_stream],
                                   locals: { token: })
        Turbo::StreamsChannel.broadcast_stream_to(@game_table, GameTableChannel::GAME_MASTER_AUDIENCE, content: streams)
      end

      def set_game_master_and_token
        participation = current_user.participations.accepted.find_by!(game_table_id: params[:game_table_id])
        raise ActiveRecord::RecordNotFound unless participation.game_master?

        @game_table = participation.game_table
        set_board_map
        @token = @board_map.board_tokens.find(params[:board_token_id])
        raise ActiveRecord::RecordNotFound if @token.character.pc?
      end

      # The attack by its place in the attacks of the sheet of the token (the order of the quick sheet)
      def attack
        index = Integer(params[:attack], exception: false)
        attack = Array(attacks)[index] if index && !index.negative?
        attack.is_a?(Hash) ? attack : raise(ActiveRecord::RecordNotFound)
      end

      def attacks = @token.sheet_in_play[attacks_field&.dig("key")]

      def target(part)
        return if params[:target].blank?

        line = ReactionOffers.creature_line_measuring(@token, damage: part == "damage")
        targets = TurnAttacks::CreatureTargets.new(@token, reacting_to: line)
        targets.find(params[:target]) or raise ActiveRecord::RecordNotFound
      end

      # Its attack of opportunity on the character that left its reach answers the line: the gold card goes
      def answer_the_reaction
        line = ReactionOffers.creature_line_for(@token)
        line && line.event_params["target_token_id"] == @target&.token&.id && ReactionOffers.close(line, ReactionOffers::CAST)
      end

      def attacks_field
        @game_table.npc_sheet_fields.find { |field| field["type"] == "attacks" }
      end
    end
  end
end
