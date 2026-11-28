import { Controller } from "@hotwired/stimulus"

// Applies the chosen theme immediately; "auto" falls back to the OS preference.
export default class extends Controller {
  apply() {
    const root = document.documentElement
    if (this.element.value === "auto") root.removeAttribute("data-theme")
    else root.setAttribute("data-theme", this.element.value)
  }
}
