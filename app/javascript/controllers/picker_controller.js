import { Controller } from "@hotwired/stimulus"
import TomSelect from "tom-select"

// Turns a multiple <select> into a searchable chip picker. The original select stays in the form,
// so submitting, autosubmit filters and server-side params keep working unchanged.
export default class extends Controller {
  static values = { noResults: { type: String, default: "No results" } }

  connect() {
    const noResults = this.noResultsValue
    this.picker = new TomSelect(this.element, {
      plugins: ["remove_button", "checkbox_options"],
      closeAfterSelect: false,
      hidePlaceholder: false,
      maxOptions: null,
      dropdownParent: "body",
      render: { no_results: () => `<div class="no-results">${noResults}</div>` }
    })
  }

  disconnect() {
    this.picker?.destroy()
    this.picker = null
  }
}
