// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'

class ShelfPanel extends HTMLElement {
  static observedAttributes = ['catalog-id', 'product-id']
  #revision = 0

  connectedCallback() {
    return this.#load()
  }

  attributeChangedCallback() {
    if (this.isConnected) void this.#load()
  }

  async #load() {
    const revision = ++this.#revision
    const catalog = this.getAttribute('catalog-id')
    const product = this.getAttribute('product-id')
    if (!catalog || !product) {
      this.textContent = ''
      return
    }
    this.textContent = 'Loading shelf bin…'
    try {
      const { data } = await api.get(`/api/v1/pim/catalogs/${encodeURIComponent(catalog)}/product`, { params: { id: product } })
      if (data.success === false) throw new Error(data.message)
      const bin = data.data.values['shelf.bin']?.value
      if (this.isConnected && revision === this.#revision) {
        this.textContent = bin ? `Shelf bin ${bin}` : 'No shelf bin assigned'
      }
    } catch {
      if (this.isConnected && revision === this.#revision) this.textContent = 'Could not load shelf bin'
    }
  }
}

customElements.define('example-shelf-panel', ShelfPanel)
