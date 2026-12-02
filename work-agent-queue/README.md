<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Agent Queue

`kickside/work-agent-queue` ships one KickSide Work pack, `Agent Queue`, for
boards where agents or people claim tasks. It requires Work 0.1.53 or newer,
owns no tables and declares no host requirements.

Install the pack on a board from Work Admin or pass
`pack: kickside.work.agent_queue:pack` when creating the board. It adds a
`task` item type with the fields `title`, `claimant` and `claim_expires_at`
and the `agent_queue` process:

| Transition | From | To | Effect |
| --- | --- | --- | --- |
| `claim` | `queued` | `claimed` | Requires `claimant` and `claim_expires_at`. |
| `renew` | `claimed` | `claimed` | Sets a later expiry. |
| `release` | `claimed` | `queued` | Clears the claim. |
| `complete` | `claimed` | `done` | Clears the claim. |

Claims are fenced by the item version: a transition that carries a stale
version is refused. A timer on `claim_expires_at` releases an expired claim
back to `queued`. The claim fields change only through transitions.
