# The rail « how much the application counts for you » of the home page (pages/_automation_rail) and the Art Deco frame
# of its card (pages/_deco_frame)
module AutomationRailHelper
  # Each stop shows its text when its radio is checked, by CSS alone. No underscore in a key: in a class of Tailwind, it
  # would stand for a space and break the selector
  LEVELS = {
    free: "group-has-[#home-automation-free:checked]:visible",
    assisted: "group-has-[#home-automation-assisted:checked]:visible",
    automated: "group-has-[#home-automation-automated:checked]:visible"
  }.freeze
  FIRST_LEVEL = :assisted
  # One corner drawn, turned for the four
  DECO_FRAME_CORNERS = ["top-0 left-0", "top-0 right-0 -scale-x-100", "bottom-0 left-0 -scale-y-100",
                        "right-0 bottom-0 -scale-100"].freeze
end
