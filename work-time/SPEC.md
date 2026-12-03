<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Work Time specification

## Over-estimate events

`time.over_estimate` signals changes to over-estimate state observed by the
projection on boards with board-wide item visibility, so a crossing that
reverts between observations may emit no event and automations can query the
over-estimate filter for the current state.

The estimate feed appends signals before updating the filter's stored flags.
If the append or flag update fails, Core retries the batch. Threads deduplicates
repeated signals by item and Work update sequence. The flag update recomputes the
comparison from the current total under the attachment lock.

## Attachment deletion

Core's component delete job pages through the Work Time attachment data before
unregistering it. Retention expires worklogs and drains retired item scopes.
