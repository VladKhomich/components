// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
customElements.define('example-dispatch-badge', class extends HTMLElement {
  set item(value) {
    this.textContent = value?.values?.dispatch_code ?? ''
  }
})

customElements.define('example-dispatch-board', class extends HTMLElement {
  connectedCallback() {
    this.textContent = 'Dispatch'
  }
})
