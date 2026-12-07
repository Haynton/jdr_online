# What a token puts in a fight: its hit points and its conditions (TokenHitPoints), its moves on its turn
# (TokenMovement), a condition it leaves by moving (TokenStandingUp)
module TokenFighter
  extend ActiveSupport::Concern
  include TokenHitPoints
  include TokenMovement
  include TokenStandingUp
  include CreaturesInTheWay
  include TokenTurnActions
end
