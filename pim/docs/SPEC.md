<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# kickside/pim — Product Information Module specification

## Catalog UI binding

A shell provider binds `kickside.pim:plugin`. Its `describe().ui_apps` lists each app's `id`, `title`, `icon` and one destination. Use `page` for a local catalog-route prefix or `component` for a web component tag. Append a slash and the encoded catalog component ID to the route, or pass the ID to the component as its `catalog-id` property. The plugin's `describe().packs` lists presets with `id`, `title` and `ui_app`. App and pack IDs belong to the namespace of the plugin binding. `schema_options` lists apps and packs from admitted providers.

`create` and `PIMCatalogCreate` accept an optional `ui_app` ID. The optional `pack` selects a preset. An explicit `ui_app` takes precedence. Catalog ADMIN can set the binding through `update`, `PIMCatalogUpdate`, or `POST /pim/catalogs/{id}/settings`. Pass an empty string to clear it. PIM validates the effective binding against admitted providers before writing it. Schema application preserves the binding.

`list`, `PIMCatalogs`, and `GET /pim/catalogs` expose the optional binding for each readable catalog. Pass `ui_app` to apply the exact filter before pagination and use the same filter with each `after` offset. The exact catalog summary also returns the binding when set.

This document specifies the core backend and its extension contracts in `kicksideai/components/pim`. UI shells and plugin implementations are separate modules; their declarations below describe integration boundaries, not bundled deliverables. The admin module is delivered separately, with consumer UI planned later.

PIM is the product record: identity, typed values per context, hierarchy,
readiness and immutable releases. Everything else — pricing, inventory,
media, suppliers, channels, storefronts — is a plugin module that extends it
through the seams in §3 and §12.

## Modules

| Module | Holds | Depends on |
|---|---|---|
| `kickside/pim` | domain, persistence, projection, commands, reads, schema, release, proposals, history, trash, contracts `kickside.pim:catalog` and `kickside.pim:link_target`, backend extension types (type, aspect, check, scope), settings definitions, HTTP API, portability, retention owner, catalog component binding | core, component, jobs, execution, contract, migration, settings |
| `kickside/pim-ui` | The visual shell supplies catalog surfaces, a `ui.nav_item` and a renderer for plugin placements from `get_schema`. | pim (HTTP + contract only) |
| `kickside/pim-flow` | integration: pullable sources (products, publications, proposals), writable sink, event ports, Blocks, agent tools trait — thin bindings over the catalog contract; imports nothing from `kickside.pim.persist` | pim, data, automation |

The backend imports nothing from the shell. It declares no views or navigation entries. Separate admin or consumer modules use the catalog contract and HTTP API and own their platform mounts.

Namespaces (one concern each):

- `kickside/pim`: `kickside.pim` (definition, deps, requirements, consts,
  types, requests, contracts `catalog` and `link_target`) · `.binding` (kind,
  deletable, service binding, public metadata) · `.events` · `.domain` (document, resolve,
  evaluate, snapshot, policy) · `.schema` (compile, merge, classify, sections) ·
  `.persist` (catalog, product, term, derived, release, proposal, history, merge,
  receipt, creation, asset and rebuild repositories, item index, projection, materializer) · `.migrations` ·
  `.command` (create, items, item_state, item_patch, writer, proposals, releases) ·
  `.read` (access, locate, reader, feeds, releases) · `.service` · `.api` · `.jobs`
  (rebuild) · `.retention` · `.types` · `.plugins` (checks) · `.settings` ·
  `.security` · `.portability`. Sink, source and ports live in `kickside/pim`
  until the `kickside/pim-flow` split (17).
- `kickside/pim-ui`: `kickside.pim.ui` (definition, static, views, nav item)
  · `.ui.api` · `.ui.extensions` · `.ui.security`.
- `kickside/pim-flow`: `kickside.pim.flow` · `.flow.source` · `.flow.sink` ·
  `.flow.ports` · `.flow.blocks` · `.flow.traits` · `.flow.security`. Plugins likewise split
backend entries (types, aspects, link targets, checks, scopes) from UI
entries (editors, link views, panels).

## 0. Invariants

1. **One log.** Every catalog change is an event on the catalog's Core
   thread. Catalog tables are written only by the projection and its jobs,
   with owner-held exceptions: creation provenance, frozen import work and replay admission; `proposal`, review state written by the
   `propose`/`decide` commands (§11), and retention pruning of expired
   change rows and tombstones (§5.8), which removes rows and never adds
   state.
2. **Serialized acceptance.** A command validates against the projection at
   thread head `S` and appends with `expect = { head = S }`; a concurrent
   append makes it retry, so every invariant is checked against exactly the
   state it extends, on both engines, without a PIM lock.
3. **Read your writes.** A command returns after the projection covers its
   append. Every read reports `as_of` and accepts `min_seq`.
4. **Stable meaning.** An attribute id never changes representation; equality,
   uniqueness and order come from built-in forms only.
5. **Explicit absence.** A coordinate is `absent`, `cleared` or `provided`.
   Only `absent` falls back.
6. **One resolver, one evaluator** (2.6, 2.7), used by projection, reads and
   release.
7. **Self-contained releases.** A release stores everything needed to read it
   and is never modified.
8. **Durable state, expiring log.** Events expire after retention; everything
   a reader, auditor or plugin needs later lives in projected state: products,
   change history (5.6), releases, publications, tombstones.
9. **Declared extension.** PIM core names no plugin. Plugins extend PIM only
   through the seams of §3 and §12; plugin code PIM runs is trusted installed
   code, referenced by registry id, and its failures are explicit — never a
   widened read, never a silently accepted write.
10. **Bounded work.** Every command, read, fold and job batch has a limit (16).
    A deadline retains fractional seconds when passed to Core: the transmitted
    timestamp and the local nanosecond comparison name the same instant.

## 1. Model

| Noun | Meaning |
|---|---|
| **Catalog** | Component (thread, ACL, lifecycle, settings) |
| **Schema** | Versioned declaration: dimensions, aspects, attributes, vocabularies, families, sources, channels, plugin membership |
| **Product** | Identity + value document; models (inner nodes) and items (leaves) |
| **Term** | Controlled value in a vocabulary |
| **Release** | Immutable snapshot of an item |
| **Proposal** | A command waiting for a decision |
| **Plugin** | A Kickside module that declares PIM extensions (§3) |

What Kickside supplies and PIM does not rebuild:

| Need | Platform mechanism |
|---|---|
| History, ordering, write serialization | Catalog thread events, `seq`, thread-row lock, `expect.head` |
| Product version | Subject `p:<product_id>`, `subject_version` |
| Idempotent retries | PIM receipt store with head-checked catalog facts; event `external` identity |
| Read models | Core projection (worker, cursor, catch-up) |
| Background work, retries | Jobs (`slot`, `demand`, `enqueue_tx`, attempt policy) under `kickside.execution` identity |
| Authorization | Component ACL READ / WRITE / ADMIN; security policies |
| Deletion | `kickside.contract:deletable` + reaper + cleanup cascade |

| Retention | `kickside.retention.owner` under the Core tick |
| Assets | Uploads owned by the catalog |
| Integration | Automation ports, `kickside.data:pullable` sources, `kickside.data:writable` sinks, Blocks |
| Configuration | `kickside.settings:definition` (admin-editable deployment defaults) |
| UI | `view.component` tags loaded by `loadByTagName`, `ui.nav_item`; Inbox review Block for optional proposal routing |

PIM is unpublished: one initial migration creates the final catalog, merge, retention, release-job, schema-work and teardown-queue tables in both SQL dialects, including the seeded retention position.

Native error codes identify conditions across entrypoints. Local infrastructure errors use `contract_unavailable`, `database_unavailable`, `row_corrupt` or `internal`; malformed stored JSON and required SQL columns share `row_corrupt`. Domain request conditions such as `unknown_source`, `proposal_not_found`, and `removal_target_not_found` retain distinct codes. Context wrapping preserves the received kind, retryability and details.

| Condition | Native kind | Code | Retryability |
|---|---|---|---|
| Missing contract or client | `UNAVAILABLE` | `contract_unavailable` | retryable at coded infrastructure boundaries |
| Missing or malformed persisted column | `INTERNAL` | `row_corrupt` | false |
| Settings read returns no usable result | `UNAVAILABLE` | `settings_unavailable` | true |
| Stored setting violates its declaration | `INTERNAL` | `settings_value_invalid` | false |
| Plugin id names no plugin entry | `INVALID` | `unknown_plugin` | false |
| Malformed plugin declaration | `INVALID` | `plugin_invalid` | false |
| Invalid contributed tool declaration | `INVALID` | `plugin_tool_invalid` | false |
| Invalid declared projection | `INVALID` | `plugin_projection_invalid` | false |
| Required plugin is not active, or deactivation leaves a dependent active | `INVALID` | `plugin_required` | false |
| Schema names a seam without its owning plugin active | `INVALID` | `plugin_seam_unowned` | false |
| Deactivation leaves an owned seam in the schema | `INVALID` | `plugin_seam_in_use` | false |
| A schema proposal changes the owner of an aspect or vocabulary | `INVALID` | `schema_owner_changed` | false |
| Effective plugin configuration fails `config_schema` | `INVALID` | `plugin_config_invalid` | false |
| Plugin is inactive on the catalog | `NOT_FOUND` | `plugin_inactive` | false |
| Type id names no type entry | `INVALID` | `unknown_type` | false |
| Scope id names no scope entry | `INVALID` | `unknown_scope` | false |
| Link kind names no link-kind binding | `INVALID` | `unknown_link_kind` | false |
| Committed inventory publication remains | `UNAVAILABLE` | `publication_pending` | true, with `committed = true` and source cause |

`authentication_required` identifies a missing authenticated request actor.
The knowledge implementation currently uses `caller_required` for an absent
actor or internal execution scope, and `method_absent` for an unavailable
contract method. The Block adapter currently uses `INTERNAL /
contract_unavailable` for a missing method. These implementation boundaries
remain outside this batch; their vocabulary still requires convergence.
Native dependency failures retain their kind and received code.

The published component metadata operation authorizes
`component.runtime_meta.write` against a runtime component id, and execution
identity resolution requires `security.actor.create` against the selected
runtime principal plus access to its live policy groups. Those ids cannot be
enumerated in a static module declaration. The existing conditioned catalog
metadata and knowledge retrieval wildcard grants remain platform limitations;
replacing them requires platform-owned exact-entry operations that perform
these authorizations internally.


Keeper mechanisms PIM does not need, and why:

| Keeper | PIM |
|---|---|
| Outbox, input/output workers, retry processor | The Core thread is the outbox; the projection is the single input worker; Jobs and dataflow carry async work with their own retry policy |
| Same-transaction plugin hooks | Plugins never write inside a PIM transaction (§3.9) |
| Counter delta + boot repair + periodic sweep | Counters are projection fields written by the single writer in the fold transaction; nothing bypasses it |
| `audit_log` written by handlers | Change history is a projection (5.6) |
| Physical plugin columns (later folded into JSONB) | Values in the document, generated indexed columns per catalog |
| Hand-maintained capability lists in backend and frontend | Component ACL + per-seam `access` resolved server-side (§13) |

## 2. Values

### 2.1 Dimensions and contexts

```yaml
dimensions:
  - { name: channel, members: [web, amazon, b2b] }
  - { name: locale,  members: [en, de, de-AT, fr], fallback: { de-AT: [de] } }
```

An attribute's `scope` is a subset of dimensions. A context is a tuple over
the scope; each position is a member or `*`. Its key lists the scope
dimensions in declared order: `""` for the empty scope, else
`dim=member;dim=member`. Limits: ≤ 4 dimensions, ≤ 64 members, acyclic
fallback, ≤ 64 resolution candidates per attribute, ≤ 256 served contexts and
≤ 1,000 attributes per family.

### 2.2 Document

```json
{ "101": { "": {"p": 125000, "s": "erp"} },
  "205": { "locale=en": {"p": "Waterproof hiking boot"}, "locale=de": {"c": 1} } }
```

Attribute id → context key → `p` (canonical value) or `c` (cleared); `s` =
source that wrote it. Absent coordinates are not stored. The stored JSON,
including source stamps, is limited to 256 KiB.

### 2.3 Forms

| Form | Canonical value |
|---|---|
| `text` | string, valid UTF-8, no U+0000 |
| `int` | integer, \|x\| < 2^53 |
| `dec` | `{"m": int, "e": int}` reduced, \|m\| < 10^15, −12 ≤ e ≤ 12 |
| `quantity` | `{"v": dec, "u": unit}` with the attribute's unit table |
| `bool` | `true` / `false` |
| `time` | `YYYY-MM-DD` or RFC3339 UTC `…Z`, with at least one digit after a fractional separator |
| `ref` | `{"ref": [kind, id]}`; kinds: `term`, `product`, `asset`, `component`, and link kinds (3.3) |
| `record` | object of named members whose values are forms; depth ≤ 3 |

Record depth counts record forms, including the attribute itself; list/set
containers do not add record levels. Compilation admits depth three and rejects
depth four before storing the declaration.

No JSON floats. Cardinality `one | list | set` is an attribute property; lists
and sets take dense arrays and replace as a whole. An empty table denotes an
empty array. Sets are stored in key order without duplicates.

### 2.4 Keys and order

Forms, never plugins, define:

- **key** — the equality string (≤ 256 bytes) for sets, uniqueness, axes and
  key indexes. `dec`: normalized decimal; `quantity`: the exact amount in the
  canonical unit plus the unit, so `1 lb` equals `453.59237 g`; `text`: the
  string (using Unicode default full case folding when `case: insensitive`);
  `ref`: `kind:id`.
- **order** — for `index: number`, an int64 at the declared `scale` within the
  declared `range` (else rejected at write); quantities order by the
  canonical amount rounded half-up at that scale.

Decimal strings reduce trailing zeros before the mantissa and exponent bounds
are tested. Time keys preserve every significant fractional digit and treat
trailing zeros as part of the same instant.

Quantity config: `units: { <unit>: "<decimal factor>" }`, `canonical`
(factor exactly `1`), `scale`, `range`. Values are entered as `"1.5 lb"` or
`{ value, unit }` and keep the authored unit. `money` is a `dec` with a
`currency` config.

### 2.5 References

Reference semantics descend through every record member and list/set element
according to its declared form and cardinality. A reference member declares
`target`; a term member also declares `vocabulary`. The same traversal drives
write/restore validation, derived link rows, release labels, term merges and
export/import remapping. Import defers the whole attribute value when any of
its members references a product, remaps those references and preserves every
other member. Link paths use zero-based list positions and slash-separated
record names (`~` and `/` in names escape as `~0` and `~1`); an unscoped scalar
reference retains path `0`.

`ref` values are also stored as rows `(product, attribute, context, path,
kind, target)` (5.3). `term` and `product` targets must exist and be active;
retiring or deleting a referenced term or product fails with a capped count;
a product's references to itself do not hold it, and survive its trash and restore.
`asset` targets are immutable Uploads originals owned by the catalog.
`adopt_asset({catalog_id?, upload_id})` requires catalog WRITE and a completed
personal upload owned by the caller. Before copying bytes, PIM requires the
catalog ledger to contain the live reservation for this version. A missing
reservation returns `CONFLICT` with code `asset_reservation_unavailable`.
The result carries a new `asset` reference for product apply. Catalog READ
authorizes its original bytes through Uploads for product, channel, release and
agent consumers. PIM validates ownership,
existence, media type and size at assignment, including nested record members.
Media fields accept exact MIME types or major-type wildcards in `media_types`
and a `max_bytes` ceiling of at most 25 MiB. Asset references require authored
values. A catalog import can reattach only versions its destination owns.

`component` targets must be readable by the principal. PIM resolves components through the Component read
contract and embeds their title (or ID when there is no title) in releases.
Other link-kind targets are resolved by their owner (3.3).

### 2.6 Resolution

`resolve(product, attribute, context)`:

1. `owner` = the product's ancestor or self at the attribute's owning level;
   above it the answer is `not_applicable`.
2. Candidates: per scope dimension `[member, fallbacks…, *]`, combined
   lexicographically (earlier dimensions most significant).
3. The first provided or cleared candidate in `owner`'s document wins
   (cleared → no value).
