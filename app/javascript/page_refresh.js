// A page that declares turbo_refreshes_with method: :morph: a refresh changes it in place (an open window kept),
// instead of replacing the whole page (frame_dialog_controller.js, personal_stream_actions.js)
export function pageRefreshesByMorphing() {
  return document.querySelector("meta[name='turbo-refresh-method']")?.content === "morph"
}
