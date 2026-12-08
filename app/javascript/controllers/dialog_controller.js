import { Controller } from "@hotwired/stimulus"

// Opens a native <dialog> as a modal; a click on the backdrop or the close button dismisses it.
export default class extends Controller {
  static targets = ["dialog", "focus"]

  open() {
    this.dialogTarget.showModal()
    this.hasFocusTarget && this.focusTarget.focus()
  }

  close() { this.dialogTarget.close() }

  backdrop(event) { if (event.target === this.dialogTarget) this.close() }
}