4. Else the attribute default, else `absent`. The default is normalized by the
   ordinary form path at compilation, for scoped and unscoped attributes alike;
   an explicit clear stops before this step.

Provenance: `{ level: own | inherited, context, fallback, default, source }`.

### 2.7 Evaluation

Readiness combines the item's stored interactive findings with its resolved
requirement sets. Required attributes must be present. Authored attributes
must come from the requested context without fallback or a default. View-wide
check findings belong to each requirement set of the family.

Commands stamp findings into the event when they create, change, move or
restore a live item, so that item's readiness is current when the command
returns. A model change updates its descendants' resolved requirements in the
fold and marks check-backed readiness `check_pending`. A schema rebuild or
check revision rescan marks affected items pending in bounded pages. Pending
items are unready in check-backed sets until the check job records current
findings. Release evaluates interactive and release-cost checks against the
current view.

## 3. Extension model

A plugin is an ordinary Kickside module (own namespace, migrations, tables,
endpoints) plus, when it has UI, a separate UI module. The backend module
depends on `kickside/pim` with `ns.dependency` and declares extensions as
registry entries or contract bindings; PIM discovers them by `meta.type` or
contract. Each seam below states what PIM runs, when, as whom, and how a
failure surfaces.

The owner is the catalog, identified by `catalog_id`; the host is
`kickside/pim`. The host
never knows a specific plugin; a plugin never reaches into host internals
(no imports of host implementation namespaces, no host tables, no private
functions): it uses the host contract, the declared seams and its own tables.

**Grant obligation.** PIM calls plugin code as two principals: the command
caller (types, link resolvers, enforced checks and interactive findings for
written items) and the catalog's execution identity (deferred interactive
checks). The deferred job resolves that identity against current authority.
Both reach plugin contracts through their groups. A plugin grants
`contract.open` on its plugin binding and host-called bindings through
`kickside.pim.security:plugins`. PIM discovers plugin contract implementations
and reads contributions from `describe` after admission.

| Seam | Declared as | Runs | Failure |
|---|---|---|---|
| Type | `kickside.pim.type` entry | command prepare, as caller | item `invalid` / command `unavailable` |
| Plugin | `kickside.pim.plugin` entry; explicit schema membership; configuration in its attachment | host validates schema commands and configuration; lifecycle job converges | structured `problem` and per-plugin `lifecycle`; host and other plugins continue |
| Link kind | `describe().link_kinds` names a `kickside.pim:link_target` binding | command prepare and release, as caller | item `invalid_reference` / command `unavailable` |
| Check | `kickside.pim.check` entry | writes and direct release as caller, deferred checks as the catalog identity | `check_unavailable` finding or rejection for enforced checks |
| Scope | `kickside.pim:scope.match` | query | query `invalid` / `unavailable` |
| Feeds | consume PIM sources (§12) | plugin's own dataflow | plugin's own retries |
| Writes | `apply` / sink as a registered source (§6) | PIM command | ordinary outcomes |
| UI placements | `describe().placements` | browser | shell uses its own view when a slot is empty |
| Shell | `ui.nav_item`, Blocks, tools | Kickside shell | Kickside's own |

PIM owns its extension vocabulary: `kickside.pim.type`, `kickside.pim.plugin`,
`kickside.pim.check` and the `kickside.pim:schema_provider`
contract. Scope entries address rows with `catalog_column` and `product_column`.

### 3.1 Types — `kickside.pim.type`

```yaml
- name: gtin
  kind: registry.entry
  meta:
    type: kickside.pim.type
    form: text
    indexes: [none, key]
    config_schema: { type: object, properties: { prefix: { type: string } } }
    functions:
      normalize: acme.gs1:gtin_normalize     # optional
      validate:  acme.gs1:gtin_validate      # optional
```

The form normalizes first; the type's `normalize` refines a valid form value
and its `validate` returns findings. Both are pure, batched per attribute
(`{ config, values[] }` → `{ results[] }`, one result per value in order:
`{ value } | { error }` from normalize, `{ findings: [{ code?, message }] }`
from validate), and run once per attribute per command in prepare, as the
caller, over the distinct values the command sets. A refused value makes its
item `invalid` (the error as the finding, or the findings); a function that
fails or answers out of shape makes the command `unavailable` (retryable,
code `contract_unavailable`). Compile checks an attribute's `config`
against the type's `config_schema`. Catalog import replays values accepted
when they were exported and skips the functions. They never run in the
projection or a rebuild, and never define key or order (0.4).

Built-in pack `kickside.pim.types`: `text`, `rich_text`, `identifier`,
`integer`, `number`, `quantity`, `money`, `boolean`, `date`, `datetime`,
`select` (term), `reference` (product), `asset` (product media), `link` (bound link kind), `record`.
Built-in type metadata declares `config_schema` for supported representation
settings: text/identifier key matching, integer and decimal scale/range,
Money currency, Quantity units/canonical unit and numeric index settings, and
record members.
Quantity requires a nonempty unit map and canonical unit; the compiler retains
its conversion-factor and canonical-factor checks. Shared schema forms consume
this metadata rather than duplicating type-specific editors.

An attribute declaration may carry `width` (`full`, `half`, `third`,
`quarter`): its share of a form row in the product editor's twelve-column
grid. Compile defaults it from the form (`record`, text that cannot be
key-indexed and repeated values take the row; `bool`, `int`, `dec`, `time` a
third; the rest, quantity included, a half), `get_schema` reports the
resolved width on every attribute,
and a width change is cosmetic. Rows follow the declaration's attribute
order, so an admin lays a form out by ordering attributes and setting widths;
the schema admin page exposes the widths as one apply.

`schema_options` (READ) answers what a catalog's schema may name from the
registry: attribute types with forms, indexes and config schemas, product
scopes with their filters, every installed plugin in the §3.2 state shape
with `config_schema`, and bound link kinds. A declaration the engine refuses is listed
with its `problem` rather than hidden. The pages' schema builder and the
`PIMSchemaOptions` agent tool read it before planning a change; the builder
edits one draft (fields, dimensions, vocabularies and terms, families, channels
and sources, plugins and scopes, policy, raw JSON), reviews it with
`plan_schema` and applies it as one generation with `expected_generation`.
The pim-ui builder reads plugin options from this host backend response. It
edits membership as `plugins: [{ use }]`, keeps initial configuration in a
separate `plugin_configs` request field, and uses `configure_plugin` for later
configuration changes. It renders `active`, structured `problem`, `lifecycle`
and per-kind projection progress from the host's plugin list.

### 3.2 Plugin declaration, membership and configuration

The registry holds declarations only. A catalog's aspects and attributes are
data in its declaration (inline aspects), set by its ADMIN through
`apply_schema`; nothing in the write path reads aspect content from the
registry and nothing tracks registry drift.

One `registry.entry`, `meta.type: kickside.pim.plugin`, declares a plugin.

