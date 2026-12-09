// Configure your import map in config/importmap.rb. Read more: https://github.com/rails/importmap-rails
import "@hotwired/turbo-rails"
import "controllers"

import "trix"
import "@rails/actiontext"

// Turbo only swaps <body>, so carry the theme (and language) of the new page over to <html>.
document.addEventListener("turbo:before-render", (event) => {
  const next = event.detail.newBody.ownerDocument.documentElement
  for (const attr of ["data-theme", "lang"]) {
    if (next.hasAttribute(attr)) document.documentElement.setAttribute(attr, next.getAttribute(attr))
    else document.documentElement.removeAttribute(attr)
  }
})

console.log(
  "%c▲ Cairn\n%cLooking under the hood? Come hike with us.\n🥾 Add one more stone to the pile.",
  "color:#ffc400;background:#111;font:700 20px system-ui;padding:4px 10px", "color:inherit;font:14px system-ui"
)
