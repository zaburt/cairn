import { Controller } from "@hotwired/stimulus"

// Turns Web Push on or off for this browser and keeps the server's device list in step.
export default class extends Controller {
  static targets = ["status", "enable", "disable"]
  static values = { key: String, subscribeUrl: String, devices: Object, statusTexts: Object }

  connect() {
    this.refresh()
  }

  async refresh() {
    const state = await this.state()
    this.statusTarget.textContent = this.statusTextsValue[state.name]
    this.enableTarget.hidden = state.name !== "off"
    this.disableTarget.hidden = state.name !== "on"
  }

  async state() {
    if (!("serviceWorker" in navigator) || !("PushManager" in window) || !("Notification" in window)) {
      const iosBrowser = /iphone|ipad|ipod/i.test(navigator.userAgent)
      return { name: iosBrowser ? "ios_install" : "unsupported" }
    }
    if (!this.keyValue) return { name: "unconfigured" }
    if (Notification.permission === "denied") return { name: "denied" }
    const subscription = await this.currentSubscription()
    const known = subscription && this.devicesValue[subscription.endpoint]
    return { name: known ? "on" : "off", subscription }
  }

  async currentSubscription() {
    const registration = await navigator.serviceWorker.ready
    return registration.pushManager.getSubscription()
  }

  async enable() {
    if (await Notification.requestPermission() !== "granted") return this.refresh()
    const registration = await navigator.serviceWorker.ready
    const subscription = await registration.pushManager.getSubscription() ||
      await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: this.urlBase64ToBytes(this.keyValue)
      })
    const json = subscription.toJSON()
    await this.request("POST", this.subscribeUrlValue, {
      endpoint: json.endpoint, p256dh: json.keys.p256dh, auth: json.keys.auth
    })
    window.Turbo.visit(window.location.href, { action: "replace" })
  }

  async disable() {
    const subscription = await this.currentSubscription()
    if (!subscription) return this.refresh()
    const id = this.devicesValue[subscription.endpoint]
    await subscription.unsubscribe()
    if (id) await this.request("DELETE", `${this.subscribeUrlValue}/${id}`)
    window.Turbo.visit(window.location.href, { action: "replace" })
  }

  request(method, url, body) {
    return fetch(url, {
      method,
      headers: {
        "Content-Type": "application/json",
        "Accept": "application/json",
        "X-CSRF-Token": document.querySelector("meta[name=csrf-token]").content
      },
      body: body && JSON.stringify(body)
    })
  }

  urlBase64ToBytes(base64) {
    const padded = (base64 + "=".repeat((4 - (base64.length % 4)) % 4)).replace(/-/g, "+").replace(/_/g, "/")
    return Uint8Array.from(atob(padded), (c) => c.charCodeAt(0))
  }
}
