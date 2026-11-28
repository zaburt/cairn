import { Controller } from "@hotwired/stimulus"

// Toggles the slide-in navigation drawer on small screens.
export default class extends Controller {
  static classes = ["open"]

  toggle() { this.element.classList.toggle(this.openClass) }
  close() { this.element.classList.remove(this.openClass) }
}