| Field | Meaning |
|---|---|
| `title`, `description`, `icon` | display |
| `category` | optional purpose heading that groups the plugin in catalog administration |
| `attachment` | binding id of the plugin's attachment component kind; required |
| `config_schema` | JSON schema of the per-catalog configuration; no secret-annotated property at any depth (properties, items, allOf/anyOf/oneOf, `$defs`, local `$ref`); secrecy comes from the schema annotation, never from a property's name |
| `settings` | deployment defaults for configuration values only; a deployment default never activates a plugin |
| `schema` | optional schema provider (declaration fragment for the catalog's schema) |
| `requires` | plugin ids that must be active on the same catalog |
| `seams` | ids of the types, scopes, checks and link kinds this plugin owns; a catalog's schema may name a seam only while its owning plugin is active there |
| `projections` | §3.11 |
| `tools` | agent tool ids contributed while active (§3.12) |

A declaration that fails validation is reported as an installed plugin with a
structured `problem { code, message, field? }`; it is never activatable, and it
never fails a listing, a read, the host projection or another plugin. Codes:
`unknown_plugin` (id names no plugin entry), `plugin_invalid` (malformed
declaration), `plugin_tool_invalid`, `plugin_projection_invalid`,
`plugin_interface_version_unsupported`,
`plugin_required` (a dependency is not active), `plugin_seam_unowned`,
`plugin_seam_conflict` (the schema names a seam claimed by multiple plugins),
`plugin_config_invalid`, `plugin_inactive`. A registry or dependency failure
keeps its native kind and code; only a truly missing or malformed entry becomes
one of these `errors.INVALID` codes (`plugin_inactive` is `errors.NOT_FOUND`).
The same code set applies to types, scopes and link kinds: `unknown_type`,
`unknown_scope`, `unknown_link_kind`.
Seam admission reads ownership from the installed declarations. Resolving a
catalog schema checks the runtime dependencies of plugins active there.

A plugin declares itself once with a `kickside.pim.plugin` entry:

```yaml
- name: plugin
  kind: registry.entry
  meta:
    type: kickside.pim.plugin
    interface_version: 1                  # optional: defaults to 1
    title: Shipping
    settings: acme.shipping                # its deployment configuration defaults namespace
    attachment: acme.shipping:attachment   # required: attachment component kind
    tools: [acme.shipping.tools:quote]      # optional: registered meta.type tool ids
    config_schema: { type: object, properties: { carrier: { type: string } }, required: [carrier] }
    schema:                                # optional: where the fields it contributes come from (one of)
      template:                            # a static fragment: aspects and vocabularies, attributes without ids
        aspects: [ { namespace: shipping, attributes: [ { code: weight, type: kickside.pim.types:quantity, index: number,
          config: { units: { g: "1", kg: "1000" }, canonical: g, scale: 0 } } ] } ]
      provider: acme.shipping:schema       # or a kickside.pim:schema_provider binding resolving the fragment per catalog
```

PIM accepts manifest interface version `1`, including when
`interface_version` is omitted. Other values fail with native
`errors.INVALID` and `details.code = "plugin_interface_version_unsupported"`
before PIM validates the rest of the manifest. The provider's fragment
`version` and a projection's `revision` describe their own separate contracts.

Membership is explicit and lives in the catalog's schema declaration:
`plugins: [ { use: <plugin id> } ]`. Present means active, absent means inactive.
The list follows PIM's named-entry merge rule (§8), keyed by `use`: named
entries replace their predecessors, omitted entries remain, and
`remove.plugins: [<plugin id>, ...]` removes membership. There is no `enabled`
flag. Membership without field changes is cosmetic: a new generation, no
catalog rebuild.

Configuration is attachment data, never part of the schema declaration and
never a registry entry. Initial values come with the activating schema command
(`plugin_configs: { <plugin id>: { ... } }` on `create` or `apply_schema`);
later changes go through the host contract method
`configure_plugin { catalog_id, plugin, config, reset? }` (ADMIN), which appends one
catalog fact event when configuration changes or the caller supplies `reset: true`.
Both validate the effective configuration (deployment
defaults overlaid by the catalog's values) against `config_schema` before
anything is appended; an invalid effective configuration refuses with
`plugin_config_invalid` and nothing changes. The validated effective configuration is a snapshot at
activation or `configure_plugin`; changing deployment defaults affects the next
configuration command, not a running activation's services or workers.

Deactivation (the plugin leaves the list) is refused with `plugin_required`
while another active plugin requires it, and with `plugin_seam_in_use` while
the compiled schema uses one of its seams. This includes fields from retained
and newly resolved plugin fragments, link targets fixed by type metadata, and
targets in nested record members. Secrets never enter plugin configuration:
`format: password` and `writeOnly` annotations mark secrets. Credentials live
in the attachment (`credential_schema`) or a connection component that config
names by id.

One entry shape applies wherever plugin state is answered (`get_schema.plugins`,
a list, and the options listing):

```
{ plugin: <id>, interface_version?: integer, title, description, icon, category?, installed: boolean, active: boolean,
  attachment_id?: string, config?: object,          -- the validated effective configuration
  requires: [..], tools: [..],
  lifecycle: { state: "pending" | "ready" | "failed", error?: { kind, code, message, field?, projection?, start_seq?, max_pruned_seq? } },
  projections: { <kind>: { last_seq, status, parked, bootstrapping, error? } },
  problem?: { code, message, field? },
  references?: { fields, scopes, checks, plugins, shell_bindings } }
```

`get_schema.plugins` lists active and installed plugins whose metadata the caller
can read. Both it and `schema_options.plugins` include the accepted
`interface_version` for loaded manifests. The options listing also includes
`config_schema`. A listed plugin uses the title of its readable manifest.
An uninstalled active plugin uses its catalog attachment's stored title.
The catalog's committed declaration and fields remain readable
with catalog READ. An explicit `plugin_context` request also requires registry
access to the requested plugin. For a missing or incompatible active plugin,
references identify affected catalog fields, filter sets, readiness checks,
dependent plugins and any affected or unavailable catalog app binding. Schema
admission retains installed seam ownership in the compiled schema so the
catalog can explain those references after an uninstall. A missing required
configuration setting identifies its field.

Plugins declare deployment defaults through `kickside.settings:definition`
entries in their `settings` namespace; deployment admins edit those values on
the Settings page. Defaults supply configuration values only.

The host contract method `plugin_context { catalog_id, plugin }` (READ) answers
`{ attachment_id, config, lifecycle, projections, retention: { event_days } }` for an active plugin and
refuses `errors.NOT_FOUND / plugin_inactive` otherwise. This is the only
admission a plugin service needs: no plugin parses `get_schema`, searches
components, reads private attachment context or validates configuration again.
Services and projection workers receive the same effective configuration. The context answers PIM’s catalog event-retention window from `catalog_event_retention_days`, independently of plugin configuration.
A service fails closed when attributes required by its operation are absent. Stored configuration is checked against the current declaration before service admission, without merging deployment defaults again.

**Plugin fields.** A plugin with a `schema` source contributes aspects and
vocabularies to every catalog that names it. PIM owns schema resolution through its plugin extension: when a request names a plugin entry, the write path
resolves the plugin's schema **as the caller** - the template as it stands,
or the provider binding's answer to `resolve({ catalog_id, plugin, config, current })` where `config` is the effective config and `current` the
copy the catalog holds - and stores the answer on the membership entry as
`schema: { fragment, version?, digest }`. The fragment compiles with the
catalog's own aspects: its attributes keep their ids by code across
resolutions, carry `plugin` in `get_schema.attributes`, index like any other
attribute (layout columns, rebuild) and are adopted by families like any
other aspect. An aspect namespace or vocabulary code has one owner in a
catalog. The compiler records its first owner, either the catalog or a plugin
ID, across generations, including after removal. Only that owner can declare
the name again. Planning and applying a proposal with a different owner return
`schema_owner_changed` with `kind` (`aspect` or `vocabulary`), `name`,
`previous_owner` and `proposed_owner`. The literal `catalog` identifies
catalog-owned names. The compiler also rejects duplicate declarations by name
and fragment attributes carrying an ID. A request can carry `schema` on an
entry only if the copy equals the one the catalog holds, so the declaration
`get_schema` answers re-applies as `unchanged`.

The copy is catalog data: the fold never calls a provider, a plugin release
or a change in the provider's own store reaches a catalog only when an ADMIN
names the entry again (`plan_schema` with the entry shows the diff,
`unchanged` when the source still agrees), and a provider failure fails the
plan and leaves the catalog on its copy. Export carries the copy; import
strips it and resolves again on the target, so a catalog never depends on a
plugin's store it cannot reach. `remove.plugins` drops the fields with the
entry (semantic when they hold values; families listing the aspect change in
the same request).

A provider lets a plugin own its field declarations wherever it keeps them -
a settings web component writing the plugin's own table, a connection's
remote schema - while PIM sees only declaration-shaped data: the "dynamic
fields" plugin is a provider plus the UI that edits its store and then names
the entry again on the catalogs it serves.

### 3.3 Link kinds — contract `kickside.pim:link_target`

A plugin that owns entities products point at (locations, suppliers,
brands, price lists) binds PIM's link-target contract:

```yaml
- name: location_target
  kind: contract.binding
  contracts:
    - contract: kickside.pim:link_target
      methods: { resolve: inventory.pim:resolve_locations, describe: inventory.pim:describe_locations }
```

Its `describe().link_kinds` lists `{ kind = "inventory.location", title = "Location", binding = "inventory.pim:location_target" }`.
The binding belongs to the namespace of the plugin binding. PIM reserves
`asset` for catalog product media and `component` for Kickside component links.

`resolve({ catalog_id, ids })` runs as the caller and returns `{ ids }`, the
ids that exist and are visible to it; `describe({ catalog_id, ids })` returns
`{ targets: { [id] = { label, data? } } }` and is embedded into release
snapshots as `links["kind:id"]`, so a release reads without the owner (0.7).
Link ids are visible to every catalog reader; live labels and details come
through the owner, and labels embedded in a release are catalog-readable by
design. An attribute links with the built-in type `kickside.pim.types:link`
(form ref, index none or key) and `config: { target: inventory.location }`;
compilation requires the declaring plugin to be active. Product and term
references have their own types. A referenced kind that two admitted plugins
claim returns `plugin_seam_conflict`. Payload fields on a link are a `record` with
one `ref` member.

- Values live in the document: links are atomic with the product, versioned,
  in history, exports and release snapshots; key-indexed link attributes
  filter through the item table and `list_links` finds the products that
  point at one target.
- Prepare resolves targets once per command per kind, as the caller: the
  first value of a kind collects every id of that kind the command's items
  set. An id the binding omits → item `invalid` (finding code
  `invalid_reference`); a binding error or timeout → command `unavailable`
  (retryable, code `contract_unavailable`), nothing applied.
- `invalid_reference` is the one finding code for a referent the catalog does
  not hold: an unresolved link id, an unknown parent, product or term. The
  sink (§12) answers an item that failed only on such findings as
  `dependency_missing`, retriable at item scope, so deliveries out of order
  retry instead of poisoning; a retired term is plain `invalid`.
- Release asks each kind's owner to describe the ids a snapshot carries; an
  id the owner no longer knows is left out of `links`; an owner that fails
  fails the release command.
- A target deleted later degrades: the ref stays, restore keeps it, the
  owner's UI shows it as unavailable, and the owner clears or re-points links
  through `apply` as a source, finding them with `list_links` (§7).

### 3.4 Checks — `kickside.pim.check`

```yaml
meta: { type: kickside.pim.check, comment: Net weight within the carrier's limit }
```

Pure: `{ config, view, product: { product_id, sku, family, level } }` →
`{ findings }`, where `view` holds the attributes the family's check entry
`reads`, by code and context. Families list checks
(`{ check, reads, cost, config, enforce }`). The writing command records
interactive findings grouped by check ID and schema generation. Deferred
checks read the item's lineage at the catalog head and append an internal
`product.checked` event for the evaluated product version and generation.
The writer rejects stale results at append, and the fold applies the event
only when the product version and schema generation match. Replay reads
findings from events and PIM rows, so installed plugins do not affect it.

A failed call yields `check_unavailable`. Each invocation has 250 ms to
return. PIM cancels an overdue call and rejects a findings list whose JSON
representation exceeds 8 KiB.

`enforce: write` turns the check's findings into item rejections. Compile
accepts it only for `cost: interactive` checks whose `reads` are owned at
one level, so the check runs on that level's products and a model edit never
evaluates its descendants at the head. Enforced checks run in prepare, as the
caller, over the product as the item would leave it and before the command's
state changes; `check_unavailable` rejects. The published
`kickside.pim:family_check` input includes optional `previous_status` and
`proposed_status`. A write-enforced check receives the candidate's status even
when it stays the same. A creation omits `previous_status`. Readiness and
release checks omit both fields. Write enforcement runs at `apply`, `propose`
(which validates the edits as the proposer before recording the submission) and
at `decide`. `restore` and catalog import are exempt: they bring back values
that were accepted when they were written.

### 3.5 Scopes — `kickside.pim:scope`

Operational data such as stock stays in a plugin's own store. The plugin
declares a scope binding and describes its filters and required catalog
access in `describe().scopes`:

```yaml
scopes:
  - id: inventory.pim:stock
    title: Stock by location
    access: read
    filters:
      location: { type: text, ops: [eq, in] }
      available: { type: integer, ops: [gt, gte, eq] }
```

The catalog activates the plugin and adopts the scope ID in its schema.
A query supplies it as `scopes: [{ id: "inventory.pim:stock", where:
{ available: { gt: 0 }, location: { eq: "WH1" } } }]`. PIM checks the
caller's independent `read`, `write`, or `admin` grant and validates the
filter names, operators and value types. An empty `where` asks the binding
for its unfiltered membership.

The binding's `match` method receives `{catalog_id, stamp: {as_of,
generation}, params, after?, limit}` and returns `{ids, after?}`. It reads
its own data for the catalog, combines the requested filters with AND, and
returns at most `limit` distinct product IDs per page. The limit is at most
200. Each continuation uses the same catalog stamp and parameters. The
binding omits `after` on the last page.

PIM intersects all scope matches with its own catalog query before applying
the product sort and continuation. More than 5,000 candidates from any
scope returns `INVALID` with `scope_too_broad`. Missing catalog access
returns `PERMISSION_DENIED` with `scope_access_denied`. Plugin errors keep
their native kind and detail code. If PIM's applied sequence or schema
generation changes during matching, the query returns retryable
`UNAVAILABLE` with `scope_snapshot_changed`. Plugin values reach the UI
through the plugin's own API (§3.7).

### 3.6 Feeds and writes

Plugins read PIM through the contract and the pullable sources (§12) and
write through `apply` or the sink as a registered source. A plugin read
model uses a declared `input: state` projection: the platform invokes the plugin
worker, which consumes `plugin_feed` with a host-issued opaque token (§3.11).
Ports only wake consumption.

A plugin publishes its own events on the catalog thread, so an automation on
a catalog picks a plugin event the same way it picks a catalog event. The
plugin declares its event types (`kickside.core.threads.event`) with
`meta.output_kind` naming a sibling kind it owns: a `contract.binding` whose
`meta.class` holds the catalog thread class `pim.catalog` and whose
`meta.events.output` lists the events as `system_only`. Core admits such an
event on a catalog thread from a producer holding `threads.output.publish`
on the event type; the plugin grants that to its own command functions
through a `service_only` policy. The plugin's ports bind
`kickside.pim.binding:catalog`, so their picker lists catalogs. A table-first
plugin publishes after its transaction commits and converges through its own
rows: each row that produces events carries a publication stamp, each event
carries the row id as its external identity, every command publishes the
unstamped rows before it answers, and the threads writer answers the stored
event for a repeated identity instead of a second one. PIM's own binding
declares no plugin event; the catalog projection folds only its own types.

### 3.7 UI extensions

UI extension declarations and browser widgets belong to the separate shell modules. The core exposes plugin schema options, caller-scoped catalog access and the backend extension contracts; it bundles no UI implementation or shared UI dependency.

### 3.8 Not extension points

- **Transaction or fold hooks.** In a command a hook writes state a lost
  append contradicts; in the projection a plugin fault blocks catch-up and
  delays every command. Changes to plugin projection code can leave read models
  stale, and plugins installed later need a way to backfill. Plugins use feeds
  (3.6) or independent declared cursors (3.11).
- **Plugin command handlers.** Plugins write as sources through `apply`.
- **Plugin key/order functions, SQL-returning scopes, read-enrichment hooks
  on `get`, purge participants, global plugin columns, DDL on registry
  reload.**

### 3.9 Plugin lifecycle per catalog

A plugin joins a catalog through the explicit schema membership in §3.2;
its aspects, sources, scopes and channels remain catalog data. No catalog is
configured by writing registry entries.

- The host owns the attachment: only a PIM-held successful creation record proves
  it may adopt an existing deterministic ID; kind, title, parent and caller-provided
  private context provide no provenance. A catalog creation uses the same rule.
  Component registration, context updates and deletion use public operations.
  It creates one attachment component per catalog
  and plugin at activation (identity derived from catalog, plugin and activation
  generation), stores the configuration in it, and removes it at deactivation
  through the platform deletion lifecycle. A plugin never creates, locates or
  deletes its attachment and never computes its identity. Deletion completion
  is the platform's lifecycle state; the host does not poll it.
- Convergence runs outside the host projection: the schema fold records the
  desired plugin state in the same transaction and enrolls a host lifecycle job
  (platform Jobs, leased, idempotent, resumable). The host projection acknowledges
  its batch independently of plugin outcomes. The job creates and removes
  attachments, calls `attached` before projection registration, and records
  lifecycle progress per plugin. A plugin whose declaration is invalid or missing is left as it is
  (nothing is torn down on an invalid declaration) and reported `failed` with
  its `problem`; every other plugin and the host continue. Convergence validates
  stored configuration against the installed description before applying it.
- Catalog deletion tears down every attachment through the same lifecycle.
- Plugin teardown (`deletable` binding of the attachment) deletes the plugin's
  rows in bounded primary-key pages and answers the platform's native
  continuation while rows remain; the attachment association is removed last.
  Deactivation stops the projections and calls `detached` before Component
  deletion. If the plugin is unavailable or the attachment's deletion binding
  is missing, cleanup stays pending with `plugin_cleanup_unavailable`. Reconcile
  can continue after the package is restored.

The attachment is owned by the catalog (`owner` meta = `catalog_id`). Its
credentials (`credential_schema`) are stripped on export; its execution
identity is set by the catalog ADMIN through the platform's identity path.

The lifecycle job bounds projection discovery by platform pages, retains only the current discovery cursor in pending intent and drains it on completion. Declared kinds use exact cursor lookups so unrelated projections cannot hide configuration resets.


Reactivation carries earlier attachment deletion obligations forward until the
public Component delete operation accepts them. A new attachment resets every
projection even when configuration and revision are unchanged. Retryable lifecycle
failures stay pending and reach Jobs as native errors; deterministic plugin
failures isolate. The job records the converged description digest and the
check revisions. Catalog commands compare that digest and demand the existing
job slot when it changes. Reads report `stale` without changing the intent or
the slot. A bootloader queues a bounded keyset sweep with the same comparison.
Projection changes append a rebuild fact through `plugins_batch`; check revision
changes request a check rescan, preserving projection cursors when only the
checks changed.

### 3.10 Where plugin data lives

| Data | Home | Why |
|---|---|---|
| Descriptive, releasable, reviewed (dimensions, materials, HS code) | adopted aspect values, written by users or the plugin as a source | versioned, readiness, releases, proposals |
| Pointers to plugin entities (supplier, location, brand) | link attributes | atomic, filterable, in snapshots |
| Operational, high-churn (stock, live prices, reservations) | plugin tables + scope + panel | no product versions per change |
| Derived from products (search index, feeds, counters) | plugin read model from the products feed | rebuildable from state |

### 3.11 Declared plugin projections

A plugin declaration carries projections in this shape:

```
projections:
  - kind: <id unique in the plugin>
    input: state | events
    worker_ref: func://<plugin function>
    events: [<host event kind>, ...]     # input: events only
    revision: <integer, default 1>
