import { Controller } from "@hotwired/stimulus"

// Submits the form as soon as a field changes; text typing is debounced.
// Sort parameters are carried over from the current URL, because header links change them outside the form.
export default class extends Controller {
  static values = { delay: { type: Number, default: 250 } }

  disconnect() { clearTimeout(this.timer) }

  submit() {
    const current = new URL(window.location.href).searchParams
    for (const name of ["sort", "dir"]) {
      let input = this.element.querySelector(`input[type=hidden][name=${name}]`)
      if (!current.has(name)) { input?.remove(); continue }
      if (!input) {
        input = document.createElement("input")
        input.type = "hidden"
        input.name = name
        this.element.appendChild(input)
      }
      input.value = current.get(name)
    }
    this.element.requestSubmit()
  }

  type() {
    clearTimeout(this.timer)
    this.timer = setTimeout(() => this.submit(), this.delayValue)
  }

  change() {
    clearTimeout(this.timer)
    this.submit()
  }
}
