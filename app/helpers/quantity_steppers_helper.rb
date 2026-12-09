# A number typed or stepped between − and + inside its field (shared/_quantity_stepper, number_stepper_controller.js;
# decision of Anthony, 6 December: « encapsuler les plus et moins dans le champ »), in two shapes: a pill on its own
# (as the counters of the room, game_rooms/vitals/_stepper_pill), a box with the corners of the buttons when it sits
# beside one (« à côté d'un bouton, plutôt rectangulaire »); compact (28 px) among the rows of a small window of the
# turn, as the mockup draws it (turn-bottom.html, .win .hpstep); window (32 px, in a box) for every window of the
# room (WindowControlsHelper). All on the gallery /dev/components
module QuantitySteppersHelper
  STEPPER_SHAPES = {
    pill: { field: "rounded-full", button: "rounded-full" },
    box: { field: "rounded-lg", button: "rounded-md" }
  }.freeze
  STEPPER_SIZES = {
    normal: { field: "h-10 p-1", button: "size-8" },
    compact: { field: "h-7 px-0.5", button: "size-6" },
    window: { field: "h-8 justify-between border border-transparent px-3", button: "size-6" }
  }.freeze
  QUANTITY_INPUT_CLASSES = [
    "w-10 bg-transparent text-center text-sm font-bold text-ink tabular-nums focus:outline-none",
    *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze
  COMPACT_QUANTITY_INPUT_CLASSES = QUANTITY_INPUT_CLASSES.sub("text-sm", "text-xs").freeze
  WINDOW_QUANTITY_INPUT_CLASSES = QUANTITY_INPUT_CLASSES.sub("text-sm", "text-[13px]").freeze

  def quantity_stepper_classes(shape, size = :normal)
    "flex shrink-0 items-center bg-field #{STEPPER_SIZES.fetch(size)[:field]} #{STEPPER_SHAPES.fetch(shape)[:field]}"
  end

  def quantity_stepper_button_classes(shape, size = :normal)
    "grid cursor-pointer place-items-center text-ink transition-colors hover:bg-surface " \
      "focus-visible:outline-2 focus-visible:outline-focus-ring " \
      "#{STEPPER_SIZES.fetch(size)[:button]} #{STEPPER_SHAPES.fetch(shape)[:button]}"
  end
end