```

The host registers each declared projection of an active plugin on the catalog's
thread with the platform projection mechanism, removes it at deactivation, and
re-registers with a reset when the effective configuration or `revision` differs
from what the cursor was registered with.

A registration never replays history from sequence zero. Every (re)registration
is caused by a catalog event (activation, `configure_plugin`, or a host-appended
`plugin.rebuild` fact when only `revision` changed) and starts at that event:
`start_seq` is the causing event's sequence. History before it is not delivered:
it may already be pruned. Unchanged configuration and revision preserve the cursor.
If a required registration starts in pruned history, lifecycle reports
`plugin_projection_history_pruned`. An administrator can submit the current
configuration with `reset: true` to start at a fresh fact. State workers rebuild
from current records. Event workers receive facts from the reset point forward.

- `input: state` is the way a plugin builds a read model of the catalog's records.
  The platform invokes the plugin's `worker_ref` itself as the registered worker,
  with ordinary callback authority. Each invocation calls the host contract
  `plugin_feed { catalog_id, plugin, kind, token? }` (READ, contract only; no HTTP
  route or agent tool) with the opaque token kept in its projection body. The host
  validates catalog READ and active plugin membership and answers
  `{ attachment_id, config, bootstrap, gap?, changes, token, done }`: one bounded page
  of its durable state feed (the one `list_changes` answers), with upserts carrying
  the record and deletes for trashed and purged records. An absent token starts
  from the beginning with `bootstrap: true`. When tombstone pruning expires a
  token, the first replacement page starts from the beginning with both
  `bootstrap: true` and `gap: { floor }`, where `floor` is the tombstone floor
  sequence. The worker clears its replica for the catalog before applying the
  replacement changes and commits the reset, changes, and replacement token
  together. Ordinary bootstrap pages and continuations using the replacement
  token omit `gap` unless a later expiry starts another replacement.
  The host owns the token format, paging and bootstrap bookkeeping. The worker
  maps `changes` to its own store, stores the returned token in the body and
  reports progress. It acknowledges the triggering range only when `done` is
  true and its writes commit. `done` requires the host materialization to reach
  the catalog thread head sampled before reading the page, with no rebuild or
  remaining page. The native catalog cursor covers filtered plugin-owned facts
  that do not update the PIM read model.
  The worker does no paging logic, event decoding, attachment or configuration
  lookup and never interprets the token. `bootstrap` stays true until the feed
  reaches the registration position after a (re)registration; per-kind
  `bootstrapping` reads the host-issued token. The feed reports every record
  whose readable document changed, including descendants whose inherited or
  rolled-up values changed.
- `input: events` delivers declared host event kinds directly to `worker_ref`
  from the registration point in bounded native platform batches. The worker
  obtains attachment and configuration context from `plugin_context`. It is for
  reactions to facts (a record was purged), not for building a model of state.
- A deterministic worker error parks that projection only. The host and other
  plugins continue while Core manages transient worker failures. `projections[kind]` shows `last_seq`, `parked`, `bootstrapping`, `error`.
  A stopped or invalid cursor reports `parked`. A missing or superseded
  registration leaves the other cursors' status visible.
  Exact-id callback policies admit the platform process group; direct member
  calls to plugin workers are refused. The host has no nested worker adapter.

State feed upserts include the referenced terms' current labels alongside the
record's resolved values. A change to a referenced term's labels enrolls the
existing bounded catalog rebuild, so state consumers receive refreshed records
without scanning the catalog themselves. The state adapter acknowledges a range
only after any catalog rebuild affecting that range completes.

Registration sets the native cursor immediately before the causing event, so
activation alone delivers that event and bootstraps an otherwise idle catalog.

Known platform gap: the resolved owner scope refuses a nested plugin-worker
call, while published Core rejects a configured security frame on any projection
worker; producer metadata alone does not attach a policy to that frame.


Each worker is a `function.lua` with `meta.type: projection.worker`,
`method: run`, and no configured security frame. PIM validates the projection declaration shape and reports malformed declarations
as `INVALID / plugin_projection_invalid`. Threads validates the worker binding
during registration. A refused worker leaves the plugin lifecycle `failed`
with the Threads error.

The host uses a projection key scoped to the plugin; Core stores the catalog
execution identity on the cursor and wakes it after committed appends. The
host's platform callback receives `thread_id`, `cursor`, `projection`, events
and `range` and returns `{ body, last_seq }` only after committed worker writes
and bounded feed progress permit acknowledgement. It releases every DB handle;
writes are idempotent by thread and sequence or stable domain keys. Core
advances the event position, including filtered events, and owns event replay;
the host owns the state-feed cursor. Reading a historical schema generation
never requires its former plugin cursors to exist; its declaration retains
its membership and resolved schema copies.

A plugin cursor is not a fold hook (3.8): it has its own cursor, uses the
catalog execution identity stored by Core, and writes only its own read model
and KB behind its attachment. A worker never modifies products directly;
writeback uses the host `apply` contract as a registered source. Search and
Ask revalidate hits through the catalog contract under the caller, including
catalog ACL, scopes, fields and visibility, before returning evidence.
Plugin entries, attachment bindings with deletable, configuration schemas,
events with sibling `meta.output_kind`, ports, exact module access policies,
service-only producers, identity grants and UI slots are declarations.

### UI placements

`get_schema.plugins[].placements` returns the placements of each active,
admitted plugin. A placement supplies `slot` (`panel`, `editor`, `link`, `column`,
or `action`), a registered web component `tag`, a `title` and catalog `access`
(`read`, `write`, or `admin`). Use `order` for sorting, `target` for the surface,
`type_ref` to match an editor, `kind` to match a link, and `aspects` to match columns
to schema aspects. Consumers render eligible placements in their own views.

### 3.12 Declared plugin tools

A `kickside.pim.plugin` registry declaration may carry `meta.tools`, a list of registry ids. Plugin declaration validation resolves every id and requires `meta.type: tool`; missing ids, non-tool entries and malformed lists refuse with native `errors.INVALID`, `details.code = "plugin_tool_invalid"`. Both `schema_options.plugins[]` and `get_schema.plugins[]` carry the declared `tools` list alongside the other declaration fields.

`kickside.pim.traits:pim_readonly` declares `build_func_id: kickside.pim.binding:trait_build_reads` and `kickside.pim.traits:pim_trait` declares `build_func_id: kickside.pim.binding:trait_build`; each trait names its own entry, so the role comes from the declaration. The platform invokes the build function once at compilation with `(prompt, merged_context)` and merges its `{ tools, prompt?, context? }` contribution into the trait. When context names `catalog_id`, the function reads the catalog as the caller and contributes tools only for plugins active there. A caller without catalog READ receives no contribution. Without a context catalog, it contributes tools from every valid installed declaration. Readonly includes only tools whose `mcp.required_scopes` is exactly `[state.read]`; working includes all declared plugin tools. `pim_admin` contributes none and its prompt says it pairs with the working trait. Working plus administration compiles each core tool exactly once.

Each tool maps to one exact contract method under the calling actor and scope. Its generic handler copies call arguments, uses trait context only for an omitted catalog id accepted by the method, calls the module client and adds `success = true`. Call arguments win, including invalid values that the contract must refuse. The contract owns validation, access and activation; an inactive catalog refuses with a native `errors.NOT_FOUND` whose `details.code` is `plugin_inactive`. Handlers do not repeat activation checks. Catalog access boundaries preserve the received error kind and source code; dependency denials without a code remain native dependency errors. Trait context reaches tools through `ctx.get`.

Every tool declares a title, a unique PascalCase product alias, a model-facing description of its action, access and result, exact contract input schema, output schema and `mcp.required_scopes`: `state.read` for reads, `state.write` for state changes. Every named input property, including nested filter nodes and value coordinates, carries an actionable description of at most 200 characters. Product references accept `{id}` or `{sku}` with id precedence; inventory locations accept `{id}` or `{code}` with non-empty id precedence. Context maps use dimension names and members declared by `PIMSchemaGet`, and write coordinates supply every dimension in the attribute scope. Proposal inputs expose only existing-product value and status edits. Apply versions are integers or the explicit string `any`; proposal versions are captured at creation, and releases require an integer version. Product and location references name at least one supported identity, stock reads supply a product or product-id list, and reservation lookups supply a key or reservation id. Request structure and top-level enums validate before planning: malformed envelopes return native `INVALID` with `details.code = invalid_request` without appending. Batch-item values judged by the pipeline remain open in schemas and produce their own outcomes, including malformed versions, unknown statuses and missing release versions. Unknown read status filters remain request errors. Search returns hits; ask may additionally return an answer when authorized passages exist. Release and withdrawal channel lists use declared channel codes; omission selects every channel and an empty list selects none. Non-string channel entries produce per-item `invalid_channel` findings; unknown string codes produce `unknown_channel`. Both leave that item unchanged and preserve the other items' outcomes. Registry conformance tests compare contract and tool input schemas in full, including descriptions, check nested description presence and length, compare answer schemas with the tool success field, enforce method coverage or a reasoned exclusion, and require each module's exact `tool_access` policy to equal its declared tools, traits and trait build functions. Trait discovery and build invocation require tool access independently of module membership. Plugins ship their own exact tool policies and no traits. Product-owned catalog rebuild maintenance belongs to pim_admin; provider seams stay outside traits.

The shared declaration grammar in `contract-sources/declaration.json` describes sections,
nested required fields and coordinates for create, plan and apply. Channels use
`id`; aspects use `namespace`, attributes use local `code` (or an existing `id`
for renaming), and dimensions use `name` and `members`. Generated contract/tool
schemas and the runtime merge shape use that grammar. Compilation remains
authoritative for types, configuration, policy and compatibility. Contract
answers preserve declared JSON object identity, including empty maps; arrays
and pipeline-owned open JSON values retain their existing shape.

Inventory contributes reads `list_locations`, `get_stock`, `get_reservation`, `list_reservations` and writes `receive`, `adjust`, `reserve`, `commit`, `release` through `kickside.pim.inventory:inventory`. `upsert_location` remains administration; `sweep` remains maintenance. Knowledge contributes the existing `search` tool and `ask`, both reads through `kickside.pim.knowledge:knowledge`; `status` stays outside. Core exposes `configure_plugin` as `PIMConfigurePlugin` and `rebuild` as `PIMRebuild` in `pim_admin`, retaining catalog ADMIN checks. `schema_provider.resolve`, `link_target.resolve`/`describe`, `plugin_context` and `plugin_feed` remain contract-only provider or worker seams.

The platform MCP server expands only static trait `tools`; dynamic plugin contributions require upstream MCP support. Modules do not duplicate plugin tools into static traits.


### 3.13 Plugin obligations

A plugin's services admit a call with `plugin_context` and the host's access
rules, authorize every referenced record on the catalog the host resolves it
to (a record that belongs to another catalog than the one the call names is
refused), keep bounded, drained cleanup for every table (rows of removed or
published things do not accumulate on a living catalog), answer native errors
with kind and `details.code` through every boundary including HTTP, and ship
exact-id policies. A plugin ships no Block that duplicates a tool.


## 4. Families, hierarchy, vocabularies

```yaml
code: footwear
aspects:
- core
- marketing
- shipping
requirements:
- id: web
  context:
    locale: all
  require:
  - core.name
  - core.gtin
- id: regional_de
  context:
    locale: de
  require:
  - core.gtin
  - shipping.weight
  authored:
  - marketing.description
variation:
- axes:
  - core.color
  own:
  - core.materials
- axes:
  - core.size
  own:
  - core.gtin
  - shipping.weight
checks:
- check: app:weight_check
  reads:
  - shipping.weight
  config:
    max: '12'
```

- One family per product, fixed for life; descendants share the root's.
- Each attribute is owned by exactly one level (default 0). Values are
  written only at the owning level; no overrides.
- **Items** are leaves. Only items have readiness, releases and publications.
- Axes: key-indexable, scope `()`, cardinality one, always provided;
  `(parent, axis_key)` is unique.
- `unique` attributes: scope `()`, cardinality one, unique catalog-wide by
  key. SKU is unique catalog-wide among live products.
- A hierarchy can be two levels deep and each root can have up to 2,000 live
  descendants. Items move between parents of the same family. Products with
  live descendants cannot move or be deleted.
- **Vocabularies** hold terms (labels, parent, data, retired) changed by
  `apply` term items; codes unique per vocabulary; no cycles; a term in use
  cannot be retired. `term.merge` (§6) re-points values.
  Term-reference attributes and record members resolve their vocabulary
  against the effective catalog schema, including plugin contributions.
  Planning and applying a schema reject making a vocabulary flat while any
  stored term in it has a parent, including retired terms.

## 5. Persistence

### 5.1 Thread

The catalog thread carries schema, product, term, release and withdrawal
events. `meta.retention: { event_days: <requirement
catalog_event_retention_days, default 90> }`.

### 5.2 Events

All bodies carry `actor`, `source`, `origin?` (canonical `{ type, id }`), `provenance?` (reported detail; never
used for authorization).

| Type | Subject | Body |
|---|---|---|
| `pim.schema.applied` | `schema` | generation, declaration, digest, class, plan; activating `plugin_configs` carried outside the declaration |
| Plugin configuration fact from `configure_plugin` | plugin | plugin id and validated configuration change |
| `plugin.rebuild` catalog fact | plugin | plugin id and changed projection revision |
| `pim.product.created` | `p:<id>` | sku, family, parent, level, axis values, patch, generation |
| `pim.product.changed` | `p:<id>` | patch, generation, status?, previous_status? (with status), axis_key?, source_seq? |
| `pim.product.moved` | `p:<id>` | parent, axis_key, source_seq? |
| `pim.product.deleted` | `p:<id>` | source_seq? |
| `pim.product.restored` | `p:<id>` | current axis_key, source_seq? |
| `pim.product.purged` | `p:<id>` | — |
| `pim.term.changed` | `t:<vocabulary>:<code>` | labels, parent, data, retired |
| `pim.product.released` | `r:<id>` | release_id, product_id, version, generation, snapshot, hash, channels |
| `pim.product.withdrawn` | `r:<id>` | product_id, channels |
| `pim.proposal.submitted` | `proposals` | proposal_id, generation, base product versions, proposed items, source?, origin?, provenance? |
| `pim.proposal.decided` | `proposals` | proposal_id, decision, resulting status, apply result for an acceptance attempt |

A patch is `[{a, c, before?, v | clear | unset, s?}]`. Creation and
change events carry the schema `generation` used to encode these steps, even
when the patch is empty. Consumers can pass that value to `get_schema` to
resolve attribute IDs and context keys while the generation is retained.
A product's version counts its product events and equals Core's
`subject_version` of `p:<id>`.
Apply product events carry the command's source and any supplied provenance.
PIM measures the complete encoded event after adding attribution and any receipt.
The row budget is 4,194,304 bytes, including the Threads event type, role, content
type, subject and external identity. Product events carrying checks have a
2,457,600-byte body budget, internal check stamps 983,040 bytes and submitted
proposals 1,638,400 bytes. The release snapshot budget is 524,288 bytes.
An oversized batch returns INVALID with `event_too_large` before reserving its
key or appending any event. Schema preview, apply and catalog creation budget
six times the canonical declaration and compiled snapshot, plus the other
fields and envelope space. An oversized schema returns `schema_too_large`.

Idempotency: successful commands, including successful no-ops, record receipts
in `kickside_pim_receipt`. Effectful commands carry the request hash and outcome
on their first fact. A release that creates jobs carries them on its final fact,
so the fold stores the job IDs in the receipt after all jobs are created.
The fold persists receipts atomically with projection coverage.
Successful no-ops append no event: PIM records their result only in
its receipt store, under the catalog lock with a recheck of the materialized
catalog position and winning receipt. A moved catalog position rebuilds the
attempt. The covered thread position can be ahead of the materialized catalog
when Core advances past events that PIM does not consume. The thread position
guards appends and is stored as the result position for no-op receipts.

The catalog and authenticated actor scope each namespace and key. The actor
participates in the event deduplication marker and request hash. Replay requires
current catalog access. Before looking up a sourced command's receipt, PIM
catches up to the sampled head and checks current permission to act as the source.
A committed command waits for projection coverage through its last event. A
replay of a stored receipt waits through the receipt's last event, or through
its saved thread position for a no-op, and returns the original outcome. A
different request under the same scoped key returns `CONFLICT / idempotency_conflict`.
Receipts expire after the catalog event-retention window (currently the catalog
binding's 90 days); retention removes at most the shared bounded page budget. No-op responses retain an absent domain `seq` and report the
covering `as_of`. Failed atomic commands create no receipt. Concurrent deliveries
replay the winner before returning a Core identity conflict. The UI and plugins
send one frozen key and body for each command. Apply binds its key to the
source, origin, reported provenance and approval item as well as the edits.

### 5.3 Fixed tables (migration 01, both dialects)

Prefix `kickside_pim_`; every key leads with `catalog_id`.

| Table | Key | Content |
|---|---|---|
| `catalog` | catalog_id | plugin_state (current intent and draining removals), retention_after (trash/archive keysets and row-class rotation), generation, compiled, digest, layout_digest, item_table, applied_seq, rebuild_after, rebuild_seq, rebuild_job, rebuild_storage, pending_columns, product_count, item_count, trashed_count, tombstone_floor_seq |
| `generation` | catalog_id, generation | declaration, digest, class, actor, applied_seq |
| `term` | catalog_id, vocabulary, code | parent, labels, data, retired, retired_at, updated_seq |
| `product` | catalog_id, product_id | sku, family, parent_id, root_id, level, is_item, axis_key, version, status, state (`live`/`trashed`/`purged`), state_at (time of the last state change), document, source_seq, release_id, created_seq, updated_seq |
| `change` | catalog_id, seq, n | subject, kind, attribute_id, ctx, before, after, actor, source, origin, at |
| `ref` | catalog_id, product_id, attribute_id, ctx, path | kind, target |
| `unique_value` | catalog_id, attribute_id, value_key | product_id |
| `attribute_usage` | catalog_id, attribute_id | products |
| `release` | catalog_id, release_id | product_id, version, generation, snapshot, hash, channels, seq |
| `publication` | catalog_id, channel, product_id | release_id, state, seq |
| `publication_floor` | catalog_id, channel | greatest expired withdrawal key (seq, product_id) |
| `proposal` | catalog_id, proposal_id | items, base, source, origin, status, result, created_by, decided_by |
| `job` | catalog_id, job_id | job_type, key, identity (captured row), status, error, created_at |

Indexes: `product(catalog_id, sku) WHERE state = 'live'`, `product(catalog_id,
parent_id, axis_key) WHERE state = 'live'`, `product(catalog_id,
updated_seq, product_id)`, `product(catalog_id, root_id)`,
`change(catalog_id, subject, seq)`, `change(catalog_id, at)`, `ref(catalog_id, kind, target)`,
`publication(catalog_id, channel, seq)`.

### 5.4 Generated tables (compiler)

Deterministic identifiers `pim_<catalog token>_g<n>_…` (≤ 63 bytes), columns
named by stable attribute ids:

- **Item table**: one row per live item — `product_id`, `root_id`,
  `family`, `status`, `version`, a typed column per indexed `(attribute,
  context)` holding the resolved value, `r_<set digest>` per requirement set,
  `findings` JSON.
- **Set table** `(product_id, col, value_key)` for indexed list/set
  attributes.
- **Search**: PostgreSQL `tsvector` + GIN; SQLite FTS5.
- Unique attributes get a unique index as a backstop.

Item tables derive entirely from `product` + schema and can always be
rebuilt. Indexed columns ≤ 400 per catalog.

### 5.5 Projection

A content-thread projection (`func://`, prefetch events) folds each batch in
one transaction with `catalog.applied_seq`; events at or below it are
skipped, so a redelivered batch is a no-op. Per event it updates `product`,
`ref`, `unique_value`, `attribute_usage`, `change`, counters, item rows (the
item, or every item under a changed model), terms, releases and
publications, and schedules jobs with `jobs.enqueue_tx`. Every product row
whose resolved view changes gets `updated_seq` = the event seq. A model edit
stamps each recomputed descendant, so the `list_changes` feed reports inherited
changes.

The fold reads consecutive product edits together and writes independent leaf
creations and edits in batches. Operations that change hierarchy, state or
indexed identity keys still persist in event order within the transaction.

The fold has a 20,000-row budget. Item recomputation and schema fan-out both
consume it. Removed attribute references, unique claims, usage rows and
vocabulary terms are deleted in bounded pages; channel
withdrawals consume one row each. A schema event keeps its checkpoint before
the event until every page finishes. `schema_work(catalog_id, seq)` records
that phase with each partial commit; snapshot reads and export answer native
`UNAVAILABLE` with `details.code = schema_applying` until the final schema,
history and checkpoint commit clears it. Redelivery resumes from the remaining
rows. Ordinary product events stop after the event that reaches the budget.
Catch-up keeps read-your-writes by waiting for the seq. Schema folds record
plugin desired state and enroll the host lifecycle job in the fold transaction
(§3.9). The configuration fact from `configure_plugin` updates desired state
and enrolls the same job in its fold transaction. Plugin convergence never
gates the catalog checkpoint or acknowledgement. After commit the worker
publishes public meta (`component.set_meta`).

Lock order, everywhere: catalog row → product rows in `product_id` order →
generated tables. Commands take no table locks; they serialize on the thread
head.

### 5.6 Change history

