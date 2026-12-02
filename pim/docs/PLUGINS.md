<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Build a PIM plugin

A plugin is a Kickside module with its own namespace, dependencies, bindings, storage and UI. Install it in the application alongside `kickside/pim`. PIM discovers implementations of `kickside.pim:plugin` on demand and uses their `describe` results. Keep descriptions stable for an installed registry revision. PIM rechecks admission on every open and validates descriptions and tool descriptors when that revision changes. Installing a package needs no PIM source change. A catalog administrator chooses which admitted plugins to activate on each catalog.

Use [`kickside.pim:client`](../src/client.lua) to call `kickside.pim:catalog` and [`kickside.pim:types`](../src/types.lua) for its Lua types. Put plugin SQL and migrations behind the plugin's own `target_db` requirement. Bind the plugin's own router and static server requirements if it ships HTTP endpoints or web components. Each requirement targets the plugin's own entries.

## Admission and security

Bind `kickside.pim:plugin` in the plugin's namespace. Adopt the binding ID in catalog schema and use it in calls to PIM. A plugin supplies one private policy in the `kickside.pim.security:plugins` group with `contract.open` on the exact IDs of its plugin binding and the provider, type, check, scope and link bindings PIM needs to open. See the [example policy](#srcsecurity_indexyaml). An installed binding that PIM cannot open reports `plugin_not_admitted`. A missing binding reports `unknown_plugin`. Only admitted contributions can be used.

Component custody requires a separate `registry.entry`, in the same namespace as the plugin binding, with `meta.type: kickside.pim.plugin`, `meta.attachment` and `meta.binding`. Return its ID as `describe().manifest` and grant `registry.get` on that exact ID to `kickside.pim.security:attachment_custody`. The Component platform uses the manifest when PIM registers the attachment. PIM gets all discovery data and capabilities from the contract.

Define the attachment kind with `kickside.contract:component` and `kickside.contract:deletable`. Register its cleanup method with `context_required: [component_id]`. Leave callback dispatch to the platform and keep the plugin's database permissions on its own service-only policies. A projection worker retains the platform-supplied catalog identity. Its declaration can add group-free, service-only policies for its resources. Give members separate exact discovery, tool and endpoint policies through the plugin's `user_security_scope` requirement. Catalog methods run under the caller's actor and scope. Member access to the plugin still requires the relevant catalog grant for each operation.

## Contract schemas

The following shapes show required fields unless marked `?`. `object` is a JSON object, `json` is a JSON value, and `T[]` is an array. Return native errors with a kind and `details.code`. The [contract declarations](../src/_index.yaml) contain the JSON Schemas used by the runtime.

### `kickside.pim:plugin`

