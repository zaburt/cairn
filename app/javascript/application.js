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
