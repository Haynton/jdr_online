# The layout of a row of choices (game_tables/_choice_row): what sits at its top right (the selector of language, the
# pills, the arrows) and the room the hint leaves them
module ChoiceRowsHelper
  # The hint leaves room on its right for what sits at the top right of the row: the arrows alone (from 768 px), the
  # language and the arrows (from 768 px), the pills and the arrows (from 1024 px), the language, the pills and the
  # arrows (from 1280 px: at 1024 px, the hint left of them was squeezed on five lines). Below that, the language and
  # the pills go under the hint. min(): the hint keeps its width of 36rem at most (max-w-xl) on a large screen
  HINT_ROOM_ON_THE_RIGHT = {
    arrows: "md:pr-24",
    language: "md:max-w-[min(36rem,calc(100%-22rem))]",
    pills: "md:pr-24 lg:max-w-[min(36rem,calc(100%-26rem))] lg:pr-0",
    pills_and_language: "md:pr-24 xl:max-w-[min(36rem,calc(100%-44rem))] xl:pr-0"
  }.freeze

  CONTROLS_AT_THE_TOP_RIGHT = {
    arrows: "absolute top-0 right-0",
    language: "mt-3 flex items-center gap-4 md:absolute md:top-0 md:right-0 md:mt-0",
    pills: "mt-3 flex flex-wrap items-center gap-x-4 gap-y-3 lg:absolute lg:top-0 lg:right-0 lg:mt-0 lg:flex-nowrap",
    pills_and_language: "mt-3 flex flex-wrap items-center gap-x-4 gap-y-3 xl:absolute xl:top-0 xl:right-0 xl:mt-0 " \
                        "xl:flex-nowrap"
  }.freeze

  # Below the width where they join the pills (1024 px, 1280 px with the language), the arrows stay at the top right
  # of the row (the fieldset), as in a row without pills
  ARROWS_APART_FROM_THE_PILLS = {
    pills: "md:absolute md:top-0 md:right-0 lg:static",
    pills_and_language: "md:absolute md:top-0 md:right-0 xl:static"
  }.freeze

  def choice_row_hint_classes(filterable:, language_choice: false)
    # clear-left: below the legend, which floats (see game_tables/_choice_row)
    room_on_the_right = HINT_ROOM_ON_THE_RIGHT.fetch(top_right_controls(filterable, language_choice))
    "clear-left max-w-xl text-xs text-muted #{room_on_the_right}"
  end

  def choice_row_controls_classes(filterable:, language_choice: false)
    CONTROLS_AT_THE_TOP_RIGHT.fetch(top_right_controls(filterable, language_choice))
  end

  def choice_row_arrows_classes(filterable:, language_choice: false)
    "hidden shrink-0 gap-2 md:flex #{ARROWS_APART_FROM_THE_PILLS[top_right_controls(filterable, language_choice)]}"
  end

  private

  def top_right_controls(filterable, language_choice)
    return (language_choice ? :pills_and_language : :pills) if filterable

    language_choice ? :language : :arrows
  end
end