| Method | Request | Result |
| --- | --- | --- |
| `describe` | `{}` | [Description](#description-schema) |
| `validate_config` | `{ catalog_id: string, config: object }` | `{}` |
| `attached` | `{ catalog_id: string, attachment_id: string, generation: integer, config: object }` | `{}` |
| `detached` | `{ catalog_id: string, attachment_id: string }` | `{}` |

### Description schema

| Field | Shape and meaning |
| --- | --- |
| `interface_version` | Required integer `1`. Provider versions and check and projection revisions are independent. |
| `title` | Required nonempty display string. |
| `attachment`, `manifest` | Required attachment kind ID and Component custody entry ID. |
| `description?`, `icon?`, `category?` | Display strings. |
| `settings?` | Deployment Settings namespace. Its values supply configuration defaults only. |
| `config_schema?` | JSON Schema with root `type: object`. Omission accepts an empty configuration. |
| `requires?` | Distinct plugin binding IDs that must be active on the same catalog. |
| `schema?` | `{ template: object }` or `{ provider: string }`. A template contains declaration-shaped `aspects?` and `vocabularies?`, with attribute IDs omitted. A provider is a schema-provider binding. |
| `types?` | `{ id: string, title: string, form: string, indexes?: string[], target?: string, config_schema?: object, functions?: string }[]`. Use an existing [PIM value form](SPEC.md#23-forms). `functions` is an attribute-type binding ID. |
| `checks?` | `{ id: string, title: string, revision: positive integer }[]`. The ID is the family-check binding. |
| `scopes?` | `{ id: string, title: string, access: "read" \| "write" \| "admin", filters: { [name]: { type: "text" \| "integer", ops: string[] } } }[]`. The ID is the scope binding. |
| `link_kinds?` | `{ kind: string, title: string, binding: string }[]`. Choose a distinct kind such as `shelf.location`. PIM reserves `asset`, `component`, `product` and `term`. |
| `projections?` | `{ kind: string, input: "state" \| "events", revision: positive integer, worker: string, events?: string[] }[]`. Use IDs in the plugin binding's namespace for the unique kind and the worker function. Supply `events` only for event input. |
| `tools?` | `{ id: string, access: "read" \| "write" }[]`. IDs name real tool descriptors. |
| `ui_apps?` | `{ id: string, title: string, icon: string, page?: string, component?: string }[]`. Supply one destination. A page is a local route prefix. A component is a registered custom-element tag. |
| `packs?` | `{ id: string, title: string, ui_app: string }[]`. `ui_app` names an admitted app. |
| `placements?` | `{ slot: "panel" \| "editor" \| "link" \| "column" \| "action", tag: string, title: string, access: "read" \| "write" \| "admin", order?: integer, target?: string, type_ref?: string, kind?: string, aspects?: string[] }[]`. See [placement protocol v1](#placement-protocol-v1). |

Keep the canonical description within 65,536 bytes. Type, check, scope, app and pack IDs and link-target bindings belong to the plugin binding's namespace. The host validates shapes and seam ownership. Two admitted providers claiming a seam used by a catalog can cause `plugin_seam_conflict`. PIM uses a digest of the description to detect updates.

### `kickside.pim:schema_provider`

| Method | Request | Result |
| --- | --- | --- |
| `resolve` | `{ catalog_id: string, plugin: string, config: object, current?: { fragment: object, version?: string, digest: string } }` | `{ fragment: object, version?: string }` |

Resolve against the effective configuration as the caller. The schema command validates the fragment and stores `{ fragment, version?, digest }` on that catalog's membership entry. An administrator names the plugin again in a schema plan or apply to adopt a new fragment. A provider failure leaves the stored copy readable. The first owner of an aspect namespace or vocabulary code retains that name across generations, including across removal. Families adopt contributed aspects like other aspects. Attributes retain their IDs by code across fragment updates. Export carries the stored fragment, and import resolves the source again on the target.

Planning or applying a change of owner returns `schema_owner_changed` with `kind` (`aspect` or `vocabulary`), `name`, `previous_owner` and `proposed_owner`. The literal `catalog` identifies catalog-owned names. When a stored compiled schema predates the ownership map, PIM recovers owners from its stored declaration and plugin fragments.

### `kickside.pim:attribute_type`

| Method | Request | Result |
| --- | --- | --- |
| `normalize` | `{ config: object, values: json[] }` | `{ results: ({ value: json } \| { error: string })[] }` |
| `validate` | `{ config: object, values: json[] }` | `{ results: { findings: { message: string, code?: string }[] }[] }` |

Return one result per input in the same order. The PIM form owns the representation, key and order. Normalization refines a valid form value and validation reports per-value findings. Both run as pure, batched functions in prepare. Refusals invalidate the corresponding items. A failed or malformed provider call fails the command before append. The fold and rebuild consume accepted values, and catalog import can replay previously accepted values without calling value functions.

### `kickside.pim:family_check`

| Method | Request | Result |
| --- | --- | --- |
| `run` | `{ config: object, view: object, product: { product_id: string, sku: string, family: string, level: integer }, previous_status?: Status, proposed_status?: Status }` | `{ findings: Finding[] }` |

`Status` is `draft`, `active` or `archived`. A finding requires `message: string` and can carry `code`, `attribute`, `context`, `holder`, `product_id`, `set`, `check`, `channel` as strings and `version` as an integer. Keep results within 8 KiB. A check receives the remaining command or job budget. Exhausting that budget returns retryable `TIMEOUT` with `details.code = check_timeout`. The view contains resolved members of the check's declared `reads`, by attribute code and context.

A family adopts a check with `{ check, reads, cost?, config?, enforce? }`. Interactive findings are stamped into write events. Deferred checks or revision changes can re-stamp products through a host job. Use `enforce: write` only for interactive checks over attributes owned at one level. The write-enforced call receives the candidate status, including when unchanged, and the previous status except on creation. Readiness calls omit both. Enforcement runs in prepare for apply, propose and decide. Restore and catalog import replay accepted values.

### `kickside.pim:scope`

| Method | Request | Result |
| --- | --- | --- |
| `match` | `{ catalog_id: string, stamp: { as_of: integer, generation: integer }, params: object, after?: string, limit: integer }` | `{ ids: string[], after?: string }` |

Catalog schema adopts the scope ID. A query uses `scopes: [{ id, where? }]` where `where` maps each filter name to operators and operands, for example `{ bin: { eq: "A-12" } }`. PIM checks the scope's access and filter types. Supported operators are `eq`, `in`, `lt`, `lte`, `gt` and `gte`; list operands belong to `in`. Combine filters with AND. Empty parameters request unfiltered membership. Query the plugin's own indexed rows and return distinct IDs in stable page order, at most `limit` (1–200). Reuse the same stamp and parameters on continuation and omit `after` on the last page.

PIM intersects the complete candidate set with its own catalog filters before sorting and paging. A scope exceeding 5,000 candidates fails with `scope_too_broad`. Lost catalog access or a provider error fails the query. A changed catalog snapshot fails with retryable `scope_snapshot_changed`.

### `kickside.pim:link_target`

| Method | Request | Result |
| --- | --- | --- |
| `resolve` | `{ catalog_id: string, ids: string[] }` | `{ ids: string[] }` |
| `describe` | `{ catalog_id: string, ids: string[] }` | `{ targets: { [id]: { label: string, data?: object } } }` |

Return existing, visible IDs as the caller. An omitted ID in `resolve` yields an `invalid_reference` finding for the affected item. A release embeds descriptions in `snapshot.links["kind:id"]`. Include only labels and data suitable for all catalog readers of that release. A missing description leaves the live reference intact. Use a type with `form: "ref"` and the described target kind. Product writes use `{ ref: [kind, id] }`.

### `kickside.pim:catalog` for plugin services and workers

| Method | Request | Result |
| --- | --- | --- |
| `plugin_context` | `{ catalog_id?: string, plugin: string }` | `{ attachment_id?: string, config: object, lifecycle: object, projections: object, retention: { event_days: integer } }` |
| `plugin_feed` | `{ catalog_id: string, plugin: string, kind: string, token?: string }` | `{ attachment_id: string, config: object, bootstrap: boolean, gap?: { floor: integer }, changes: ChangeItem[], token: string, done: boolean }` |

These are contract-only methods. They require catalog READ and active membership, with `plugin_inactive` for an inactive plugin. Prefer an explicit catalog ID. Check every addressed record against that catalog and require WRITE or ADMIN separately when the operation needs it. `plugin_context` provides stored effective configuration and per-kind progress (`last_seq`, `status`, `parked`, `bootstrapping`, `error?`). Fail a service operation when its required catalog fields or attachment are unavailable. Use `apply` as a catalog writer or a registered source to change PIM products.

## Lifecycle and guarantees

1. **Install and plan.** Use `schema_options` to inspect available seams and plugin problems. Plan and apply `plugins: [{ use: "<binding id>" }]` as catalog ADMIN. Omitted entries stay active. Initial configuration comes from `plugin_configs` keyed by binding ID. PIM overlays catalog values on deployment defaults, validates the effective object against `config_schema`, then calls `validate_config`. Keep credentials in an attachment or a connection. Password and write-only properties are refused throughout the config schema, including referenced definitions.
2. **Activate.** PIM records the desired state atomically with the schema change. The job registers the owned attachment, calls `attached` under the catalog's execution identity, then registers projections. `attached` can run again on updated configuration, package reconciliation or a resumed job. Make it idempotent for the attachment ID. PIM reports lifecycle and projection progress in `get_schema`.
3. **Update.** Use `configure_plugin { catalog_id, plugin, config, reset? }` to replace the effective configuration or reset the projection at a new catalog event. Changed deployment defaults take effect on the next configuration command. PIM checks for changed descriptions on catalog commands and at boot and schedules reconciliation when it finds a change. Commands return errors when the update check cannot run. Reads report `stale` without scheduling writes. Bump projection revisions when rebuilding the plugin's projection is required and check revisions when findings need re-evaluation. Re-adopt a schema source through a schema apply.
4. **Detach.** Remove membership with `remove.plugins` and update dependent checks, scopes, fields and families in the same reviewed schema change. PIM refuses removal while another active plugin requires it or the resulting schema still uses its seams. The lifecycle job removes projections, calls `detached`, then requests Component deletion. Make both callbacks idempotent and leave a bounded cleanup path for owned rows. When the attachment deletion binding is missing, cleanup stays pending and Jobs records a retryable failure. Restore the package to finish cleanup. The attachment's deletable also owns cleanup on catalog teardown.

Plugin discovery returns an error if it cannot write a validated description to the cache.

A PIM `apply` commits accepted item changes and their catalog facts atomically. Rejected items still have individual outcomes. The plugin's operational writes commit in its own store. PIM's fold builds from committed facts and its own rows, including stamped check findings and schema copies. A failed plugin worker is isolated to its cursor. Catalog READ still governs catalog state and feed visibility.

### State and event projections

Declare a `function.lua` with `meta.type: projection.worker` and surface its function ID as `projections[].worker`. PIM supplies the native worker reference and registers the kind under `kickside.pim.plugin:<binding id>`. Registration begins at the causing event, even for a state worker. If a registration point has been pruned, `configure_plugin` with `reset: true` creates a fresh starting fact.

For `input: state`, call `plugin_feed` once per invocation with the previous token from the projection body. Omit it to bootstrap from current durable records. PIM serves at most 200 changes per page. Each change contains `product_id`, `op` (`upsert` or `delete`), `updated_seq`, `sku`, `family`, `root_id`, `level`, `status`, `version`, optional `parent_id`, and optional resolved `values` and referenced `terms`. Descendants with changed resolved values and updated term labels also flow through the feed. Deletes represent trashed or purged products.

On a `gap`, clear the replica and apply the supplied replacement page in one transaction. Treat the token as opaque and return it in the body only after committing the page. Make writes safe to replay if the database commit succeeds before the cursor checkpoint. Ordinary bootstrap continuations keep their earlier pages. When `done` is true the feed has reached the sampled thread head with no rebuild or remaining page. Return `{ body, last_seq }` with `range.to_seq` only then. Use `range.from_seq - 1` while paging. See the [state worker](#srcbindingstocklua) for the complete callback.

For `input: events`, list the event types the worker consumes. Core delivers bounded native batches from the registration point. Use `plugin_context` for lifecycle and config. Choose the state feed for a replica that must include records predating activation.

### Plugin events and automation ports

Publish plugin events on the plugin attachment's own thread. Declare a `kickside.core.threads.event` schema with `meta.output_kind` naming the attachment binding. List the event in the binding's `meta.events.output` with `system_only: true`. Grant only the publishing function `threads.output.publish` on the exact event type. After the plugin transaction commits, use `kickside.core:threads` and `emit` with the attachment ID as `component_id`. If a publishing actor can write the catalog but lacks access to provision the root attachment thread, provision it in the plugin's `attached` callback with `ensure_thread` and publish with `append_event` against the attachment ID. Use a durable pending marker and a stable external identity for replay. Declare a plugin-event projection on the attachment binding if the plugin needs one. Set an event retention window there.

A standalone `kickside.automation.port` names the event and sets `binding` to the attachment kind. Configure the `thread_id` picker with the attachment's class, and expose exact discovery permissions for the port and event schema. Read catalog state through PIM's feed.

### Tools, UI apps and optional capabilities

Register plugin tools with their own schemas and access policies. PIM's working trait contributes both read and write tools and its readonly trait contributes tools declared `read`. With a catalog in the trait context, the caller needs catalog READ and the plugin must be active there. The admin trait contributes no plugin tools. Dynamic contributions are available through trait compilation. The platform MCP server expands static trait tools only. A tool still uses the caller's scope and checks the operation it performs.

A catalog shell provider lists its app and optional packs in `describe`. The shell app can be a local page prefix, to which the renderer appends the encoded catalog ID, or a web component that receives `catalog-id`. Catalog creation can select a pack or an explicit `ui_app`. An explicit app wins. Catalog ADMIN can change the app through `update`, including clearing it with an empty string. PIM validates against admitted providers.

For an optional capability between plugins, the capability owner declares a contract and a provider policy group. Each provider joins that group with `contract.open` on its exact binding and marks a default binding `default: true`. A consumer declares an optional dependency, carries that group in its call frame, and uses `contract.get(id):open()` without a binding ID. Treat absence of the contract or a default binding as feature off. A revoked provider grant also makes the capability unavailable. Propagate unrelated errors.

## Placement protocol v1

The shell reads active, admitted placements from `get_schema.plugins[].placements`. It selects the appropriate slot and target, applies the access and aspect filters, orders by `order`, and mounts the registered `view.component` by `tag`. Specify `type_ref` for an editor and `kind` for a link widget. These are renderer requirements. Shipping the placement through PIM does not deploy the consumer shell.

| Slot | Inputs | Events |
| --- | --- | --- |
| Product panel (`target: product`) | `catalog-id`, `product-id`, `family` | None required |
| Editor | `catalog-id`, JSON `value`, JSON `config`, JSON `context`, `cardinality`, `readonly` | `change` with `detail.value` |
| Link picker | `catalog-id`, `kind`, JSON `value`, JSON `context`, `cardinality`, `readonly` | `change` with `detail.value` in ref form |
| Link detail | `catalog-id`, `kind`, `target` (entity ID) | None required |
| Column | `catalog-id`, `product-id`, JSON `product-ids` for the visible page, `revision` for invalidation | None required |
| Action (`target: catalog`, `product` or `selection`) | `catalog-id`, JSON `product-ids`, `target` | `done` after a successful change, for shell refresh |

For the `link` slot, use the `picker` or `detail` target to distinguish the two roles. Value events carry decoded values, with a list for repeated cardinality. Emit custom events from the widget with bubbling and composed enabled. Respect readonly mode. Fit the assigned panel, field, cell, or action area. Columns share one bounded read for the visible ID batch per catalog and revision. All widget reads and writes enforce authorization in the backend.

## Boundaries

- Keep direct access to PIM SQL, private Lua, job handlers, registry internals and projection state outside the plugin API.
- Use the catalog contract for product writes. Plugin hooks cannot append PIM facts, join its transactions, intercept commands or participate in its fold.
- Use a bound scope over plugin-owned data. SQL fragments, custom columns on PIM tables and DDL driven by registry entries are outside the extension model.
- Keep secrets, high-churn operational state and plugin-owned upload lifetimes in their owners. PIM's built-in asset kind remains responsible for catalog product media.
- Use explicit commands and the durable feed for lifecycle changes. Keep per-read callbacks, purge hooks and arbitrary realtime state interception out of the host.

## Example shelf module

The file blocks below reproduce [the installed shelf module](../test/plugins/example-shelf/). The [harness dependency](../test/src/_index.yaml) supplies the database and static server, and the [workspace replacement](../test/.wippy.yaml) installs the local package. To activate it, apply a schema with `plugins: [{ use: "example.shelf.binding:plugin" }]`, adopt the `shelf` aspect in a family and add the `example.shelf.binding:stocked` scope. The [integration test](../test/src/example_shelf_test.lua) shows the complete declaration and exercise. Run `make -C pim check test` from the components checkout.

### `wippy.yaml`

Packages the module and embeds the widget assets.

<!-- example: wippy.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
organization: example
module: shelf
type: plugin
description: PIM shelf plugin example.
license: LicenseRef-KickSide-Community-1.0
embed: [example.shelf.ui:ui_fs]
```

### `src/_index.yaml`

Declares dependencies and host-supplied requirements.

<!-- example: src/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf
entries:
  - name: definition
    kind: ns.definition
    meta: { title: Shelf example }

  - name: dep.pim
    kind: ns.dependency
    version: "*"
    component: kickside/pim

  - name: dep.core
    kind: ns.dependency
    version: "*"
    component: kickside/core

  - name: dep.contract
    kind: ns.dependency
    version: "*"
    component: kickside/contract

  - name: dep.migration
    kind: ns.dependency
    version: "*"
    component: wippy/migration

  - name: target_db
    kind: ns.requirement
    meta: { value_kind: db.sql }
    targets:
      - { entry: example.shelf.migrations:01_shelf, path: .meta.target_db }
      - { entry: example.shelf.persist:config, path: .meta.db_id }
      - { entry: example.shelf.security:storage, path: .policy.resources }

  - name: ui_server
    kind: ns.requirement
    meta: { value_kind: http.service }
    targets:
      - { entry: example.shelf.ui:ui_static, path: .meta.server }
```

### `src/security/_index.yaml`

Grants exact plugin admission, custody, callback and member permissions.

<!-- example: src/security/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.security
entries:
  - name: pim_plugin
    kind: security.policy
    meta: { private: true }
    groups: [kickside.pim.security:plugins]
    policy:
      resources: [example.shelf.binding:plugin, example.shelf.binding:bin_type, example.shelf.binding:bin_check, example.shelf.binding:stocked, example.shelf.binding:location]
      actions: [contract.open]
      effect: allow

  - name: attachment_custody
    kind: security.policy
    meta: { private: true }
    groups: [kickside.pim.security:attachment_custody]
    policy:
      resources: [example.shelf.binding:plugin_manifest]
      actions: [registry.get]
      effect: allow

  - name: storage
    kind: security.policy
    meta: { private: true, service_only: true }
    policy:
      resources: []
      actions: [db.get]
      effect: allow

  - name: storage_config
    kind: security.policy
    meta: { private: true, service_only: true }
    policy:
      resources: [example.shelf.persist:config]
      actions: [registry.get]
      effect: allow

  - name: module_access
    kind: security.policy
    meta: { title: Shelf example, surface: example.shelf, intent: module_access }
    groups: []
    policy:
      resources: [example.shelf.binding:attachment, example.shelf.ui:panel, example.shelf.traits:stocked_products]
      actions: [registry.get, registry.find]
      effect: allow

  - name: tool_access
    kind: security.policy
    meta: { title: Shelf tool, surface: example.shelf, intent: tool_access }
    groups: []
    policy:
      resources: [example.shelf.traits:stocked_products]
      actions: [registry.get, registry.find, funcs.call]
      effect: allow

  - name: user_security_scope
    kind: ns.requirement
    default: kickside.security.groups:members
    meta: { value_kind: security.scope }
    targets:
      - { entry: example.shelf.security:module_access, path: .groups += }
      - { entry: example.shelf.security:tool_access, path: .groups += }
```

### `src/binding/_index.yaml`

Binds the host contracts and declares the owned attachment and worker.

<!-- example: src/binding/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.binding
entries:
  - name: plugin_manifest
    kind: registry.entry
    meta: { type: kickside.pim.plugin, attachment: 'example.shelf.binding:attachment', binding: 'example.shelf.binding:plugin' }

  - name: plugin
    kind: contract.binding
    contracts:
      - contract: kickside.pim:plugin
        methods:
          describe: example.shelf.binding:describe
          validate_config: example.shelf.binding:validate_config
          attached: example.shelf.binding:attached
          detached: example.shelf.binding:detached

  - name: attachment
    kind: contract.binding
    meta: { class: [example_shelf], placement: { parents: [root], fixed: true } }
    contracts:
      - contract: kickside.contract:component
        methods: { get_status: 'kickside.core.threads:thread_status' }
      - contract: kickside.contract:deletable
        context_required: [component_id]
        methods: { delete: 'example.shelf.binding:delete' }

  - name: bin_type
    kind: contract.binding
    contracts:
      - contract: kickside.pim:attribute_type
        methods: { normalize: 'example.shelf.domain:normalize', validate: 'example.shelf.domain:validate' }

  - name: bin_check
    kind: contract.binding
    contracts:
      - contract: kickside.pim:family_check
        methods: { run: 'example.shelf.domain:check' }

  - name: stocked
    kind: contract.binding
    contracts:
      - contract: kickside.pim:scope
        methods: { match: 'example.shelf.binding:match' }

  - name: location
    kind: contract.binding
    contracts:
      - contract: kickside.pim:link_target
        methods: { resolve: 'example.shelf.binding:resolve_location', describe: 'example.shelf.binding:describe_location' }

  - name: describe
    kind: function.lua
    source: file://plugin.lua
    method: describe

  - name: validate_config
    kind: function.lua
    source: file://plugin.lua
    method: validate_config

  - name: attached
    kind: function.lua
    source: file://lifecycle.lua
    method: attached
    modules: [ctx]
    imports: { store: 'example.shelf.persist:store' }
    security:
      policies: [example.shelf.security:storage, example.shelf.security:storage_config]

  - name: detached
    kind: function.lua
    source: file://lifecycle.lua
    method: detached
    modules: [ctx]
    imports: { store: 'example.shelf.persist:store' }
    security:
      policies: [example.shelf.security:storage, example.shelf.security:storage_config]

  - name: delete
    kind: function.lua
    source: file://lifecycle.lua
    method: delete
    modules: [ctx]
    imports: { store: 'example.shelf.persist:store' }
    security:
      policies: [example.shelf.security:storage, example.shelf.security:storage_config]

  - name: match
    kind: function.lua
    source: file://scope.lua
    method: match
    imports: { store: 'example.shelf.persist:store', types: 'kickside.pim:types' }
    security:
      policies: [example.shelf.security:storage, example.shelf.security:storage_config]

  - name: resolve_location
    kind: function.lua
    source: file://location.lua
    method: resolve

  - name: describe_location
    kind: function.lua
    source: file://location.lua
    method: describe

  - name: stock_worker
    kind: function.lua
    meta: { type: projection.worker }
    source: file://stock.lua
    method: run
    imports: { client: 'kickside.pim:client', store: 'example.shelf.persist:store' }
    security:
      policies: [example.shelf.security:storage, example.shelf.security:storage_config]
```

### `src/binding/plugin.lua`

Describes the shelf capabilities and validates its empty catalog configuration.

<!-- example: src/binding/plugin.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe()
    return {
        interface_version = 1,
        title = "Shelf example",
        manifest = "example.shelf.binding:plugin_manifest",
        attachment = "example.shelf.binding:attachment",
        config_schema = { type = "object", additionalProperties = false },
        schema = { template = { aspects = { { namespace = "shelf", attributes = {
            { code = "bin", type = "example.shelf.binding:bin", index = "key" },
            { code = "location", type = "example.shelf.binding:location_ref" },
        } } } } },
        types = {
            { id = "example.shelf.binding:bin", title = "Shelf bin", form = "text",
                indexes = { "none", "key" }, functions = "example.shelf.binding:bin_type" },
            { id = "example.shelf.binding:location_ref", title = "Shelf location", form = "ref",
                target = "shelf.location" },
        },
        checks = { { id = "example.shelf.binding:bin_check", title = "Product has a bin", revision = 1 } },
        scopes = { { id = "example.shelf.binding:stocked", title = "Shelved products", access = "read",
            filters = { bin = { type = "text", ops = { "eq" } } } } },
        link_kinds = { { kind = "shelf.location", title = "Shelf location", binding = "example.shelf.binding:location" } },
        projections = { { kind = "example.shelf.binding:stock", input = "state", revision = 1, worker = "example.shelf.binding:stock_worker" } },
        tools = { { id = "example.shelf.traits:stocked_products", access = "read" } },
        placements = { { slot = "panel", tag = "example-shelf-panel", title = "Shelf location", access = "read", target = "product" } },
    }
end

return { describe = describe, validate_config = function() return {} end }
```

### `src/domain/_index.yaml`

Registers pure type and check functions.

<!-- example: src/domain/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.domain
entries:
  - name: normalize
    kind: function.lua
    source: file://shelf.lua
    method: normalize
    imports: { types: 'kickside.pim:types' }

  - name: validate
    kind: function.lua
    source: file://shelf.lua
    method: validate
    imports: { types: 'kickside.pim:types' }

  - name: check
    kind: function.lua
    source: file://shelf.lua
    method: check
    imports: { types: 'kickside.pim:types' }
```

### `src/domain/shelf.lua`

Normalizes bins and supplies family findings.

<!-- example: src/domain/shelf.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local types = require("types")
local M = {}

function M.normalize(input: types.TypeFunctionRequest): types.NormalizeResult
    local results: { types.Normalized } = {}
    for i, value in ipairs(input.values) do
        if type(value) == "string" then
            results[i] = { value = value:match("^%s*(.-)%s*$"):upper() }
        else
            results[i] = { error = "Enter the bin as text." }
        end
    end
    return { results = results }
end

function M.validate(input: types.TypeFunctionRequest): types.ValidateResult
    local results: { { findings: { types.TypeFinding } } } = {}
    for i, value in ipairs(input.values) do
        local valid = type(value) == "string" and value:match("^[A-Z]+%-%d+$")
        results[i] = { findings = valid and {} or {
            { code = "shelf_bin_format", message = "Use a bin code such as A-12." },
        } }
    end
    return { results = results }
end

function M.check(input: types.CheckInput): types.CheckResult
    local bin = input.view["shelf.bin"]
    if bin and bin[""] then return { findings = {} } end
    return { findings = { { code = "shelf_bin_missing", attribute = "shelf.bin", message = "Assign a shelf bin." } } }
end

return M
```

### `src/binding/location.lua`

Resolves the example location and supplies its release label.

<!-- example: src/binding/location.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
type Request = { catalog_id: string, ids: { string } }
local LOCATIONS = { main = "Main stockroom" }

local function resolve(input: Request)
    local ids: { string } = {}
    for _, id in ipairs(input.ids) do
        if LOCATIONS[id] then ids[#ids + 1] = id end
    end
    return { ids = ids }
end

local function describe(input: Request)
    local targets: { [string]: { label: string } } = {}
    for _, id in ipairs(resolve(input).ids) do
        targets[id] = { label = LOCATIONS[id] }
    end
    return { targets = targets }
end

return { resolve = resolve, describe = describe }
```

### `src/migrations/_index.yaml`

Registers the single shelf migration.

<!-- example: src/migrations/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.migrations
entries:
  - name: 01_shelf
    kind: function.lua
    meta: { type: migration, tags: [example_shelf], timestamp: "2026-11-26T00:00:00Z" }
    source: file://01_shelf.lua
    method: migrate
    imports: { migration: 'wippy.migration:migration' }
```

### `src/migrations/01_shelf.lua`

Creates and indexes shelf-owned rows.

<!-- example: src/migrations/01_shelf.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function create(db)
    assert(db:execute([[CREATE TABLE example_shelf_attachments (
        attachment_id text PRIMARY KEY, catalog_id text NOT NULL)]]))
    assert(db:execute([[CREATE TABLE example_shelf_stock (
        catalog_id text NOT NULL, product_id text NOT NULL, bin text NOT NULL,
        attachment_id text NOT NULL REFERENCES example_shelf_attachments(attachment_id),
        PRIMARY KEY (catalog_id, product_id))]]))
    assert(db:execute("CREATE INDEX example_shelf_stock_bin ON example_shelf_stock(catalog_id, bin, product_id)"))
    assert(db:execute("CREATE INDEX example_shelf_stock_attachment ON example_shelf_stock(attachment_id)"))
end

local function drop(db)
    assert(db:execute("DROP TABLE example_shelf_stock"))
    assert(db:execute("DROP TABLE example_shelf_attachments"))
end

return require("migration").define(function()
    migration("01 shelf", function()
        database("sqlite", function()
            up(create)
            down(drop)
        end)
        database("postgres", function()
            up(create)
            down(drop)
        end)
    end)
end)
```

### `src/persist/_index.yaml`

Registers the store and its database configuration.

<!-- example: src/persist/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.persist
entries:
  - name: config
    kind: registry.entry
    meta: { private: true, db_id: "" }

  - name: store
    kind: library.lua
    source: file://store.lua
    modules: [registry, sql]
    imports:
      types: kickside.pim:types
      error_envelope: kickside.contract:error_envelope
```

### `src/persist/store.lua`

Owns shelf SQL for attachment, projection and bounded scope reads.

<!-- example: src/persist/store.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local registry = require("registry")
local sql = require("sql")
local types = require("types")
local error_envelope = require("error_envelope")
local M = {}

type DB = sql.DB
type Executor = DB | sql.Transaction
M.DB = DB

function M.with_db<T>(run: (sql.DB) -> (T?, error?)): (T?, error?)
    local config, config_err = registry.get("example.shelf.persist:config")
    if config_err then return nil, error_envelope.wrap(config_err, "Read Shelf database configuration", { code = "shelf_database_unavailable" }) end
    local id = config and config.meta and config.meta.db_id
    if type(id) ~= "string" or id == "" then
        return nil, errors.new({ kind = errors.UNAVAILABLE, message = "Shelf database is missing",
            details = { code = "shelf_database_unavailable" } })
    end
    local db, open_err = sql.get(id)
    if open_err then return nil, error_envelope.wrap(open_err, "Open Shelf database", { code = "shelf_database_unavailable" }) end
    local value, err = run(db)
    local _, release_err = db:release()
    local failure = err or release_err
    if failure then return nil, error_envelope.wrap(failure, "Shelf storage operation", { code = "shelf_storage_failed" }) end
    return value, nil
end

function M.attach(db: Executor, catalog_id: string, attachment_id: string): ({}?, error?)
    local _, err = db:execute([[INSERT INTO example_shelf_attachments (catalog_id, attachment_id)
        VALUES ($1, $2) ON CONFLICT (attachment_id) DO NOTHING]], { catalog_id, attachment_id })
    if err then return nil, err end
    return {}, nil
end

function M.clear(db: Executor, attachment_id: string): ({}?, error?)
    local _, err = db:execute("DELETE FROM example_shelf_stock WHERE attachment_id=$1", { attachment_id })
    if err then return nil, err end
    return {}, nil
end

function M.remove(db: Executor, attachment_id: string): (integer?, error?)
    local result, err = db:execute("DELETE FROM example_shelf_attachments WHERE attachment_id=$1", { attachment_id })
    if err or not result then return nil, err end
    return result.rows_affected, nil
end

function M.apply_page(db: Executor, catalog_id: string, page: types.PluginFeed, reset: boolean): (boolean?, error?)
    if reset then
        local _, err = M.clear(db, page.attachment_id)
        if err then return nil, err end
    end
    for _, change in ipairs(page.changes) do
        local values = change.values and change.values["shelf.bin"]
        local bin = values and values[""]
        local _, err
        if change.op == "upsert" and type(bin) == "string" then
            _, err = db:execute([[INSERT INTO example_shelf_stock (catalog_id, product_id, bin, attachment_id)
                VALUES ($1, $2, $3, $4) ON CONFLICT (catalog_id, product_id)
                DO UPDATE SET bin=excluded.bin, attachment_id=excluded.attachment_id]],
                { catalog_id, change.product_id, bin, page.attachment_id })
        else
            _, err = db:execute([[DELETE FROM example_shelf_stock
                WHERE catalog_id=$1 AND product_id=$2 AND attachment_id=$3]],
                { catalog_id, change.product_id, page.attachment_id })
        end
        if err then return nil, err end
    end
    return true, nil
end

function M.match(db: Executor, request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    local bin = request.params.bin and request.params.bin.eq
    local after = request.after or ""
    local rows, err
    if bin then
        rows, err = db:query([[SELECT product_id FROM example_shelf_stock
            WHERE catalog_id=$1 AND bin=$2 AND product_id>$3 ORDER BY product_id LIMIT $4]],
            { request.catalog_id, bin, after, request.limit + 1 })
    else
        rows, err = db:query([[SELECT product_id FROM example_shelf_stock
            WHERE catalog_id=$1 AND product_id>$2 ORDER BY product_id LIMIT $3]],
            { request.catalog_id, after, request.limit + 1 })
    end
    if err or not rows then return nil, err end
    local ids: { string } = {}
    for i = 1, math.min(#rows, request.limit) do ids[i] = rows[i].product_id :: string end
    return { ids = ids, after = #rows > request.limit and ids[#ids] or nil }, nil
end

return M
```

### `src/binding/lifecycle.lua`

Initializes an attachment, clears its replica, and cleans up on Component deletion.

<!-- example: src/binding/lifecycle.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local store = require("store")

type Attachment = { catalog_id: string, attachment_id: string }

local function attached(input: Attachment)
    return store.with_db(function(db)
        return store.attach(db, input.catalog_id, input.attachment_id)
    end)
end

local function detached(input: Attachment)
    return store.with_db(function(db)
        return store.clear(db, input.attachment_id)
    end)
end

local function delete()
    local id = ctx.get("component_id") :: string
    local removed, err = store.with_db(function(db)
        return store.remove(db, id)
    end)
    if err then return nil, err end
    return { success = true, deleted = removed }
end

return { attached = attached, detached = detached, delete = delete }
```

### `src/binding/scope.lua`

Matches products in shelf stock for the requested catalog and page.

<!-- example: src/binding/scope.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local store = require("store")
local types = require("types")

local function match(request: types.ScopeMatchRequest): (types.ScopeMatchResult?, error?)
    return store.with_db(function(db)
        return store.match(db, request)
    end)
end

return { match = match }
```

### `src/binding/stock.lua`

Reads one feed page, commits the shelf replica, then checkpoints the opaque token.

<!-- example: src/binding/stock.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")
local store = require("store")

type Body = { token: string? }
type Input = {
    thread_id: string,
    projection: { body: Body },
    range: { from_seq: integer, to_seq: integer },
}

local function run(input: Input): ({ body: Body, last_seq: integer }?, error?)
    local catalog, open_err = client.open()
    if open_err or not catalog then return nil, open_err end
    local body = input.projection.body
    local page, feed_err = catalog:plugin_feed({
        catalog_id = input.thread_id, plugin = "example.shelf.binding:plugin",
        kind = "example.shelf.binding:stock", token = body.token,
    })
    if feed_err or not page then return nil, feed_err end

    local _, err = store.with_db(function(db: store.DB)
        local tx, begin_err = db:begin()
        if begin_err or not tx then return nil, begin_err end
        local _, write_err = store.apply_page(tx, input.thread_id, page, body.token == nil or page.gap ~= nil)
        if write_err then
            tx:rollback()
            return nil, write_err
        end
        return tx:commit()
    end)
    if err then return nil, err end

    body.token = page.token
    return { body = body, last_seq = page.done and input.range.to_seq or input.range.from_seq - 1 }, nil
end

return { run = run }
```

### `src/traits/_index.yaml`

Declares the member-facing query tool.

<!-- example: src/traits/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.traits
entries:
  - name: stocked_products
    kind: function.lua
    source: file://stocked_products.lua
    method: run
    imports: { client: 'kickside.pim:client' }
    meta:
      type: tool
      title: Shelved products
      llm_alias: ShelfStockedProducts
      description: List products assigned to a shelf bin in a readable catalog with Shelf active.
      input_schema: |
        {"type":"object","required":["catalog_id","bin"],"additionalProperties":false,"properties":{
          "catalog_id":{"type":"string","description":"Catalog with the Shelf plugin active."},
          "bin":{"type":"string","description":"Normalized shelf bin code, for example A-12."}}}
      output_schema: '{"type":"object","required":["items"],"properties":{"items":{"type":"array","items":{"type":"object"}}}}'
      mcp: { required_scopes: [state.read] }
```

### `src/traits/stocked_products.lua`

Calls the typed catalog client with the shelf scope under the caller.

<!-- example: src/traits/stocked_products.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local client = require("client")

local function run(request: { catalog_id: string, bin: string })
    local catalog, open_err = client.open()
    if open_err or not catalog then return nil, open_err end
    local _, context_err = catalog:plugin_context({ catalog_id = request.catalog_id, plugin = "example.shelf.binding:plugin" })
    if context_err then return nil, context_err end
    local page, err = catalog:query({ catalog_id = request.catalog_id,
        scopes = { { id = "example.shelf.binding:stocked", where = { bin = { eq = request.bin } } } } })
    if err or not page then return nil, err end
    return { items = page.items }, nil
end

return { run = run }
```

### `src/ui/_index.yaml`

Registers the panel tag and its static bundle.

<!-- example: src/ui/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: "1.0"
namespace: example.shelf.ui
entries:
  - name: ui_fs
    kind: fs.directory
    directory: ./src/ui
    auto_init: true

  - name: ui_static
    kind: http.static
    path: /example-shelf
    fs: example.shelf.ui:ui_fs
    options: { mime_types: { .js: application/javascript } }

  - name: panel
    kind: registry.entry
    meta:
      type: view.component
      title: Shelf location
      announced: true
      auto_register: true
      tag_name: example-shelf-panel
      base_path: example-shelf
      entry_point: panel.js
    props:
      type: object
      properties:
        catalog-id: { type: string }
        product-id: { type: string }
        family: { type: string }
```

### `src/ui/panel.js`

Renders the product’s bin through the caller-scoped product endpoint.

<!-- example: src/ui/panel.js -->
```js
// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { api } from '@wippy-fe/proxy'

class ShelfPanel extends HTMLElement {
  static observedAttributes = ['catalog-id', 'product-id']
  #revision = 0

  connectedCallback() {
    return this.#load()
  }

  attributeChangedCallback() {
    if (this.isConnected) void this.#load()
  }

  async #load() {
    const revision = ++this.#revision
    const catalog = this.getAttribute('catalog-id')
    const product = this.getAttribute('product-id')
    if (!catalog || !product) {
      this.textContent = ''
      return
    }
    this.textContent = 'Loading shelf bin…'
    try {
      const { data } = await api.get(`/api/v1/pim/catalogs/${encodeURIComponent(catalog)}/product`, { params: { id: product } })
      if (data.success === false) throw new Error(data.message)
      const bin = data.data.values['shelf.bin']?.value
      if (this.isConnected && revision === this.#revision) {
        this.textContent = bin ? `Shelf bin ${bin}` : 'No shelf bin assigned'
      }
    } catch {
      if (this.isConnected && revision === this.#revision) this.textContent = 'Could not load shelf bin'
    }
  }
}

customElements.define('example-shelf-panel', ShelfPanel)
```
