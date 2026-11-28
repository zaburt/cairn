import { Controller } from "@hotwired/stimulus"

// Shows or hides the typed password.
export default class extends Controller {
  static targets = ["input", "button"]

  toggle() {
    const hidden = this.inputTarget.type === "password"
    this.inputTarget.type = hidden ? "text" : "password"
    this.buttonTarget.textContent = this.buttonTarget.dataset[hidden ? "hideLabel" : "showLabel"]
  }
}
