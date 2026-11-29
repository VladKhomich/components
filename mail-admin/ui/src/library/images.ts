// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'

type Preview = { readers: number; url: Promise<string | undefined> }
const previews = new Map<string, Preview>()

// The list and drawer may display the same revision. Keep the URL until its last tile leaves.
export function acquireImage(name: string, revision: number) {
  const key = JSON.stringify([name, revision])
  let preview = previews.get(key)
  if (!preview) {
    const url = Promise.resolve(api.get(`/api/v1/mail/library/asset/${encodeURIComponent(name)}/content`, { responseType: 'blob' }))
      .then(response => response.data instanceof Blob ? URL.createObjectURL(response.data) : undefined, () => undefined)
    preview = { readers: 0, url }
    previews.set(key, preview)
    const entry = preview
    void url.then(value => {
      if (!value && previews.get(key) === entry) previews.delete(key)
    })
  }
  const entry = preview
  entry.readers++
  return {
    url: entry.url,
    release() {
      if (--entry.readers > 0) return
      if (previews.get(key) === entry) previews.delete(key)
      void entry.url.then(url => { if (url) URL.revokeObjectURL(url) })
    },
  }
}
