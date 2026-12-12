import { Controller } from "@hotwired/stimulus"

const DISMISS_KEY = "baba:install-dismissed"
const DISMISS_DAYS = 30

// State outlives Turbo page swaps (the controller reconnects on every visit).
let installPrompt = null
let waitingWorker = null

window.addEventListener("beforeinstallprompt", (event) => {
  event.preventDefault()
  installPrompt = event
  window.dispatchEvent(new Event("pwa:change"))
})
// Reload once when an update takes over, but not on the very first install.
if ("serviceWorker" in navigator) {
  let hadController = Boolean(navigator.serviceWorker.controller)
  let reloading = false
  navigator.serviceWorker.addEventListener("controllerchange", () => {
    if (!hadController) { hadController = true; return }
    if (reloading) return
    reloading = true
    window.location.reload()
  })
}
window.addEventListener("appinstalled", () => {
  installPrompt = null
  window.dispatchEvent(new Event("pwa:change"))
})

// Registers the service worker and shows an update prompt or an "install Baba" hint.
export default class extends Controller {
  static targets = ["message", "action", "menuItem"]
  static values = {
    workerUrl: String, install: String, installAction: String,
    ios: String, update: String, updateAction: String
  }

  connect() {
    this.refresh = this.refresh.bind(this)
    window.addEventListener("pwa:change", this.refresh)
    this.register()
    this.refresh()
  }

  disconnect() {
    window.removeEventListener("pwa:change", this.refresh)
  }

  async register() {
    if (!("serviceWorker" in navigator)) return
    const registration = await navigator.serviceWorker.register(this.workerUrlValue, { scope: "/" })
    this.watchForUpdate(registration)
    this.shareAssets()
  }

  async shareAssets() {
    const { active } = await navigator.serviceWorker.ready
    const urls = performance.getEntriesByType("resource").map((entry) => entry.name).filter((name) => name.includes("/assets/"))
    active.postMessage({ type: "CACHE_ASSETS", urls })
  }

  watchForUpdate(registration) {
    const track = (worker) => {
      worker.addEventListener("statechange", () => {
        if (worker.state === "installed" && navigator.serviceWorker.controller) this.found(worker)
      })
    }
    if (registration.waiting && navigator.serviceWorker.controller) this.found(registration.waiting)
    registration.addEventListener("updatefound", () => track(registration.installing))
  }

  found(worker) {
    waitingWorker = worker
    window.dispatchEvent(new Event("pwa:change"))
  }

  refresh() {
    this.menuItemTarget.hidden = this.installed || !(installPrompt || this.ios)
    if (waitingWorker) return this.show("update", this.updateValue, this.updateActionValue)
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
    if (this.mode === "update") {
      waitingWorker.postMessage("SKIP_WAITING")
    } else if (this.mode === "install") {
      this.prompt()
    }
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
    if (this.mode !== "update") localStorage.setItem(DISMISS_KEY, String(Date.now()))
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
