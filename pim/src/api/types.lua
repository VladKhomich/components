-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0

type Envelope = { [string]: unknown }
type ReadParams = { text: { string }?, int: { string }?, bool: { string }?, json: { string }?, list: { string }?, path: { string }?, product: boolean? }

return {
    Envelope = Envelope,
    ReadParams = ReadParams,
}
