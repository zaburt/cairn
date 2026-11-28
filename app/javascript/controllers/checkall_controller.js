import { Controller } from "@hotwired/stimulus"

// A master checkbox that ticks every row checkbox of the same group.
export default class extends Controller {
  static targets = ["master"]

  toggle() {
    document.querySelectorAll(`input[type=checkbox][form="${this.masterTarget.dataset.form}"][name="ids[]"]`)
      .forEach((box) => { box.checked = this.masterTarget.checked })
  }
}