`origin` is Core's canonical `{ type, id }` provenance (`kickside.core.provenance:source_ref`), `provenance` carries reported detail beside it (model, confidence, evidence), and `approval_item_id` names the accepted proposal. Each is optional. The history row's provenance envelope includes whichever fields the command supplied.

`change` is the catalog's history and audit trail; it outlives event
retention and `list_history` reads only it. Rows are keyed `(seq, n)` with
`subject` (`p:<id>`, `t:<vocabulary>:<code>`, `schema`), `kind`, attribute,
context, before, after, actor, source, origin and `at` (the command time,
stamped into every event body by the writer).

- Lifecycle, schema, term and release rows (`created`, `status`, `moved`,
  `deleted`, `restored`, `purged`, `schema`, `term`, `released`,
  `withdrawn`) are always written.
- Value rows (`set`, `clear`, `unset`, one per patch step) are written when
  the event body carries `audit: true`. Command prepare decides it: the
  catalog policy over the `audit` setting, then the source's `audit` switch.
  The fold reads nothing outside the log, so a cold settings cache never
  stalls catch-up, and a policy change applies from the next command.
- Rows are written exactly once, when the event is folded (redelivered
  batches are skipped by `applied_seq`); rebuilds never touch them. Rows per
  event are bounded by the command limits (§16).
- `list_history` pages newest first per product or per catalog with a `(seq, n)`
  cursor. Product IDs can address retained history after the product tombstone
  expires. SKU lookup requires a current SKU holder. Retention comes from §5.9.

### 5.7 Trash

`delete` moves a product to `trashed` (SKU, unique values and axis slot are
released; item and ref rows removed, so trashed products block no term
retirement; publications withdrawn). Schema removals rewrite trashed
documents like live ones. `restore` within the trash window validates the
product at the head like a write: family exists, parent live, SKU, unique
values and axis slot free, references valid; otherwise `conflict` or
`invalid` with the clashing keys. Every stored coordinate and value is validated
against the current form, context, index and family ownership before append;
incompatible representations remain trashed. After the
trash window (§5.9) the retention owner (`kickside.pim.jobs:owner`,
running as a `system:` actor) appends `pim.product.purged`, an output
declared `system_only: true`; the fold drops the document and refs and keeps a
tombstone row (`product_id`, `sku`, `state = purged`, `state_at`, `updated_seq`) so feeds
report the delete to consumers that come later. Tombstones older than
`tombstone_days` are removed by the retention owner, which advances
`catalog.tombstone_floor_seq`. The changes continuation carries the observed
floor. A floor newer than both that observation and the nonzero cursor position
causes a gap, and the consumer resyncs from cursor zero.

### 5.8 Jobs and retention

| Job | Kind | Work |
|---|---|---|
| `rebuild` | slot per catalog | recompute rows after a semantic schema change (§8) |
| `release_model` | one-shot | release commands over a model's items |
| `term_merge` | one-shot, key `(vocabulary, from, into)` | rewrite values of a merged term |
| `import` | one-shot per file | import batches with frozen idempotency keys |
| host plugin lifecycle | leased, idempotent, resumable per catalog | converge stored desired plugin state, attachments, projections and per-plugin lifecycle (§3.9) |

Jobs carry no identity. Jobs that append events (`release_model`,
`term_merge`, `import`) store the requesting actor's captured identity
(`execution_identity.capture()` → row) on a PIM job row; the worker resolves
it with `kickside.execution.defer` on its exact worker entry and issues
ordinary commands as that actor. `rebuild` appends nothing and runs as the
catalog identity. The host plugin lifecycle job runs as the catalog's stored
execution identity; its revision-only `plugin.rebuild` appends use the host's
producer capability. One-shot jobs use Jobs' `max_attempts` and end `dead`. The `rebuild` slot
never dies: a run that fails with a retryable error is retried by Jobs; any
other failure is parked by the worker itself (it answers Jobs' `park` with a
failed record, since Jobs classifies failures by kind, not by `retryable`),
reads stay `rebuilding: true`, and the next
`apply_schema` or the ADMIN method `rebuild` wakes it to resume from its
cursor. Failure state lives only on the Jobs row (`last_error`, read with
`jobs.get_job` through `catalog.rebuild_job`); public meta shows it as
`rebuild_error` while the rebuild is pending. `kickside.pim.jobs:owner` (`kickside.retention.owner`) purges trash past
its window, change rows and tombstones past theirs. Each invocation shares the
configured row budget (500 by default) across global creation and receipt expiry,
teardown, and active catalog retention. Teardown and active retention also share
the configured visit limit (ten by default). Both phases get a share when work
is queued in both, and they alternate when the limit is one. One catalog receives
at most 50 rows. The singleton `retention` row persists the catalog scan
position, the next phase at a one-catalog limit, pending work and the minimum future deadline;
each catalog retains its trash/archive keysets and row-class rotation. A version conflict keeps
the product and advances the scan so other rows and catalogs still progress.
`sweep_complete` marks the end of one sweep; `needs_continue` also signals work
deferred by a version conflict. Catalog failures retain their native errors
while the bounded page continues over other catalogs.

Owners return `deadline_ms`, the earliest future eligibility among retained
trash, tombstones and enabled audit history under the effective catalog policy.
A complete idle sweep still returns that deadline. Partial pages persist the
minimum with the discovery position. Each row class uses one indexed seek over
rows that are not yet eligible; retired products use the partial index on
`(catalog_id, state, state_at) WHERE state <> 'live'`. Thread activity wakes the
platform retention service; user writes and projection commits send no retention
notification. The service wakes at the deadline without another write.

The retention owner runs as `system:kickside.pim.retention`; purge events
record that actor.

Framework-only job, retention, teardown and migration callbacks have exact
invocation grants in the platform process scope, outside member runtime grants. Jobs begin as `system:kickside.jobs` and
resolve their owner's stored principal before domain work. Component deletion
runs as `system:kickside.component.retention`; retention invokes owners from its
process scope. Delegated batch and cleanup entrypoints also require framework invocation;
their bodies execute under the selected principal and retain their required
catalog or attachment access.

The dispatcher admits catalog and plugin projection calls in its framework
frame, then executes each callback under the stored principal's live scope.
The projection and post-commit entrypoints therefore require exact framework
invocation grants, with no member invocation grant. Metadata validation of a
plugin worker uses a separate read-only declaration capability.

`kickside.pim.binding:publish_meta` admits catalog readers and republishes stored
counts; The plugin lifecycle demand requires WRITE and enrolls
the host lifecycle job to converge only toward stored desired plugin state. It does not
perform convergence in the catalog projection or wait for attachment deletion.
Neither accepts caller-provided counts or plugin choices as authority.
These helpers remain callable by authorized members. Settings validators run in
the settings writer's caller frame.

Published runtime invocation denials can lack `details.code`; that platform
error remains visible rather than being reclassified by a product wrapper.

Every job reserves the command's five-second work budget inside
`input.job.deadline`, rearms before starting a batch that cannot fit, and passes
the enclosing deadline into commands and projection waits. Batch entry points
require the public command's catalog access before changing state: ADMIN for
rebuild and WRITE for model release.

### 5.9 Configuration

Deployment defaults are Kickside settings (namespace `kickside.pim`,
`kickside.settings:definition` entries in `kickside.pim.settings`, fields at
the entry's top level, value types from the closed set; edited by admins in
the settings UI):

| Key | Type | Default | Meaning |
|---|---|---|---|
| `audit` | string, `schema.enum: [fields, off]` + `validate_func` | `fields` | write `change` rows |
| `audit_days` | int, 0–106751 | 365 (0 = 365-day default) | bounded change-row retention |
| `trash_days` | int, 1–106751 | 14 | trash window before purge |
| `tombstone_days` | int, 1–106751 | 365 | tombstone retention |
| `proposal_days` | int, 1–3650 | 30 | Proposal retention (days) |
| `completed_work_days` | int, 1–3650 | 180 | Completed release work retention (days) |
| `abandoned_work_days` | int, 1–3650 | 180 | Abandoned release work retention (days) |
| `import_days` | int, 1–3650 | 180 | Completed import retention (days) |
| `pending_creation_days` | int, 1–3650 | 90 | Pending creation expiry (days) |
| `proposal_count` | int, 1–1000 | 1000 | Proposal quota |
| `proposal_bytes` | int, 1024–262144 | 262144 | Proposal size (bytes) |
| `command_deadline_ms` | int, 100–5000 | 5000 | Command execution budget (ms) |
| `maintenance_rows` | int, 20–500 | 500 | Maintenance work per callback |
| `maintenance_catalogs` | int, 1–10 | 10 | Catalog sweep slots per maintenance callback |
| `rebuild_rows` | int, 1–500 | 500 | Products per rebuild transaction |
| `job_batches` | int, 1–20 | 20 | Batches per job execution |
| `import_rows` | int, 1–200 | 200 | Rows per import batch |

Audit history is always bounded: `audit_days = 0` resolves to 365 days in both
deployment settings and catalog overrides, including previously stored zero values.
Omitting the override inherits the deployment value; an explicit zero selects 365
even when the deployment has a different finite value. Settings validation,
metadata schemas and catalog declarations enforce the same 106751-day duration
ceiling (matching Work). Trash and tombstone windows remain positive.

A catalog overrides these in its declaration (`policy`), except the installation-wide
`pending_creation_days`, `maintenance_rows` and `maintenance_catalogs`. Those
three belong to deployment settings; catalog overrides are refused. A key set
to `false` returns to its deployment default; unknown keys are refused and excludes sources from audit
(`sources: [{ id: erp, audit: false }]`, for bulk imports); an override is a
cosmetic schema change, versioned like any other, edited in the catalog
manage view (ADMIN). Settings namespaces render in the Kickside settings UI
by themselves; the catalog settings Policy section shows effective deployment
defaults and catalog overrides through shared controls. Event retention stays the deploy-time requirement
`catalog_event_retention_days`, because it is fixed in the binding's
`meta.retention`.

Maintenance shares catalog slots between teardown visits and the ordinary catalog
sweep. The sweep seeks a bounded page of catalog keys from its durable checkpoint.
A key queued for teardown consumes a slot and advances the checkpoint without
ordinary retention. One lookahead key indicates whether the sweep should continue.

## 6. Commands

HTTP request readers enforce the 4 MiB runtime body limit while reading raw
bytes, before JSON decoding or catalog authorization; body-read errors remain
native. A proposal additionally admits the effective `proposal_bytes` of full request data
and `proposal_count` retained proposals per catalog (defaults 256 KiB and 1,000). Serialized catalog admission and a catalog
foreign key fence proposal insertion against deletion.

Every catalog request, including the complete proposal and all origin, source,
provenance, release channels and schema/configuration content, is admitted before
schema validation, planning or persistence: at most 4 MiB of compact JSON,
16 nested containers (the request is depth one), and 4,096 entries per array or
object. Exceeding a budget
answers non-retryable `INVALID / request_budget_exceeded` and stores nothing.
The product document and item-count limits apply in addition.

Schema boundaries by method (tool inputs equal their contract inputs):

| Method | Request-level validation | Per-item pipeline decisions |
|---|---|---|
| `apply` | object, top-level source/mode/keys and expected schema generation, items list of objects, reference objects with id or sku, operation containers | status, expected version, source sequence, family/term codes, labels, attribute codes, contexts and authored values |
| `propose` | object, optional schema generation and idempotency, items with product references, optional integer versions and edit containers | schema and product fences at submission, status, attribute codes, contexts and authored values |
| `release` | object, top-level keys, items list of objects, product reference and channel-list structure | missing or malformed expected version and channel codes |
| `withdraw` | object, top-level keys, items list of objects, product reference and channel-list structure | channel codes |
| PIM reads, schema operations, `create`, `decide`, `rebuild` | every parameter, including read status and decision enums | no batch-item boundary |
| Inventory `upsert_location`, `list_locations`, `get_stock`, `receive`, `adjust`, `reserve`, `commit`, `release`, `get_reservation`, `list_reservations`, `sweep` | every parameter; these methods have no command-item list; reservation state filters remain enums | none |
| Knowledge `search`, `ask`, `status` | every parameter; these methods have no command-item list | none |


Request validation checks the call object, top-level parameters, the `items`
list and its object members, and reference objects with `id` or `sku`.
Inside `apply`, `propose`, `release` and `withdraw` items, values the command
pipeline judges remain open in the input schema: status, versions, source
sequence, attribute codes and contexts, authored values, family and term
codes, labels and channel codes. Their descriptions declare accepted values;
conformance checks the status description against the status constant.
Missing release versions produce per-item `conflict`; malformed apply values
produce per-item `invalid`. Independent commands retain each outcome and commit
the valid items. Read filters remain request-level: unknown query statuses
return `INVALID / invalid_request`. Inventory commands and knowledge queries
have no batch item pipeline; their top-level inputs remain boundary-validated.

Contract `kickside.pim:catalog`, method `apply`:

```json
{ "catalog_id": "…",
  "idempotency": { "namespace": "ui", "key": "…" },
  "source": "erp",
  "expected_generation": 7,
  "mode": "atomic | independent",
  "items": [
    { "product": {"id": "…"} | {"sku": "B-100"},
      "expect_version": 12,
      "create": { "family": "footwear", "parent": {"sku": "B-100"} },
      "upsert": false,
      "set":   [ { "attr": "marketing.description", "ctx": {"locale": "de"}, "value": "…" } ],
      "clear": [ { "attr": "marketing.color_name", "ctx": {"locale": "de"} } ],
      "unset": [ { "attr": "shipping.hs_code" } ],
      "move":  { "parent": {"sku": "B-200"} },
      "status": "active", "delete": false, "restore": false, "seq": 41 },
    { "term": { "vocabulary": "colors", "code": "moss" }, "labels": { "en": "Moss" } },
    { "term_merge": { "vocabulary": "colors", "from": "olive", "into": "moss" } } ] }
```

When submitting a draft, pass its read's `generation` (or `schema_generation`
from `get_schema`) as `expected_generation`. A mismatch at the command head
rejects the full command in either mode with `CONFLICT / schema_generation_conflict`.
The error carries `expected_generation` and the current `generation`. The
optional generation participates in idempotency identity. A matching receipt
replays even after the schema advances.

Steps:

1. Authorize (catalog WRITE; READ for `propose`; ADMIN for schema and for
   portability restore, the import path that keeps each value's original
   source).
2. **Prepare**, once, outside any transaction: resolve codes, form and type
   `normalize`/`validate`, source bindings and aspect write rules, link-target
   and component resolution.
3. Catch up the projection; `S` = `catalog.applied_seq`.
4. Validate every item at `S`: `expect_version`, hierarchy and ownership,
   term and product references, SKU, unique values, axes, enforced checks.
   Move, delete and restore each take a separate item. Unique claims are based
   on the cells before the item and the cells after all its patch steps.
   Each item sees earlier accepted items in the command, including pending
   term labels and references used by merges and relationship checks. A refused
   item contributes no state to later items.
   Read requested term references as distinct vocabulary/code pairs in bounded
   batches at this head, including stored absences. Share these immutable reads
   across item attempts; pending term edits take precedence. A command creating
   260 parentless items with only nonunique term values and no enforced checks
   needs at most two planning reads after catalog load (SKU holders and term references),
   independent of repeated references.
5. Build events; an unchanged item appends nothing. `independent` keeps
   failed items' outcomes; `atomic` fails the whole command.
6. Append with `expect = { head = S }`. On `head_mismatch` go to 2 if the
   schema generation changed, else 3. The command retains normalized values and
   resolved link targets between head conflicts in one generation and discards
   that preparation when the winning generation changes. It answers `busy` at
   the command deadline (5 s).
7. Catch up to the appended `max_seq`; return outcomes with versions and seq.

