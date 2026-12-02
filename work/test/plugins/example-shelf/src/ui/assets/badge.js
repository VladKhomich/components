// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
class ShelfBadge extends HTMLElement {
  set summary(value) {
    this.textContent = value?.badge === 'shelf' ? 'Shelf' : ''
  }
}

customElements.define('example-shelf-badge', ShelfBadge)
