import { Controller } from "@hotwired/stimulus"

// Applies the chosen theme immediately; "auto" falls back to the OS preference.
// The change sweeps across the page in a circle that grows from the select.
export default class extends Controller {
  apply() {
    const root = document.documentElement
    const set = () => {
      if (this.element.value === "auto") root.removeAttribute("data-theme")
      else root.setAttribute("data-theme", this.element.value)
    }
    if (!document.startViewTransition || matchMedia("(prefers-reduced-motion: reduce)").matches) return set()

    const box = this.element.getBoundingClientRect()
    const x = box.left + box.width / 2, y = box.top + box.height / 2
    const radius = Math.hypot(Math.max(x, innerWidth - x), Math.max(y, innerHeight - y))
    root.classList.add("theme-reveal")
    const transition = document.startViewTransition(set)
    transition.ready.then(() => root.animate(
      { clipPath: [ `circle(0 at ${x}px ${y}px)`, `circle(${radius}px at ${x}px ${y}px)` ] },
      { duration: 700, easing: "ease-in-out", pseudoElement: "::view-transition-new(root)" }
    ))
    transition.finished.finally(() => root.classList.remove("theme-reveal"))
  }
}
