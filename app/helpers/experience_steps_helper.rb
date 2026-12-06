# The amount of experience points the game master gives or takes away (game_rooms/_experience; decision of Anthony,
# 6 December: a number typed, then « Donner » or « Retirer », as one would say it; typing then pressing + read badly):
# a field that holds the amount, and a few common amounts that fill it. The amount comes back with the answer
# (experience_step), so that the next click gives as much
module ExperienceStepsHelper
  STEPS = [25, 50, 100, 200].freeze
  DEFAULT_STEP = 100
  # The field of the amount, beside the common amounts: the round shape and the height of their pills, the background
  # of the fields, a pencil (it is typed), as wide as the line leaves it (the buttons under it fill the line); its
  # border line on hover, ink while typing
  AMOUNT_FIELD_CLASSES = %w[
    inline-flex h-8 min-w-0 flex-1 cursor-text items-center gap-1.5 rounded-full border border-transparent bg-field
    pl-2.5 pr-1 transition-colors hover:border-field-line focus-within:border-ink
    has-aria-invalid:border-error-ink has-aria-invalid:bg-error-bg
  ].join(" ").freeze
  AMOUNT_INPUT_CLASSES = [
    "w-full min-w-0 bg-transparent text-[13px] font-semibold text-ink tabular-nums focus:outline-none",
    *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze
  # A common amount: a choice of the pills (PillChoicesHelper), pressed while the field holds it
  QUICK_AMOUNT_CLASSES = %w[
    inline-flex h-full cursor-pointer items-center rounded-full px-2.5 text-[13px] font-medium text-ink
    transition-colors hover:bg-surface-raised aria-pressed:bg-primary-soft aria-pressed:font-semibold
    aria-pressed:text-primary-soft-ink
  ].join(" ").freeze

  def level_grant_id(character)
    "character-#{character.id}-level-grant"
  end

  # The amount sent last (the form itself, or the sheet opened again without JavaScript), else the usual one
  def experience_step
    step = (params[:experience_step] || params[:amount]).to_i
    step.positive? ? step : DEFAULT_STEP
  end
end
