<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Templates harness

Create boards, versions and requests through the installed Work and Templates contracts. The Core sweeper runs on its normal schedule. Retention cases pass committed event sequences to Templates' shipped repositories and check which records retire. Core computes its prune boundary from event age and projection progress. Its public API exposes the boundary but provides no command to advance it on demand. The tests cover replay across real policy updates, replay after attachment teardown, and refusal when a redelivery has no retained receipt. The transition from a committed Work receipt to actual Core event expiry follows Core's installed schedule.

Recurring-item waits subscribe to board invalidations before reading Work. Attachment reconciliation uses the public Jobs status read because Work's plugin lifecycle checkpoint has no public notification. Component queries check the attachment's deletion handoff.

Database cleanup cases check that release and rollback errors retain the original operation error in `details.operation_error`.
Catalog error cases check that a missing encoded preset, Work client, or request key hash returns a native `INTERNAL` error.
Apply fault cases inject a Work failure around the catalog and action writer in the unit suite. Board setup, retry and replay calls use the public contracts.
