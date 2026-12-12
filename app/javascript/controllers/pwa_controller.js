import { Controller } from "@hotwired/stimulus"

const DISMISS_KEY = "baba:install-dismissed"
const DISMISS_DAYS = 30

// State outlives Turbo page swaps (the controller reconnects on every visit).
let installPrompt = null
let badgeCleared = false

window.addEventListener("beforeinstallprompt", (event) => {
  event.preventDefault()
  installPrompt = event
  window.dispatchEvent(new Event("pwa:change"))
})
// A new worker activates by itself. Reload once so the page matches it, but not on the very first
// install, and not while a form has unsaved input (Turbo reloads on the next visit anyway).
function formIsDirty() {
  return Array.from(document.querySelectorAll("form input, form textarea, form select")).some((field) => {
    if (field.type === "checkbox" || field.type === "radio") return field.checked !== field.defaultChecked
    if (field.tagName === "SELECT") return Array.from(field.options).some((option) => option.selected !== option.defaultSelected)
    return !["hidden", "submit", "button"].includes(field.type) && field.value !== field.defaultValue
  })
}
if ("serviceWorker" in navigator) {
  let hadController = Boolean(navigator.serviceWorker.controller)
  let reloading = false
  navigator.serviceWorker.addEventListener("controllerchange", () => {
    if (!hadController) { hadController = true; return }
    if (reloading || formIsDirty()) return
    reloading = true
    window.location.reload()
  })
}
window.addEventListener("appinstalled", () => {
  installPrompt = null
  window.dispatchEvent(new Event("pwa:change"))
})

// Registers the service worker and shows the "install Baba" hint.
export default class extends Controller {
  static targets = ["message", "action", "menuItem"]
  static values = {
    workerUrl: String, install: String, installAction: String,
    ios: String
  }

  connect() {
    this.refresh = this.refresh.bind(this)
    window.addEventListener("pwa:change", this.refresh)
    this.clearBadge = this.clearBadge.bind(this)
    document.addEventListener("visibilitychange", this.clearBadge)
    this.register()
    this.refresh()
    // Only when the app is opened, not on every Turbo visit: a push that arrives while you use the app
    // (for example one you just sent yourself) must stay in the tray.
    if (!badgeCleared) {
      badgeCleared = true
      this.clearBadge()
    }
  }

  disconnect() {
    window.removeEventListener("pwa:change", this.refresh)
    document.removeEventListener("visibilitychange", this.clearBadge)
  }

  // Opening the app counts as reading: drop the icon badge and the notifications in the tray.
  async clearBadge() {
    if (document.visibilityState !== "visible" || !("serviceWorker" in navigator)) return
    if ("clearAppBadge" in navigator) navigator.clearAppBadge().catch(() => {})
    const registration = await navigator.serviceWorker.getRegistration()
    const shown = registration ? await registration.getNotifications() : []
    shown.forEach((notification) => notification.close())
  }

  async register() {
    if (!("serviceWorker" in navigator)) return
    await navigator.serviceWorker.register(this.workerUrlValue, { scope: "/" })
    this.shareAssets()
  }

  async shareAssets() {
    const { active } = await navigator.serviceWorker.ready
    const urls = performance.getEntriesByType("resource").map((entry) => entry.name).filter((name) => name.includes("/assets/"))
    active.postMessage({ type: "CACHE_ASSETS", urls })
  }

  refresh() {
    this.menuItemTarget.hidden = this.installed || !(installPrompt || this.ios)
    if (this.installed || this.dismissed) return this.hide()
    if (installPrompt) return this.show("install", this.installValue, this.installActionValue)
    if (this.ios) return this.show("ios", this.iosValue)
    this.hide()
  }

  show(mode, message, action) {
    this.mode = mode
    this.messageTarget.textContent = message
    this.actionTarget.hidden = !action
    if (action) this.actionTarget.textContent = action
    this.element.hidden = false
  }

  hide() {
    this.mode = null
    this.element.hidden = true
  }

  async act() {
    if (this.mode === "install") this.prompt()
  }

  async prompt() {
    installPrompt.prompt()
    await installPrompt.userChoice
    installPrompt = null
    this.refresh()
  }

  // Menu entry: install now, or show the iOS instructions even if the hint was dismissed before.
  install() {
    localStorage.removeItem(DISMISS_KEY)
    if (installPrompt) this.prompt()
    else this.refresh()
  }

  dismiss() {
    localStorage.setItem(DISMISS_KEY, String(Date.now()))
    this.hide()
  }

  get installed() {
    return window.matchMedia("(display-mode: standalone)").matches || navigator.standalone === true
  }

  get dismissed() {
    const at = Number(localStorage.getItem(DISMISS_KEY))
    return at && Date.now() - at < DISMISS_DAYS * 86400000
  }

  get ios() {
    return /iphone|ipad|ipod/i.test(navigator.userAgent) ||
      (navigator.platform === "MacIntel" && navigator.maxTouchPoints > 1)
  }
}
