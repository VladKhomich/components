// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

class InspectionView extends HTMLElement {
  static observedAttributes = ['catalog-id', 'product-id']

  connectedCallback() {
    this.attributeChangedCallback()
  }

  attributeChangedCallback() {
    const catalog = this.getAttribute('catalog-id')
    const product = this.getAttribute('product-id')
    this.textContent = catalog && (product ? `Inspection for product ${product}` : 'Catalog inspection') || ''
  }
}

customElements.define('example-inspection', InspectionView)
