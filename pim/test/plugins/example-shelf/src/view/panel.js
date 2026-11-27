// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
class ShelfPanel extends HTMLElement {
  set product(product) {
    const bin = product?.values?.['shelf.bin']?.value
    this.textContent = bin ? `Shelf bin ${bin}` : 'No shelf bin assigned'
  }
}

customElements.define('example-shelf-panel', ShelfPanel)
