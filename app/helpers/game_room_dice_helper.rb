# The panel « Dés » of the game room (game_rooms/panels/_dice): the dice the roller knows (DiceRolls::Roller), the
# modes and the initiative the template declares (TemplateCopy#dice_rolls) and the last roll of who is reading
module GameRoomDiceHelper
  DEFAULT_SIDES = 20
  # One die among the seven, a real radio inside its label (the whole tile clickable, without JavaScript too): a choice
  # of the window controls, gold once chosen
  DIE_CLASSES = "#{WindowControlsHelper::CHOICE_CLASSES} px-0 tabular-nums".freeze
  # The modes, the choices of the window controls side by side (« Demander un jet » the same), greyed out where they
  # do not apply (a mode rolls a single die, of any kind, dice_panel_controller.js)
  MODE_OPTION_CLASSES = "#{WindowControlsHelper::CHOICE_CLASSES} px-1".freeze
  # The eighth tile, « À la main » (game_rooms/panels/_manual_roll): drawn like a die, a button that opens its window,
  # only with JavaScript
  MANUAL_ROLL_TILE_CLASSES = %w[
    hidden scripted:flex h-8 cursor-pointer items-center justify-center rounded-lg border border-line text-ink
    transition-colors hover:bg-surface-raised
  ].join(" ").freeze
  MANUAL_FACE_INPUT_CLASSES = [
    SimpleFormFieldClasses::INPUT, "text-center font-semibold tabular-nums", *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze
  # The count and the bonus (game_rooms/panels/_dice_number): « − », the number, « + » in one control on the
  # background of the fields, framed when the number has the focus of the keyboard. A button hovered takes a veil of
  # the ink (lighter in dark, darker in light; Anthony's report of 1 December: the surface looked like a hole in dark)
  NUMBER_CONTROL_CLASSES = %w[
    flex h-8 items-center rounded-lg bg-field has-[input:focus-visible]:outline-2
    has-[input:focus-visible]:outline-offset-2 has-[input:focus-visible]:outline-focus-ring
  ].join(" ").freeze
  NUMBER_BUTTON_CLASSES = %w[
    hidden scripted:flex size-8 shrink-0 cursor-pointer items-center justify-center rounded-lg text-ink
    transition-colors hover:bg-ink/10
  ].join(" ").freeze
  NUMBER_INPUT_CLASSES = [
    "h-full w-full min-w-0 flex-1 bg-transparent text-center text-[13px] font-semibold text-ink tabular-nums",
    "outline-none", *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze
  RESULT_ID = "dice-roll-result".freeze
  INITIATIVE_ID = "dice-roll-initiative".freeze

  def dice_modes(game_table)
    Array(game_table.dice_rolls["modes"])
  end

  def dice_panel_data
    { controller: "dice-panel", action: "change->dice-panel#updateModes input->dice-panel#updateModes" }
  end

  def dice_number_input(form, attribute, range, value:)
    form.number_field(attribute, value: value, min: range.min, max: range.max, required: true,
                                 id: "dice-roll-#{attribute}", class: NUMBER_INPUT_CLASSES,
                                 data: { number_stepper_target: "input", dice_panel_target: attribute.to_s })
  end

  SELECT_CLASSES = "#{SimpleFormFieldClasses::INPUT} #{CollectionSelectInput::SELECT_CLASSES}".freeze

  # The rule of the template (a die, a label), when it declares one and someone may roll it
  def initiative_rule(game_room)
    rule = game_room.game_table.dice_rolls["initiative"]
    rule if rule && game_room.initiative_characters.any?
  end

  # « 7, 15 » for the dice of the roll shown in the panel
  def dice_result_dice(line)
    Array(line.event_params["dice"]).join(", ")
  end
end
