// A copy nobody reaches, laid where an element stands, above the page (in a window open above the page, in it): the
// place of the strip the game master drags (combat_strip_controller.js). No id twice in the page, never taken for a
// place of the strip, no controller of its own, hidden from screen readers, out of the keyboard and the pointer
export const laidCopy = (element, box = element.getBoundingClientRect(), container = document.body) => {
  const copy = element.cloneNode(true)
  ;[copy, ...copy.querySelectorAll("*")].forEach(forgetWhatItIs)
  copy.setAttribute("aria-hidden", "true")
  copy.inert = true
  Object.assign(copy.style, {
    position: "fixed", left: `${box.left}px`, top: `${box.top}px`, width: `${box.width}px`,
    height: `${box.height}px`, margin: "0", zIndex: "60", pointerEvents: "none"
  })
  container.append(copy)
  layExactlyOn(copy, box)
  return copy
}

const forgetWhatItIs = (part) => {
  [...part.attributes].map((attribute) => attribute.name)
    .filter((name) => name === "id" || name === "data-controller" || name === "data-action" || name === "data-current" ||
      name === "data-token-id" || name === "data-group-key" || name.endsWith("-target"))
    .forEach((name) => part.removeAttribute(name))
}

// Fixed is measured from the screen, unless an element around it is moved (transform): set right by what it missed
const layExactlyOn = (copy, box) => {
  const laid = copy.getBoundingClientRect()
  copy.style.left = `${box.left * 2 - laid.left}px`
  copy.style.top = `${box.top * 2 - laid.top}px`
}
