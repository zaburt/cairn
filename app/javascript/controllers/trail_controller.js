import { Controller } from "@hotwired/stimulus"

const KONAMI = ["ArrowUp", "ArrowUp", "ArrowDown", "ArrowDown", "ArrowLeft", "ArrowRight", "ArrowLeft", "ArrowRight", "b", "a"]
const STORAGE_KEY = "cairn:trail-stones"

// Easter egg: the Konami code sends a hiker across the screen, who leaves one more stone on a growing cairn.
export default class extends Controller {
  connect() {
    this.progress = 0
    this.onKey = (event) => {
      const key = event.key.length === 1 ? event.key.toLowerCase() : event.key
      this.progress = key === KONAMI[this.progress] ? this.progress + 1 : (key === KONAMI[0] ? 1 : 0)
      if (this.progress === KONAMI.length) {
        this.progress = 0
        this.walk()
      }
    }
    document.addEventListener("keydown", this.onKey)
  }

  disconnect() {
    document.removeEventListener("keydown", this.onKey)
  }

  walk() {
    if (document.querySelector(".egg-hiker")) return

    const stones = Math.min(parseInt(localStorage.getItem(STORAGE_KEY) || "0", 10) + 1, 12)
    localStorage.setItem(STORAGE_KEY, stones)

    const hiker = document.createElement("div")
    hiker.className = "egg-hiker"
    hiker.setAttribute("aria-hidden", "true")
    hiker.textContent = "🥾"
    document.body.append(hiker)

    const cairn = document.createElement("div")
    cairn.className = "egg-cairn"
    cairn.setAttribute("aria-hidden", "true")
    for (let i = 0; i < stones; i++) {
      const stone = document.createElement("i")
      stone.style.width = `${3 - i * 0.2}rem`
      cairn.append(stone)
    }

    hiker.addEventListener("animationend", () => {
      hiker.remove()
      document.body.append(cairn)
      setTimeout(() => cairn.remove(), 4000)
    })
  }
}
