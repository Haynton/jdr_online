// A floating message (shared/_toast) shown by a script, like those of the server (decision of 29 November: « Lien
// copié. » written in the page pushed or touched what came after it). The message is a <template> rendered by the
// server in the language of the page, with toast_controller.js, which takes it away after a while. It lands in the
// stack of the messages (shared/_flashes), made when the page has none, with the classes the template gives
export function showFloatingMessage(template) {
  const message = template.content.firstElementChild.cloneNode(true)
  floatingMessagesStack(template.dataset.stackClasses).append(message)
}

function floatingMessagesStack(stackClasses) {
  const existingStack = document.querySelector("[data-floating-messages]")
  if (existingStack) return existingStack

  const stack = document.createElement("div")
  stack.className = stackClasses
  stack.dataset.floatingMessages = ""
  document.body.append(stack)
  return stack
}
