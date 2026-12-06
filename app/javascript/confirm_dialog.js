// Answers the data-turbo-confirm questions with the window of shared/_confirm_dialog instead of the browser's own.
// Turbo waits for the promise: true sends the form, false leaves things as they are.
// Without that window on the page (a visitor page), the browser asks as before
export const confirmWithDialog = (question, form, submitter) => {
  const dialog = document.getElementById("confirm-dialog")
  if (!dialog) return Promise.resolve(window.confirm(question))

  const opener = submitter || form.querySelector("button, [type=submit]")
  prepare(dialog, question, settingsFrom(form, submitter))
  dialog.returnValue = ""
  dialog.showModal()
  // showModal focuses the first button, Cancel, with a focus ring at once: the window takes the focus itself instead
  dialog.focus()

  return new Promise((resolve) => {
    dialog.addEventListener("close", () => {
      giveFocusBack(dialog, opener)
      resolve(dialog.returnValue === "confirm")
    }, { once: true })
  })
}

// Closed, the window gives the focus back to the button that asked; the browser then drew its focus ring even after a
// click on « Annuler » (seen by Anthony, 1 December, on « Retirer »). The ring only after an answer given with the
// keyboard (Escape, Enter): someone who uses the keyboard must see where they are
const giveFocusBack = (dialog, opener) => {
  if (!opener?.isConnected) return

  // The browser has already given it back with its ring: given again, it is drawn as asked
  opener.blur()
  opener.focus({ focusVisible: dialog.dataset.answeredWith === "keyboard" })
}

// How the last question was answered: by the keyboard or by a click (listened to once for the window)
const followAnswerWay = (dialog) => {
  if (dialog.dataset.answerWayListening) return

  dialog.dataset.answerWayListening = "true"
  dialog.addEventListener("keydown", () => { dialog.dataset.answeredWith = "keyboard" })
  dialog.addEventListener("pointerdown", () => { dialog.dataset.answeredWith = "pointer" })
}

// The button that was clicked (delete the account) or its form (log out) says how to confirm, and how to say no when
// « Annuler » would be ambiguous (data-cancel-button: « Garder l'attaque » beside « Annuler l'attaque »)
const settingsFrom = (form, submitter) => {
  const source = submitter?.dataset.confirmButton ? submitter : form
  return {
    label: source.dataset.confirmButton, variant: source.dataset.confirmVariant, cancelLabel: source.dataset.cancelButton
  }
}

const prepare = (dialog, question, { label, variant, cancelLabel }) => {
  const confirmButton = dialog.querySelector("[data-confirm-dialog-button]")
  const { asked, detail } = splitQuestion(question)
  dialog.querySelector("#confirm-dialog-question").textContent = asked
  const detailLine = dialog.querySelector("#confirm-dialog-detail")
  detailLine.textContent = detail
  detailLine.hidden = !detail
  confirmButton.textContent = label || dialog.dataset.defaultLabel
  confirmButton.className = variant === "danger" ? dialog.dataset.dangerClasses : dialog.dataset.primaryClasses
  dialog.querySelector("[data-confirm-dialog-cancel]").textContent = cancelLabel || dialog.dataset.defaultCancelLabel
  closeOnBackdropClick(dialog)
  followAnswerWay(dialog)
  dialog.dataset.answeredWith = "pointer"
}

// The question up to its question mark, then what it adds under it, smaller (Anthony's request): « Supprimer la
// table « Aube » ? Ses personnages seront supprimés. » gives the question and its consequence on their own lines.
// A question without anything after its mark stays whole
const splitQuestion = (question) => {
  const [, asked, detail] = question.match(/^(.*?\?)\s+(\S.*)$/s) || [null, question, ""]
  return { asked, detail }
}

// A click on the backdrop reaches the <dialog> itself, a click inside lands on its content: it answers no
const closeOnBackdropClick = (dialog) => {
  if (dialog.dataset.backdropListening) return

  dialog.dataset.backdropListening = "true"
  dialog.addEventListener("click", (event) => {
    if (event.target === dialog) dialog.close("cancel")
  })
}
