import { Controller } from "@hotwired/stimulus"

// Shows or hides the typed password.
export default class extends Controller {
  static targets = ["input", "button"]

  toggle() {
    const hidden = this.inputTarget.type === "password"
    this.inputTarget.type = hidden ? "text" : "password"
    const label = this.buttonTarget.dataset[hidden ? "hideLabel" : "showLabel"]
    this.buttonTarget.title = label
    this.buttonTarget.setAttribute("aria-label", label)
    this.buttonTarget.setAttribute("aria-pressed", hidden)
    this.buttonTarget.querySelector(".eye-open").toggleAttribute("hidden", hidden)
    this.buttonTarget.querySelector(".eye-closed").toggleAttribute("hidden", !hidden)
  }
}
