import { Controller } from "@hotwired/stimulus"

const COLORS = ["#ffc400", "#111111", "#ffffff", "#ff8a00", "#3ddc97"]

// Easter egg: a confetti burst and a toast the first time a milestone number of stones is reached.
export default class extends Controller {
  static values = { stones: Number, milestones: { type: Array, default: [10, 25, 50, 100] }, message: String }

  connect() {
    if (!this.milestonesValue.includes(this.stonesValue)) return

    const key = `cairn:summit:${this.stonesValue}`
    if (localStorage.getItem(key)) return
    localStorage.setItem(key, "1")

    this.toast()
    if (!matchMedia("(prefers-reduced-motion: reduce)").matches) this.confetti()
  }

  toast() {
    const toast = document.createElement("div")
    toast.className = "egg-toast"
    toast.setAttribute("role", "status")
    toast.textContent = this.messageValue
    document.body.append(toast)
    setTimeout(() => toast.remove(), 5000)
  }

  confetti() {
    const layer = document.createElement("div")
    layer.className = "egg-confetti"
    layer.setAttribute("aria-hidden", "true")
    for (let i = 0; i < 80; i++) {
      const piece = document.createElement("i")
      piece.style.left = `${Math.random() * 100}%`
      piece.style.background = COLORS[i % COLORS.length]
      piece.style.animationDelay = `${Math.random() * 0.6}s`
      piece.style.animationDuration = `${1.8 + Math.random() * 1.4}s`
      piece.style.setProperty("--drift", `${Math.round(Math.random() * 200 - 100)}px`)
      layer.append(piece)
    }
    document.body.append(layer)
    setTimeout(() => layer.remove(), 4000)
  }
}
