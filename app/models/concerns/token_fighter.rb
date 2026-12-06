# What a token puts in a fight: its hit points and its conditions (TokenHitPoints), its moves on its turn
# (TokenMovement)
module TokenFighter
  extend ActiveSupport::Concern
  include TokenHitPoints
  include TokenMovement
  include CreaturesInTheWay
  include TokenTurnActions
end
