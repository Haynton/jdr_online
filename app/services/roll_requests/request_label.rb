module RollRequests
  # What a request is called, in the words of the template: the label of its field (« Perception »), or the notation of
  # its free dice (« 2d6+1 »); its mode beside it (« Perception (Avantage) »)
  class RequestLabel
    include DiceRolls::Modes

    def initialize(request)
      @request = request
    end

    def text
      base = @request.label || free_dice_notation
      mode = @request.mode
      mode ? "#{base} (#{mode['label']})" : base
    end

    private

    def free_dice_notation
      bonus = @request.bonus
      "#{@request.count}d#{@request.sides}#{format('%+d', bonus) unless bonus.zero?}"
    end
  end
end
