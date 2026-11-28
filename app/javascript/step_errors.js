// The floating errors of a step of the creation that stay until closed (toasts of duration 0): a step closes them as
// soon as what they asked is done, without waiting for Continue (decision of 28 November; the equipment,
// clear_error_controller.js; the spells, spell_hand_controller.js). The server checks again on Continue
export function closeStepErrors() {
  document.querySelectorAll("[data-controller~=toast][data-toast-duration-value='0'] [data-toast-target=closeButton]")
    .forEach((button) => button.click())
}