Outcomes: `created | updated | unchanged | conflict | invalid | forbidden`
with findings. A mismatched integer product version returns `conflict` with
finding code `version_conflict` and the current version. Merge reference paging
first selects distinct live holders under the product limit using the reference
target and product id index, then returns
all matching references for those holders. A
500-holder page completes within the 5 s command deadline.
Merge-generated edits use the ordinary product-edit validation,
including unique claims and enforced checks. Deferred merge identity and metadata
travel in the accepted term event and persist in its fold transaction.
`term_merge` validates every affected holder before retiring `from`, using the
ordinary product-edit rules and a 20,000-holder admission cap; exceeding that cap
refuses without changing state. The holder count stops at one above the cap.
An outstanding merge cannot be retargeted to a
second destination; intervening term-label edits retain the pending destination
within the same command. It then retires `from` (blocking new references),
then rewrites every value referencing it: up to 500 products in the command
itself (outcome `updated` with `term`, `rewritten`, `deferred`), beyond that
through the `term_merge` job, which repeats the merge command as the asking
actor with that actor's source until no reference remains (the merge of a
retired term continues the rewrite without retiring it again). The command
refuses a merge that would rewrite a variation axis, and one whose values sit
in an aspect the command's source may not write; a set keeps one copy of
`into`. Touched products gain a version like any change. Ordered sources (`ordering: sequence`) send `seq` per external key;
an older one is `unchanged` (`stale_source`). Move, trash and restore advance
the same per-product source sequence. A newer move to the current parent
advances the sequence without recording a move in history.

### Event schema validation

The fold parses every stored event against its type's declared body schema
before applying it. The port tests verify that each command's emitted event
body satisfies its declared schema.

## 7. Reads

Text search requires every token, in any order, across indexed text. A token
starts with a Unicode letter or number and continues through letters, numbers
and combining marks. Indexing and queries use the same token grammar on both
engines. Punctuation, including quotes, separates tokens; quotes do not request
phrases. Both engines use default Unicode case folding for text and SKU prefixes
and preserve accents. Each distinct token uses a lexeme of at most 65 bytes,
with a digest for longer encodings. PostgreSQL stores these lexemes in an indexed
array so the search representation can hold every token across the lineage.
An input with no tokens has no text matches. SKU prefix matching uses the entire
input, including punctuation.

An item sort puts nulls last in both directions and breaks ties by ascending
product ID. A filtered page admits candidates in that order before applying
residual filters. A required equality on an indexed scalar field restricts
the candidates when the query uses product ID order or sorts by that field.
The scan budget covers all candidate ranges, including ties and nulls. The
count uses the same candidate restriction and its own bounded walk in ascending
product ID from the start. It reads one extra key to identify a count that
exhausted its scan budget. Residual filters apply only within that budget.

Reads run in one read snapshot and return `as_of`. PostgreSQL snapshots use
a read-only repeatable-read transaction; SQLite uses one read transaction.
An export reads its declaration, terms and every product page in that same
snapshot. During a rebuild snapshot reads report `rebuilding: true`.

Every request is parsed at the service boundary against its method's input
schema in the contract definition before the method acts; a malformed request
ends as `invalid` there. Parsing goes through the record engine's tolerant
schemas, which read an empty Lua table as both an empty list and an empty
object, the one place where JSON's `[]`/`{}` distinction is lost.

A generated index added or replaced by a schema change is write-only until
backfill completes. Filters, sorts, readiness filters and text search that
use it return retryable `unavailable` with `details.code = index_rebuilding`.
Readiness sets whose calculation changes have the same restriction. Product
reads omit pending readiness sets. Later schema changes carry forward any
backfill still owed for indexes they keep.

Before applying a key or number index, schema admission checks the live
attribute-usage counts for values incompatible with its key or scalar order
rule. The projection maintains those counts from every authored context and
list member, including values on models. A refusal identifies the attribute
and the number of live products with incompatible values. The compiler checks
defaults, and restoring a trashed product checks its values against the active
schema.

Snapshot reads serve committed read-model state. A snapshot read naming a
`min_seq` the projection has yet to reach answers `unavailable`
(retryable, `details.code = projection_behind`) at once. Commands wait for
coverage before they answer so callers can read their own writes.
`wait_for_product` can wait for its sequence fence over projection notifications (§12).

HTTP follows the contract: reads are `GET` with query parameters (`/schema`,
`/product`, `/history`, `/proposals`, `/releases`, `/releases/{release_id}`, `/model-releases/{request_id}`,
`/links`, `/explain`, `/changes`, `/publications`), commands and the filter query
are `POST` (`/schema`, `/schema/plan`, `/query`, `/apply`, `/proposals`,
`/proposals/{proposal_id}/decision`, `/releases`, `/withdrawals`, `/rebuild`,
`/plugins/configure`), all
under `/pim/catalogs/{id}`.

Product-addressed GET endpoints accept `id` or `sku`. A nonempty `id` takes
precedence when both are supplied.

The catalog contract's `list` rows and `get_schema` response include required
`access: { read: boolean, write: boolean, admin: boolean }` for the ambient
caller. The HTTP reads `GET /pim/catalogs` and
`GET /pim/catalogs/{id}/schema` preserve that shape in `data`. Each boolean
reports its own component grant: ADMIN does not imply WRITE. `list` reads one
page of the actor-scoped directory and uses committed state for its summaries.
Components marked for deletion are excluded. The cursor advances over the
directory entries read, so a page may contain fewer catalogs than requested.
Implicit lookup selects the caller's sole readable catalog with one directory
query and requires an explicit ID when deletion leaves that page inconclusive.
Catalog creation validates the first schema before registering, so a
validation rejection leaves the creation key available for a corrected request.
`get_schema`, including a past generation, requires
current READ and reports current caller access. The shell consumes these
booleans directly: ADMIN controls Settings, Form layout and schema mutation
controls; WRITE controls product creation and editing. A refresh that removes
WRITE closes an open product creation dialog; restoring WRITE does not reopen
it. Catalog counts use
"1 catalog" and "N catalogs" for every other count.

Every read first admits the ambient caller as a reader of the catalog through
the component security system (READ); the read snapshot takes that reader,
so no read path reaches the catalog tables without it. Item queries are
compiled by one read-model query builder (`kickside.pim.read:select`) over
`sql.builder`: identifiers come only from the compiled layout (and, with
scopes, from validated scope declarations), values are bound, and the builder
writes the dialect's placeholders. Scopes gate on the reader's access (3.5).
The catalog is the security unit: READ sees every item of the catalog.

| Read | Returns |
|---|---|
| `get({ product, context?, min_seq? })` | product identity and lineage, values resolved for the context with provenance, readiness, `release_id`, and `publications: [{ channel, release_id, state }]` |
| `query({ where?, text?, family?, status?, parent?, root?, ready?, published?, scopes?, sort?, limit?, after?, count?, min_seq? })` | live items by a filter tree over item-table columns and set membership, text, readiness, hierarchy (`parent`/`root`: a product ref; `root` must name a root product, and both combine), publication (`published: { channel }`) and scopes (3.5); sorted on item-table columns; keyset pages (≤ 200); with `count: true`, `total` exact to 10,000 matches within the walk below, otherwise what it counted with `estimated: true`; a filtered query walks at most 200,000 rows per request and, stopping early, answers what it found with `incomplete: true` and `after` to continue from |
| `list_history({ product?, before?, limit? })` | change rows newest first (5.6) |
| `list_links({ kind, target, cursor?, limit? })` | products referencing a target, for every ref kind (`product`, `term`, `asset`, `component`, link kinds), from `ref(catalog_id, kind, target)` |
| `get_release({ release_id })` | the immutable snapshot, hash, version, generation and channels |
| `get_model_release({ request_id })` | queued model-release progress and status in the addressed catalog (§9) |
| `wait_for_product({ product, predicate, cursor?, min_seq?, timeout_ms? })` | a deadline-bound wait over a live product in the addressed catalog (§12) |
| `list_releases({ product, before?, limit? })` | a product's immutable release snapshots and metadata, newest first |
| `get_schema({ generation? })` | the declaration and compiled public parts of the head (including an initially empty schema), or of a past generation; `plugins` is the per-catalog state list in §3.2 |
| `plugin_context({ catalog_id, plugin })` | contract-only READ; `{ attachment_id, config, lifecycle, projections }` for an active plugin (§3.2) |
| `plugin_feed({ catalog_id, plugin, kind, token? })` | contract-only READ; one bounded state page `{ attachment_id, config, bootstrap, gap?, changes, token, done }` for an active declared state projection (§3.11) |
| `explain({ product, attr, context })` | the resolution steps (2.6) and the findings behind readiness |
| `list_changes`, `list_publications` | the feeds (§12) |

Query pages return an opaque string in `after` when there is another page or the
scan stops early. Pass it unchanged with the same query, even if an incomplete
page has no matches. A JSON round trip preserves the full signed 64-bit position.

`where` is the record engine's filter tree: a node is one of `{ and: [node] }`,
`{ or: [node] }`, `{ not: node }` or a leaf `{ field, ctx?, op, value }`, nesting
at most 6 levels with at most 64 leaves and 500 values. Single fields take `eq`,
`neq`, `in`, `nin`, `is_null`; ordered fields (numbers, quantities, time) also
take `lt`, `lte`, `gt`, `gte`, `between`; text fields also take `contains` and
`starts_with`, which read their operand as literal text; sets take `has`, `in`,
`nin`, `is_null`. `neq` and `nin` match empty values, and `not` is the exact
complement of its node.

A value may be an operand: `{ "$actor": "id" }` or `{ "$now": "<ISO 8601 duration>" }`
in weeks, days, hours, minutes and seconds. The engine's history and relation
conditions are not served by the catalog query (5.6); catalogs link through
link attributes, and the engine's fold-assigned `counter` form is refused in a
catalog schema.

`get` returns raw values; labels of link targets come from their owners'
UI.

### 7.1 Route and access inventory

The authenticated router exposes these exact paths, relative to the host API
prefix. All catalog endpoints belong to `kickside.pim.security:member_endpoints`,
selected by `module_access`; method authorization then enforces the catalog ACL.
`CREATE` means an authenticated catalog creator; `list` discovers only catalogs
the caller can read. ADMIN and WRITE are independent grants, not implied by READ.

| Operation | HTTP | Path | Catalog access |
|---|---|---|---|
| `list` | GET | `/pim/catalogs` | READ |
| `create` | POST | `/pim/catalogs` | CREATE |
| `update` | POST | `/pim/catalogs/{id}/settings` (body `{ui_app}`) | ADMIN |
| `get_schema` | GET | `/pim/catalogs/{id}/schema` | READ |
| `apply_schema` | POST | `/pim/catalogs/{id}/schema` | ADMIN |
| `plan_schema` | POST | `/pim/catalogs/{id}/schema/plan` | ADMIN |
| `configure_plugin` | POST | `/pim/catalogs/{id}/plugins/configure` (body `{plugin, config, reset?}`) | ADMIN |
| `get` | GET | `/pim/catalogs/{id}/product` | READ |
| `query` | POST | `/pim/catalogs/{id}/query` | READ |
| `list_history` | GET | `/pim/catalogs/{id}/history` | READ |
| `apply` | POST | `/pim/catalogs/{id}/apply` | WRITE |
| `propose` | POST | `/pim/catalogs/{id}/proposals` | READ |
| `list_proposals` | GET | `/pim/catalogs/{id}/proposals` | READ |
| `decide` | POST | `/pim/catalogs/{id}/proposals/{proposal_id}/decision` | WRITE |
| `release` | POST | `/pim/catalogs/{id}/releases` | WRITE |
| `list_terms` | GET | `/pim/catalogs/{id}/terms` | READ |
| `schema_options` | GET | `/pim/catalogs/{id}/schema/options` | READ |
| `list_releases` | GET | `/pim/catalogs/{id}/releases` | READ |
| `get_release` | GET | `/pim/catalogs/{id}/releases/{release_id}` | READ |
| `get_model_release` | GET | `/pim/catalogs/{id}/model-releases/{request_id}` | READ |
| `withdraw` | POST | `/pim/catalogs/{id}/withdrawals` | WRITE |
| `rebuild` | POST | `/pim/catalogs/{id}/rebuild` | ADMIN |
| `list_links` | GET | `/pim/catalogs/{id}/links` | READ |
| `explain` | GET | `/pim/catalogs/{id}/explain` | READ |
| `list_changes` | GET | `/pim/catalogs/{id}/changes` | READ |
| `list_publications` | GET | `/pim/catalogs/{id}/publications` | READ |
| shell extensions | GET | `/pim-ui/catalogs/{id}/extensions` | READ |

`plugin_context` and `plugin_feed` require catalog READ and are contract only;
they have no HTTP route or agent tool.
`create` and
`apply_schema` accept `plugin_configs` separately from `declaration`; the
existing `PIMCatalogCreate` and `PIMSchemaApply` inputs carry that field.
`plan_schema` accepts the same activation configuration for validation and
provider resolution without appending.

The shell endpoint belongs to `kickside.pim.ui.security:member_endpoints` in
that module's `module_access`. Its response contains panels, columns, actions,
editors and link views filtered by catalog adoption and independent caller grants.
The fixture `test/src/spec_fixture.yaml` copies the family example and catalog
route inventory for executable conformance checks.

## 8. Schema evolution

CRM model: **merge** named entries (dimensions, vocabularies, aspects,
families, sources, channels and scopes by key; plugins by `use`; attributes
by code or by `id` for a rename). A request must name each key in a section
once. Repeated aspects combine their distinct named attributes. Named attributes
take the incoming declaration order and retain their IDs. Omitted previous
attributes follow in their previous order. Explicit IDs across all entries for
a namespace claim their previous attributes before code matching. A request can
rename an attribute and reuse its old code for a fresh ID in any entry order.
Attribute config must match its type's shape before checking which plugins
own any seams it references.
`declaration.remove` destroys; **classify** each change against
usage facts (an attribute is used while a live product holds a set or cleared
cell of it). Family owner levels, ordered axes and readiness field references
are compared by attribute ID. Planning uses the catalog's live product count
and seeks live products only for families whose removal, axis change or authored
owner move could be refused. The plan reports changed checks and requirements as
semantic findings. It lists additions to named sections such
as families, sources, dimensions and members, plus changes to the relative form
order of retained attributes in each aspect. Channel additions are additive.
Channel updates and removals are semantic. The highest listed class takes
precedence when changes are combined:

| Class | Examples | Effect |
|---|---|---|
| cosmetic | rename by id, form order, labels, policy, scope adoption, plugin choices | new generation |
| additive | new attribute, aspect, family, vocabulary, source, dimension, member; changes to unused attributes | new generation; rebuild if the compiled digest changes on a populated catalog |
| semantic | defaults, fallback, index, requirements, checks, re-adopted check digest, removal of a used attribute | new generation; rebuild on a populated catalog |
| refused | form, cardinality, vocabulary, representation config (`scale`, `range`, `case`, `members`, `target`, `units`, `canonical`, `currency`), scope or `unique` on a used attribute; an index that cannot encode a live stored value; axes or owning level in a family with products; removing a family with products; removing a dimension or member while the catalog holds products | `invalid`, `migration_required`, change list |

A schema plan checks live authored cells against new key and order constraints
before apply can append a generation. Checks include authored cells on models
and in contexts outside the current index. The compiler checks defaults, and
restore checks the cells of trashed products against the schema at restore time.

A generation records each adopted check's implementation digest. Applying the
same declaration after the check is revised under its existing registry ID
advances the generation and rebuilds readiness.

A refused change migrates explicitly: new attribute, copy through `apply`,
remove old, rename by id. The fold deletes rows of removed attributes and
vocabularies, withdraws publications of removed channels, and schedules
`rebuild` when the compiled digest changes. On a populated catalog, physical
layout changes leave the active generated tables in place. The rebuild creates
empty replacement tables with their indexes and backfills them by product key.
Product writes keep the active tables and any in-progress replacement current.
The job switches the active tables and clears pending indexes in one commit,
then reclaims the old rows in bounded pages. A superseded replacement is
reclaimed before a new one starts, so a catalog uses at most two table sets.

The rebuild visits up to 500 product keys per transaction and re-arms after 20
batches by default. It rewrites live and trashed products and stamps them with
the `schema.applied` seq (`catalog.rebuild_seq`) unless a later event already
stamped them. It leaves `change` untouched. Reads report `rebuilding` until the
backfill commits.

## 9. Readiness and release

- Readiness is computed by the fold for every recomputed item
  (`cost = interactive`) into `r_<set>` and `findings`.
