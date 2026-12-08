import { Controller } from "@hotwired/stimulus"

// Shows the chosen file name inside the drop zone and highlights it while a file is dragged over.
export default class extends Controller {
  static targets = ["input", "label"]

  change() {
    const file = this.inputTarget.files[0]
    this.labelTarget.textContent = file ? file.name : this.labelTarget.dataset.empty
    this.element.classList.toggle("has-file", Boolean(file))
  }

  over(event) { event.preventDefault(); this.element.classList.add("dragging") }
  leave() { this.element.classList.remove("dragging") }

  drop(event) {
    event.preventDefault()
    this.leave()
    if (event.dataTransfer.files.length) {
      this.inputTarget.files = event.dataTransfer.files
      this.change()
    }
  }
}
