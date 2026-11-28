import { Controller } from "@hotwired/stimulus"

// Closes the checkbox dropdown when the user clicks anywhere else.
export default class extends Controller {
  connect() {
    this.outside = (event) => { if (!this.element.contains(event.target)) this.element.open = false }
    document.addEventListener("click", this.outside)
  }

  // Keeps the count badge in step with the ticked boxes, since the form itself is not re-rendered.
  update() {
    const count = this.element.querySelectorAll("input:checked").length
    const badge = this.element.querySelector(".multi-count")
    badge.textContent = count
    badge.hidden = count === 0
  }

  disconnect() { document.removeEventListener("click", this.outside) }
}