- `release(catalog, items: [{product, expect_version}])` (≤ 100): at head
  `S`, build the item view from `product` rows, embed referenced term labels,
  original asset version IDs, SHA-256 digests and link `describe` results, evaluate the item's channels with `interactive + release`
  checks, append `pim.product.released` with a new release ID, the snapshot and
  its hash only when the snapshot or requested publications change. Each ID
  identifies the immutable record of that event, including its generation and
  channels. When every ready requested channel already publishes the hash,
  the command appends nothing and returns the release ID of the first such
  channel in identifier order. This also applies to duplicate items within
  one release command.
  A missing or malformed expected version returns an item `conflict` with
  finding code `invalid_version`. A mismatched integer returns an item
  `conflict` with `version_conflict`.
  Releasing an active model with its current version appends
  `model.release_requested`; the fold persists `release_job` and enqueues the
  one-shot `release_model` job together. Its outcome is `queued` with the durable
  `request_id` and Jobs `job_id`, including receipt replay after job retention.
  A request for the same catalog, model and version reuses a pending or running
  job, including its original actor and channel selection. Reuse adds no release
  request fact and returns `applied: false` when the batch appends no other facts.
  A terminal job leaves that model version free for another release request.
  The worker releases
  ready active item descendants as the captured requesting actor. Each page
  freezes its exact version-checked command before execution and advances its
  durable position from the frozen command's final product id after that command
  completes, so an interruption replays the same receipt. The pending page has
  no separate cursor column. The batch entry point requires catalog WRITE before preparing
  or completing its durable page, including direct calls by module members.
  `released`, `unchanged` and `not_ready` all advance the frozen page. A fresh
  request over already-published items reaches `done`. A refused item surfaces a
  native error on the Jobs row. Completed tasks expire 180 days after completion;
  abandoned unfinished tasks expire 180 days after request creation.
  With catalog READ, `get_model_release` takes the queued outcome's `request_id`.
  It returns the request, model and job ids, plus `after_product` once a page
  completes. Its status is `queued`, `running`, `done`, `failed`, `cancelled`, or
  `expired` when the Jobs row has been pruned before the PIM request records
  completion. `done` means the scan finished and can include items skipped for
  readiness. A request absent from the addressed catalog returns
  `model_release_absent`.
- `withdraw`, trashing and channel removal append or imply withdrawals.
- An item naming a channel the schema lacks is `invalid` in `release` and `withdraw`.
- Publication is the only channel-visibility signal. `status` is editorial:
  `release` requires `active`; changing status never withdraws by itself.
- Release rows are immutable. Current channel publications protect them;
  unreferenced superseded releases expire after the audit window in bounded
  indexed candidate pages. A retained `release_id` can be re-read through
  `get_release`; its schema generation is retained with it.
- A snapshot carries identity and lineage (`product_id`, `sku`, `family`,
  `parent_id`, `root_id`, `level`, `version`, `status`), values by attribute
  code and context, and referenced term labels; its `generation` names the
  schema that decodes it (`get_schema({ generation })`).

## 10. Channels and publications

PIM decides what is releasable per channel; it does not deliver. A channel
is `{ id, requirements: [set ids], families? }`. The fold records a
publication per ready channel (`published`, release_id, seq) and marks
withdrawals. Channel plugins consume the publications feed (§12).

## 11. Proposals

- `propose` (READ) validates the edits, their source and applicable checks at
  the catalog head, then appends `proposal.submitted`. The fold records the
  review row with the captured product versions and schema generation.
  Pass `expected_generation` and each item's integer `expect_version` from
  the reads used to prepare the proposal. When supplied, a stale fence refuses
  the entire submission with `CONFLICT / schema_generation_conflict` or
  `CONFLICT / version_conflict`. Omitted fences use the state at submission.
  With `idempotency`, the first event carries a receipt for the submission.
  An authorized replay returns the original proposal ID and its submission
  status `pending`, including after the base changes or the proposal is decided.
  Read `list_proposals` for current review state.
  Attributes of source-restricted aspects cannot be proposed. Proposal edits
  use the captured product versions for every source, including sequence-ordered
  sources, and leave each source's delivery sequence unchanged.
- `decide` (WRITE) accepts or rejects a `pending` or `conflict` proposal at the
  guarded catalog head. Acceptance uses the atomic apply planner with the
  captured versions, schema generation, source and origin. Product edits
  carry the proposal id in `approval_item_id` and commit in the same append as
  `proposal.decided`. Its status is `accepted`, `conflict` when the proposed
  edits conflict, or `failed` when an item is refused. A changed schema generation
  returns `schema_generation_conflict` and requires a new submission for review.
  A source access denial leaves the review state as it was. The fold records
  decisions in the inbox. Replaying a settled decision or getting the same
  conflict outcome again returns the recorded result without another fact.
- Proposals are reviewed in the shell's proposals view by WRITE holders;
  public meta carries `pending_proposal_count`. Inbox routing is optional
  and built from platform parts: `pim-flow` exposes a `list_proposals` pullable,
  and an automation feeds it to the Inbox review Block under the
  application's assigner group, whose resolution calls `decide`.
  Decision consumers can subscribe to the two catalog automation ports and
  correlate the retained facts by `proposal_id`.

## 12. Integration surface

The catalog contract exposes the feeds as methods (`list_changes({ catalog_id,
cursor: { seq, product_id, expiry_floor? }, limit, families? })`, `list_publications({ catalog_id, channel,
after: { seq, product_id, expiry_floor? }, limit })`); a plugin may call them directly. The sink, the sources,
the event ports, the Blocks and the agent tools live in `kickside/pim` as thin
bindings over the catalog contract (the `kickside/pim-flow` split of §17
moves them unchanged).

Start `list_changes` without a cursor or with `{ seq: 0, product_id: "" }`.
Pass each `next` continuation unchanged. It carries the `expiry_floor` observed
by that page, so a bootstrap can read live rows older than the floor. If the
floor advances past the continuation, `gap: { floor }` reports the new floor
with an empty page and the original cursor. Clear the replica and restart from
zero. The products pullable carries the same continuation as `next_cursor`.

Publication retention removes expired withdrawals and advances the channel's
expiry boundary to the greatest deleted `(seq, product_id)` in one transaction.
Continuations carry the expiry boundary seen by the issuing page. A newer
boundary strictly beyond the continuation's position returns a non-retryable
`CONFLICT` with code `cursor_expired` through both the catalog method and the
pullable. Consumers that receive this error rebuild their replicas from cursor
zero and pass each new continuation unchanged. This allows a fresh consumer to
page through live publications older than the observed boundary. A position at
the boundary remains valid, including when several withdrawals share a sequence.

A family-filtered change feed seeks directly into each requested family's
ordered changes and merges bounded pages in the feed's `(updated_seq, product_id)` order.

