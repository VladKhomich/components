// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'
import { expect, it, vi } from 'vitest'
import { acquireImage } from './images'

it('shares a preview until its final reader leaves, including while the request is pending', async () => {
  const get = vi.spyOn(api, 'get')
  const blob = new Blob(['image'])
  const create = vi.spyOn(URL, 'createObjectURL').mockReturnValue('blob:preview')
  const revoke = vi.spyOn(URL, 'revokeObjectURL').mockImplementation(() => {})
  try {
    get.mockResolvedValue({ data: blob } as Awaited<ReturnType<typeof api.get>>)
    const list = acquireImage('logo', 1)
    const drawer = acquireImage('logo', 1)
    list.release()
    expect(await drawer.url).toBe('blob:preview')
    expect(get).toHaveBeenCalledTimes(1)
    expect(revoke).not.toHaveBeenCalled()
    drawer.release()
    await Promise.resolve()
    expect(revoke).toHaveBeenCalledTimes(1)
    const reopened = acquireImage('logo', 1)
    reopened.release()
    await reopened.url
    expect(get).toHaveBeenCalledTimes(2)
    expect(create).toHaveBeenCalledTimes(2)
    expect(revoke).toHaveBeenCalledTimes(2)
  } finally {
    vi.restoreAllMocks()
  }
})
