# A number typed or stepped between − and + inside its field (shared/_quantity_stepper, number_stepper_controller.js;
# decision of Anthony, 6 December: « encapsuler les plus et moins dans le champ »), in two shapes: a pill on its own
# (as the counters of the room, game_rooms/vitals/_stepper_pill), a box with the corners of the buttons when it sits
# beside one (« à côté d'un bouton, plutôt rectangulaire »). Both on the gallery /dev/components
module QuantitySteppersHelper
  STEPPER_SHAPES = {
    pill: { field: "rounded-full", button: "rounded-full" },
    box: { field: "rounded-lg", button: "rounded-md" }
  }.freeze
  QUANTITY_INPUT_CLASSES = [
    "w-10 bg-transparent text-center text-sm font-bold text-ink tabular-nums focus:outline-none",
    *CharacterSheets::FieldsHelper::NO_ARROWS_CLASSES
  ].join(" ").freeze

  def quantity_stepper_classes(shape)
    "flex h-10 shrink-0 items-center bg-field p-1 #{STEPPER_SHAPES.fetch(shape)[:field]}"
  end

  def quantity_stepper_button_classes(shape)
    "grid size-8 cursor-pointer place-items-center text-ink transition-colors hover:bg-surface " \
      "focus-visible:outline-2 focus-visible:outline-focus-ring #{STEPPER_SHAPES.fetch(shape)[:button]}"
  end
end