| Surface | Kind | Contract |
|---|---|---|
| `kickside.pim.sink:products_feed` | `kickside.data:pullable` | live, trashed and tombstoned products in `(updated_seq, product_id)` order up to `applied_seq` (while `rebuilding`, up to the rebuilding generation's `schema.applied` seq − 1, so rows the rebuild stamps with that seq are never skipped); `op` upsert (live) or delete (trashed, purged); `item_key` = product id; `dedup_key` = `product_id:updated_seq`; `source_version` = 20-digit zero-padded `updated_seq`; payload: sku, family, parent, level, status, version, resolved values per served context; `source_gap` below the tombstone floor; config `{ catalog_id, families?, aspects? }` |
| `kickside.pim.sink:publications` | `kickside.data:pullable` | per channel, `(seq, product_id)` order and cursor; upsert = published release snapshot, delete = withdrawal; `item_key` = product id, `dedup_key` = `channel:product_id:seq`, `source_version` = 20-digit zero-padded `seq` |
| `kickside.pim.sink:proposals` | `kickside.data:pullable` | pending proposals in `(created_at, proposal_id)` order with the same tuple as the resumable cursor, for inbox routing (§11); `item_key`, `dedup_key` and `source_version` = proposal id, `occurred_at` = `created_at` |
| `kickside.pim.flow.sink:products` | `kickside.data:writable` | `upsert` items as a registered source; idempotency `sink/(origin, sink_op, key)` |
| collection ports | `kickside.automation.port` | standalone `kickside.pim.sink:products_feed_port`, `publications_port` and `proposals_port` bind their corresponding pullables |
| event ports | `kickside.automation.port` | one per event type; wake-ups, not state |
| Blocks | `kickside.block` (`kickside.pim.blocks`) | `get_product`, `query_products`, `apply`, `release`: one function Block per composed contract method; config `catalog_id` through the catalog picker, input = the method's request without it, run as the Flow's caller. The Wait for PIM product Block also configures its timeout. |
| Agent tools | `agent.trait` `kickside.pim.traits:pim_readonly` | `PIMCatalogs` → `list`, `PIMSchemaGet` → `get_schema`, `PIMSchemaOptions` → `schema_options`, `PIMTerms` → `list_terms`, `PIMQuery` → `query`, `PIMGet` → `get`, `PIMExplain` → `explain`, `PIMHistory` → `list_history`, `PIMLinks` → `list_links`, `PIMProposals` → `list_proposals`, `PIMReleases` → `list_releases`, `PIMReleaseGet` → `get_release`, `PIMModelReleaseGet` → `get_model_release`, `PIMWaitForProduct` → `wait_for_product`, `PIMPublications` → `list_publications`, `PIMChanges` → `list_changes` |
| Agent tools | `agent.trait` `kickside.pim.traits:pim_trait` | `PIMCatalogs` → `list`, `PIMSchemaGet` → `get_schema`, `PIMSchemaOptions` → `schema_options`, `PIMTerms` → `list_terms`, `PIMQuery` → `query`, `PIMGet` → `get`, `PIMExplain` → `explain`, `PIMHistory` → `list_history`, `PIMLinks` → `list_links`, `PIMProposals` → `list_proposals`, `PIMReleases` → `list_releases`, `PIMReleaseGet` → `get_release`, `PIMModelReleaseGet` → `get_model_release`, `PIMWaitForProduct` → `wait_for_product`, `PIMPublications` → `list_publications`, `PIMChanges` → `list_changes`, `PIMAdoptAsset` → `adopt_asset`, `PIMApply` → `apply`, `PIMPropose` → `propose`, `PIMDecide` → `decide`, `PIMRelease` → `release`, `PIMWithdraw` → `withdraw` |
| Agent tools | `agent.trait` `kickside.pim.traits:pim_admin` | `PIMCatalogCreate` → `create`, `PIMCatalogUpdate` → `update`, `PIMSchemaPlan` → `plan_schema`, `PIMSchemaApply` → `apply_schema`, `PIMCatalogs` → `list`, `PIMSchemaGet` → `get_schema`, `PIMSchemaOptions` → `schema_options`, `PIMConfigurePlugin` → `configure_plugin`, `PIMRebuild` → `rebuild` |

Feeds are cursor-resumable over durable state, so a plugin installed a year
later builds its read model from the state feed's beginning. For declared
`input: state` projections, the platform invokes the plugin worker, which calls
`plugin_feed` and stores its opaque token; the host owns paging and the feed
position (§3.11). Direct feed consumers remain
idempotent by `item_key` + `source_version`. The state-feed cursor is independent
of the event registration position; event history never replays from zero.

### Wait for a product

The **Wait for PIM product** Block and `PIMWaitForProduct` use the caller's catalog
READ access and resolve one live product by id or SKU. Supply one predicate from this list.

- `{ status = "active" }` matches the exact editorial status (`active`,
  `draft`, or `archived`).
- `{ complete = { channel = "web" } }` requires an item carried by the channel
  and complete on every requirement set named by it.
- `{ complete = { locale = "en" } }` requires an item complete on at least one
  applicable requirement context and on all other applicable contexts. A context
  applies if its locale matches or if it is independent of locale. Completeness
  evaluates required and authored values with normal inheritance and fallback.
  Release commands also evaluate family checks and editorial status.
- `{ publication = { channel = "web", state = "published" } }` matches the
  recorded `published` or `withdrawn` state for the item and channel.

The wait reads the current product at the committed catalog sequence and
rechecks on Core projection cursor notifications. Each check reads one product
and the data for its predicate. Publication-only changes can wake the wait even
when the product's version is unchanged. The wait accepts the change feed's
`{ seq, product_id, expiry_floor? }` cursor and optional `min_seq` as sequence
fences. It preserves the cursor's expiry floor. Each observation checks the
current snapshot, so an older cursor can resume across trimmed feed history.
Use the returned cursor for another wait on the same product and catalog.

The default timeout is 30,000 ms and the accepted range is 1–60,000 ms. The Block
sets `catalog_id` and `timeout_ms` in config. The result and its Block port are
`matched` or `timed_out`. Both return a cursor, and a match includes the product
id, SKU, status and version.

## 13. Access

Component ACL: READ — read, propose, feeds; WRITE — apply, decide, release,
withdraw, delete, restore; ADMIN — schema, plugin configuration, policy,
sources, channels, restore mode, export, rebuild. Aspect write rules and source
bindings narrow WRITE. Seams declare
`access` (panels, settings tabs) and PIM resolves it server-side per catalog;
the UI never infers capability. The `module_access` bundle exposes the catalog
service, traits, tools, Blocks, and integration bindings and ports for registry
discovery. Its private policies authorize the catalog contract, authenticated
endpoints, job declarations, and Component, integration and Block dispatch.
`port_schemas` lets Automation read the schemas declared by the event ports.
`tool_access` authorizes tool and trait builder invocation. The modules that
own announced views grant their own registry access. Plugin seam grants
follow §3. Agents and automations act under their `kickside.execution` identity
bound to a source.

Core's thread routes retain their platform access rules: updating thread
attributes and retention requires WRITE; deleting the catalog thread requires
DELETE. Authorized deletion returns HTTP 202 while teardown is in progress.
These operations do not authorize appending catalog events.

Catalog events are appended by catalog commands alone. Every output event is
declared `system_only`, so Core refuses it on its thread endpoints whatever the
caller's component access. The producer capability is the private
`*_output_publish` policies in `kickside.pim.security`: declared on the writing functions
(`create`, `apply_schema`, `configure_plugin`, the host lifecycle job's
revision rebuild, `apply`, `decide`, `release`, `withdraw`, sink `write`,
`import_into`), held by no group, and used only after the function has checked
catalog access. A plugin module grants its users `registry.get` on its manifests
and `funcs.call` on the check functions they run; without those the plugin is
refused at adoption.

## 14. Interfaces

Request parsers derive method schemas once per registry version, using the
published Lua `registry.current_version():id()` for invalidation. Byte-integer
definitions validate every byte and convert in chunks of at most 4,096 bytes.
Malformed bytes return `INTERNAL / contract_schema_invalid`.

The vocabulary in `contract-sources/vocabulary.json` generates the catalog method
schemas, tool schemas and Lua limits. The same definitions supply the query and
mutation Block schemas. Run `node scripts/generate-contracts.mjs` after changing
the vocabulary. Apply and proposal batches admit up to 500 items. Release and
withdrawal batches admit up to 100. Queries admit up to 12 projected columns.
PIMChanges and PIMPublications allow up to 500 rows and use 500 by default.

An agent should check each mutation outcome and its finding codes before
advancing. `success: true` means the tool received a contract result. For
PIMApply, an atomic refusal has `applied: false` and writes none of the batch.
Independent mode reports `applied: true` even when every item was refused.
PIMDecide also reports the decision status and any application result. In a
PIMRelease outcome, `queued` means work is pending and supplies `request_id`
and `job_id` for tracking.

- Contract `kickside.pim:catalog` (binding `kickside.pim.binding:catalog_service`):
  `create`, `list`, `get_schema`, `plan_schema`, `apply_schema`, `get`,
  `query`, `explain`, `list_history`, `list_links`, `list_changes`, `list_publications`,
  `get_release`, `list_releases`, `apply`, `propose`, `decide`, `list_proposals`,
  `release`, `withdraw`, `rebuild`, `list_terms`, `schema_options`,
  `configure_plugin`, `plugin_context`, `plugin_feed`.

  | Method | Access | Plugin contract |
  |---|---|---|
  | `create` | CREATE | optional initial declaration (empty when omitted) and separate `plugin_configs?`; always establishes generation 1 |
  | `apply_schema` | ADMIN | declaration, `expected_generation?`, idempotency and separate `plugin_configs?` |
  | `plan_schema` | ADMIN | schema request with initial `plugin_configs?`; validates without append |
  | `configure_plugin { catalog_id, plugin, config, reset? }` | ADMIN | validates effective attachment configuration before appending one catalog fact |
  | `plugin_context { catalog_id, plugin }` | READ | contract only; active plugin context (§3.2) |
  | `plugin_feed { catalog_id, plugin, kind, token? }` | READ | contract only; bounded durable state page and opaque token (§3.11) |

Successful `create` validates and prepares the initial schema using the same
planner as `apply_schema` before registration. The registration winner appends
the prepared schema and waits for its projection before returning `generation`. Omitting
`declaration` is equivalent to `{}`: generation 1 has no custom definitions and
includes the built-in `generic` family. `get_schema`, `query` and the catalog
summary immediately read that head with current caller access and zero counts.
The exact catalog summary reads generation, counts and rebuild status from the
committed PIM catalog row, retaining title and access from the actor-scoped
component lookup. Catalog lists use the same sources, so they work before
post-commit publication of generation, counts and rebuild status.
Commands before user definitions validate against this empty schema: generic
products are allowed; undeclared families or fields produce ordinary item
validation findings, never `catalog_not_found`. Applying definitions then advances
the head normally with `expected_generation = 1`. A matching creation retry
returns generation 1 from the registered instance's provenance. A registered
catalog without a committed schema is refused with `CONFLICT / catalog_not_initialized`
when encountered. The caller can retry creation with a fresh idempotency key.
Administration opens the new catalog's schema editor with “Define its schema”.

- Contract `kickside.pim:link_target` (3.3) bound by plugins.
- HTTP (pim): the exact method/path/access inventory is §7.1.
- Shell (pim-ui): `GET /pim-ui/catalogs/{id}/extensions`, `ui.nav_item`
  (Products), `view.component` surfaces (catalog grid, product editor,
  schema, proposal review), component create/manage views.
- Integration (pim-flow): sources, sink, ports, Blocks, tools (§12).
- Public meta: product_count, item_count, trashed_count,
  pending_proposal_count, generation, status, rebuild_error.
- Portable export/import rejects locally malformed requests with `INVALID`,
  `details.code = invalid_request` and `retryable = false` in its failure envelope.
- Realtime: after each projection commit, PIM refreshes public meta. If the
  refresh fails, PIM logs the error and keeps the committed result. Kickside's
  `set_meta` notifies every catalog reader on `component.<catalog_id>` with
  `component.meta.changed` (carrying `last_event_seq`). Clients treat it as a
  wake-up and read `list_changes` from their cursor; realtime carries no state and
  the feed is the durable source. Audience and delivery belong to the
  platform (`kickside/component`, `kickside/realtime`, relay).

## 15. Durability summary

A shortened retention setting takes effect at the next normal retention pass.

Command receipts live in PIM for the catalog event-retention window (90 days
from acceptance). This replay window includes successful no-ops, whose receipt
is their only stored row and which append no event.
Completed model-release and import work retain their terminal replay state for
180 days; bounded retention drains ID maps before removing import work.
Proposals expire after 30 days, including pending proposals.

| Failure | Behavior |
|---|---|
| Command retried after timeout within the receipt replay window | idempotency key returns the stored receipt |
| Concurrent writers | head CAS retry, then `busy` |
| Projection batch redelivered | skipped by `applied_seq` |
| Plugin type/link/check unavailable | command `unavailable` / finding; never accepted silently |
| Scope error | query fails, never widens |
| One-shot job keeps failing | `max_attempts` → dead; its error stays on the Jobs row |
| Rebuild fails deterministically | slot parks, `rebuild_error`, reads stay `rebuilding`, woken by schema_apply / `rebuild` |
| Plugin seam not granted | fails closed (§3) |
| Feed consumer far behind | `source_gap` below the tombstone floor → consumer resyncs from zero |
| Events expire | history, tombstones, releases and feeds are durable state |
| Plugin installed late | event registration starts at activation; host bootstraps state projections from the durable feed's beginning |
| Plugin declaration becomes invalid or missing | lifecycle fails for that plugin with structured `problem`; existing attachment and projections remain; host and other plugins continue |
| Plugin worker fails | that projection parks; progress and error remain visible; host and other plugins continue |
| Plugin UI tag missing | the shell's own view |
| Catalog deleted | `deletable` requires component DELETE access or a framework maintenance identity before changing rows; a supplied `component_id` context grants no authority. It spends one 500-row budget across generated tables and every fixed catalog row class, including merge intent, release jobs and schema work; partial commits atomically enqueue the catalog in the retention owner's durable cleanup queue and answer success so Core can unregister the component. Fresh retention invocations resume bounded per-catalog shares from durable rows within their overall 500-row budget, excluding queued catalogs from ordinary trash retention. Generated tables are dropped after their rows drain. The cleanup queue retains completion until `lifecycle_report.component_deleted` succeeds, so no lifecycle report precedes removal of every PIM-owned row and a restart between pages or before reporting loses no work. The reaper deletes owned components children-first and purges the thread |

## 16. Limits and scale

| Limit | Default |
|---|---|
| `apply` items / request bytes | 500 / 4 MB |
| document | 256 KB |
| release items / snapshot per item | 100 / 512 KB |
| scope dimensions per attribute | 3 (served contexts ≤ 256 per family keep a three-dimension scope, e.g. channel × locale × market at 4 × 8 × 8, inside the snapshot limit) |
| list / set members | 1,000 |
| dimensions / members / candidates | 4 / 64 / 64 |
| per family: contexts / attributes / checks | 256 / 1,000 / 100 |
| indexed columns per catalog | 400 |
| depth / live descendants per root | 2 / 2,000 |
| scopes per query / predicates per scope | 4 / 8 |
| link targets resolved per command | 2,000 |
| term merge inline / job batch | 500 / 500 products |
| portable term row | 3,000,000 encoded JSONL bytes including the newline, checked when writing, exporting, and importing |
| change rows per event | bounded by apply items × patch steps (4 MB request) |
| Core projection page / affected-row fold budget / rebuild batch | 200 events / 20,000 rows / 500 products |
| command deadline | 5 s |
| query page / exact count / scan | 200 / 10,000 / 200,000 |
| feed page | 500 |

Reads have cardinality and scan limits, but no module-owned wall-clock deadline.
The published SQL API inherits the calling frame context and exposes no per-read
deadline setter; PIM cannot cancel all blocking read operations at one chosen
instant. Deployment/transport cancellation still applies. No `read_deadline_ms`
setting or two-second read guarantee is exposed.

The command deadline spans initial catch-up, planning, append and final
projection coverage. The item limit is an admission bound, not a completion
guarantee for every expanded workload. Success requires coverage; a deadline
after durable append returns retryable unavailability, and an idempotent retry
uses the stored receipt.

Compilation rejects declarations above the schema budgets before expanding
their combinations. The indexed-column budget includes text search sources.
Defaults satisfy the same equality-key and index-order constraints as authored
values before a declaration is accepted.

Capacity model: 10M items × 100 values, 20 indexed → one 10M-row item table
with ~20–40 indexed columns. Release gate (benchmarks ship with the
implementing PRs): both engines, 1M / 10M items, imports with concurrent
edits, a synthetic 20,000-descendant projection workload, full rebuild, and
feed backfill from zero.

## 17. Installation

PIM's `target_db` must be the Core database. Scope bindings choose their own storage. Sink, sources, ports, Blocks and agent tools are included in the core. UI shells and reference plugin implementations are delivered independently.

## 18. Non-goals

Pricing engine, inventory, orders, DAM storage, storefront search, MDM
matching, product configuration, delivery to channels. Each is a plugin.

## Core hardening details

Plugin findings and batched type results must be dense arrays: object keys,
holes and malformed elements fail closed. Numeric collection membership uses
equality keys; scalar numeric comparisons use order values. Quantity range checks
run after canonical-unit conversion and rounding. Query publication filters with
no channel match any published channel. A supplied channel must be active in the
query's schema snapshot or the query returns `INVALID / unknown_channel`.
Publication feeds can still page historical channels.

PIM plugin feeds capture intent, configuration, products and their read stamp in
one SQL snapshot. Core registration is sampled before that snapshot and checked
against its captured sequence, attachment, configuration and revision; inconsistent
registrations fail closed. Schema reads retain the plugin intent from their schema
snapshot and validate sampled projection registrations against it. Plugin tools
resolve through `kickside.agents:tools`; incomplete MCP scope descriptors refuse
with `plugin_tool_invalid` before trait compilation.

DataError transport fields use only the shared contract's allowed codes; native
kind, retryability and condition code live inside `details`. Retention reports
per-component failures in `blocked` while preserving healthy continuation and
rotates cleanup attempts past blocked components. Trash pages use indexed
`(catalog_id,state,state_at,product_id)` keysets with the limit in the selection.
A bounded page of simultaneously failing cleanup owners is a known rare case.
Projection callbacks publish catalog counts; proposal commands publish only proposal counts, so a delayed projection callback cannot overwrite a newer proposal count.
Trace context survives event folding, Jobs admission and frozen child commands.
Imports freeze each command before execution and durably advance progress and ID
mappings after its receipt, under one captured requesting identity and Jobs lease.


### Storage and read guarantees

PIM creation provenance identifies a component creation instance, using a random
token reserved durably in PIM before registration and placed atomically in
private context at registration. The catalog reservation includes the initial
schema request hash. Reuse requires the matching token and request. A replacement
component at a previously owned predictable ID is refused. Intentional PIM
attachment removal retires that instance's creation record; external repair
deletion preserves the record so a replacement still fails comparison.

Restore computes the axis key from the current compiled schema, checks that
current slot, and carries the replacement key in its restore event. Text-form
axes remain refused by current schema admission.

Saving an unchanged effective plugin configuration appends nothing. Any intent
advance whose `start_seq` differs from the registration resets that projection,
even when revision, configuration and attachment otherwise match.

A release with the same snapshot hash and already-current requested channel
publications returns the existing release ID and hash without appending or
rewriting release/publication rows. Publishing that snapshot to a changed channel
reuses the release and records the changed publication. Historical release
metadata keeps its original generation. A keyed unchanged command may create
only its replay receipt.

Superseded release snapshots (no channel currently publishes them), publication
tombstones, unreferenced obsolete schema generations and unreferenced retired
terms expire after the catalog audit window (§5.9). A zero audit window uses
the built-in 365-day window. Current channel publications protect their release
and its generation. Current/rebuilding/pending schema state protects its
required generations. Live value references, term children, pending merges and
current schema defaults protect terms. Release snapshots contain their own term
labels. Zero-count attribute usage rows are collected in bounded pages.

Authored product values, including restorable trash, and retained release
snapshots protect their media versions. Removing the last reference makes an
original collectible. The catalog owner reserves an adoption for up to 15
minutes while it awaits assignment. Collection fences eligible versions at the
catalog thread head before releasing their bytes through Uploads. Catalog
teardown drains the entire ownership ledger before reporting completion.


One owner invocation has a shared budget of 500 examined/deleted rows and visits
at most ten catalogs. Teardown reserves at most half the budget, and each
catalog receives at most 50 rows per pass. Trash and other row classes share
that catalog budget; exhausted classes rotate. Per-catalog keysets preserve
trash and archive progress across rotation. Archive candidate pages are indexed
and bounded even when every examined row is protected. Full pages request
continuation until that archive scan completes; completed scans stay complete
through continuation sweeps of the same drain cycle. The singleton reuses its
former product cursor to identify that cycle; catalog completion flags have
fixed size. Deletions reopen scans whose protections may have changed. A stable
protected-only installation eventually stops requesting continuation. Unchanged cursor values are not rewritten. Durable scan positions
may advance while traversing a multi-page installation; they have fixed size.

Durable term import seeks the next byte from its existing checkpoint, reads in
16 KiB pieces, examines at most 200 lines and consumes at most 3 MB per
batch, including whitespace-only lines, and freezes at most 200 terms or 3 MB
per command. Reads are bounded by the same byte budget. A term line is
bounded by the same 3 MB limit. Only consumed bytes enter the durable cursor;
read-ahead is discarded and reread after a retry. No batch decodes the whole
term file. The caller keeps the exported files immutable while an import is
active; changing them mid-import is an unsupported operator race. The
superseded non-durable importer is removed.

The snapshot regressions deterministically commit configuration and product
changes at the read snapshot's return boundary and before schema plugin
decoration. Both answers retain captured configuration, data and stamps.

A keyed eventful command and an eventless successful command reserve the same
receipt key under the catalog fold lock before committing either path. A pending
reservation fixes the request hash for the replay window but is not a completed
result: same-request retries may append; different requests conflict. The event
fold completes that reservation atomically with its projection changes.
Schema reference cleanup seeks `(catalog_id,attribute_id,product_id,ctx,path)`;
generated-set cleanup seeks and orders `(col,value_key,product_id)`.

### Lifecycle and bounded work

Unregistered creation reservations expire after 90 days without another matching
attempt. Preparing a matching retry renews the pending age while preserving its
token; registration confirmation clears that age permanently. Before expiry,
the retention owner checks the exact component IDs through the component contract.
Registered instances retain their provenance even if registration was interrupted
before confirmation. A single
registration call still running after its renewed 90-day lifetime is a known
operator repair race. Provenance for registered instances remains until accepted
PIM removal or catalog teardown; it is not an abandonment candidate.

Receipt admission shares the catalog fold/teardown lock, requires a live
catalog, and refuses pending catalog cleanup. Global expiry seeks reclaim receipts
including absent catalogs; their future eligibility and pending creation ages
contribute indexed deadline seeks. These bounded pages share the existing 500-row
owner budget. No write-path retention notification is introduced.

Release publication comparison seeks `(catalog_id, product_id)`; removing a channel
selects ordered products only from its currently published partial index, so each
50-row cleanup page has constant selection work as the withdrawn prefix grows.
Idle retention does not persist cycle/completion metadata alone when there are no
examined archive candidates and no prior scan position to clear. Durable scan
completion across busy multi-catalog cycles remains unchanged. Receipts are read
only from the receipt store; no event-marker receipt fallback remains.


### Permanent product subject retirement

Requires published Core >=0.3.17. Once a product's final purge event is projected,
its immutable ID is permanently unavailable to restore, commands, queued model
release batches, imports and ID reuse. Older planned writers lose the thread
head guard and rebuild against the permanent purge. The retention owner keeps
the purged tombstone as its durable address, selects an age-eligible bounded
page, closes the PIM transaction, and retires exact `p:<id>`, `r:<id>` and
`model-release:<id>` subjects through Core. Only after Core success does a new
catalog-locked PIM transaction delete those exact tombstones and advance the
feed floor. Errors and ambiguous results preserve addresses for idempotent retry.

No additional persistence or service is introduced. Each product charges four
work units (three exact Core subject seeks, including absent names, plus one
owner deletion) to the existing 500-row callback / 50-row catalog budget. Core
pages never exceed 33 products / 99 names. Only the retention owner's function
scope grants `threads.subjects.retire` on `pim.catalog`, never ordinary member or
WRITE authority. Release expiry on a live product does not retire `r:`. Reusable
term vocabulary/code subjects, shared schema and plugin subjects retain versions.

### Settings and portability rules

`list` returns at most 100 actor-readable catalog summaries and an optional
`after` offset. Follow the offset even if a page is short or empty because
catalogs with no committed generation are skipped. Ordering is by component
identity. Concurrent catalog insertion or removal may shift the offset.
`get_catalog({catalog_id})` is an exact actor-scoped summary, also available at
`GET /pim/catalogs/{id}/summary`, and supplies the settings title. Both reads take
counts, generation and rebuild status from committed catalog state.

Portable export requires ADMIN and READ. Its schema, terms and products come
from one committed catalog snapshot. Portable schema and plugin configuration
files are bounded to 4 MiB during reading, before JSON decoding. Product chunks
additionally allow at most 1,000 lines, 1 MiB per line, depth 24 and 65,536
structural entries before any row is decoded. Exports obey those chunk budgets and stream vocabulary terms
in parent-first order with a depth-bounded stack and indexed sibling seeks.
Live products seek `(level, product_id)` through a matching partial live index;
publication feeds seek `(seq, product_id)` through
`(catalog_id, channel, seq, product_id)`, including large equal-sequence groups.
