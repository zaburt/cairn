import { Controller } from "@hotwired/stimulus"
import flatpickr from "flatpickr"
import { Turkish } from "flatpickr-tr"

const DATE = { dmy: "d/m/Y", mdy: "m/d/Y", ymd: "Y-m-d" }

export default class extends Controller {
  static values = { date: { type: String, default: "dmy" }, time: { type: String, default: "24h" }, locale: String, dateOnly: Boolean }

  connect() {
    const twentyFour = this.timeValue === "24h"
    const date = DATE[this.dateValue] || DATE.dmy
    this.picker = flatpickr(this.element, {
      enableTime: !this.dateOnlyValue,
      time_24hr: twentyFour,
      dateFormat: this.dateOnlyValue ? "Y-m-d" : "Y-m-d\\TH:i",
      altInput: true,
      altFormat: this.dateOnlyValue ? date : `${date} ${twentyFour ? "H:i" : "h:i K"}`,
      allowInput: this.dateOnlyValue,
      // The native phone picker can drop the time part, so always use the same calendar with a time row.
      disableMobile: true,
      locale: this.localeValue === "tr" ? Turkish : "default"
    })
  }

  disconnect() {
    this.picker?.destroy()
  }
}
