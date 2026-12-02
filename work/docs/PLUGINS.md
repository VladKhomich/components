<!-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0 -->
# Building a Work plugin

A Work plugin is an independently installed module. Work owns boards, their schema and item events, the attachment lifecycle, and the host contracts. Your module owns its bindings, database tables, projections, tools, routes, component assets, and cleanup. Import `kickside.work:client` and `kickside.work:types` for Work reads and writes. Bind the Work extension contracts you need under your own namespace. The application supplying your dependencies chooses the concrete database, router, and member scope. [Work contract definitions](../src/_index.yaml) · [Work client](../src/client.lua) · [Public types](../src/types.lua)

## Contracts

The following signatures describe the request and result shapes. A question mark marks an optional member. `ReadStamp` is `{as_of: integer, generation: integer}`, the committed board position and schema generation. Treat both values as part of the snapshot. Native errors carry a kind and a stable `details.code`. [Generated JSON schemas](../src/_index.yaml) · [Schema sources](../contract-sources/vocabulary.json)

- **`kickside.work:plugin` / `describe`** takes an empty object and returns the description below.
- **`kickside.work:plugin` / `validate_config`** takes the effective config object and returns boolean acceptance or a native error.
- **`kickside.work:plugin` / `attached`** takes `{board_id, attachment_id, config}` and returns boolean acceptance after initialization.
- **`kickside.work:plugin` / `detached`** takes `{board_id, attachment_id}` and returns boolean acceptance after fencing the attachment.
- **`kickside.work:schema_provider` / `resolve`** takes `{board_id, plugin, config, current?, trace_context?}` and returns `{fragment, version?}`.
- **`kickside.work:guard` / `evaluate`** takes `{config, actor: {id?, groups}, transition?, item: {id, type, state, category, parent?, rank?, values}}` and returns `{allow: boolean, findings: [{code, message, field?}]}`.
- **`kickside.work:operand` / `evaluate`** takes `{board_id, config, actor: {id?, groups}, ref: {id, config?}}` and returns a boolean, number, string, array or object.
- **`kickside.work:scope` / `match`** takes `{board_id, stamp: ReadStamp, params, after?, limit}` and returns `{ids, after?}`.
- **`kickside.work:search_resolver` / `resolve_ids`** takes `{board_id, stamp: ReadStamp, query, limit, restricted}` and returns `{ids, incomplete?}` in rank order.
- **`kickside.work:transition_preparer` / `prepare`** takes `{board_id, attachment_id, config, item, transition, input, as_of, generation}` and returns `{ops}`, up to 199 ordinary Work operations.
- **`kickside.work:board` / `plugin_feed`** takes `{board_id, plugin, attachment_id, projection_id, kind, token?}` and returns `{attachment_id, config, generation, bootstrap, reset, changes, token, done}`. The declared schema also lists `as_of`.

- `schema_provider.resolve` receives the plugin binding ID and optional `current: {fragment, digest, version?}`. Return a fragment in the board declaration vocabulary. It can contribute fields, types and processes, or extend an existing type's field membership. Work stores the resolved fragment and its digest in the board generation.
- A guard receives the item snapshot with the fields declared in its `reads` list, subject to the caller's field access. Use it for transition guards and state invariants. Return at most 64 findings. Guard and operand calls have a one-second execution limit, and their result data is bounded to 65,536 canonical JSON bytes.
- An operand resolves a value for a typed Work predicate. Its `config` is the board's effective plugin configuration. `ref.config` carries that operand use's arguments.
- A scope receives a limit of 1–200 candidate IDs per page. `params` contains named filters with operator/value pairs. A continuation is a nonempty opaque string of at most 1,024 characters. Return `after` only when more candidates may follow. A scope backed by a projection can use the query's `min_seq` fence. Work verifies the candidates against the request's Work filters and caller visibility.
- A resolver accepts a limit of 1–1,000. Use the stamp to fence your reads, then verify lexical candidates in rank order through the public Work query under the caller. Return only verified item IDs. Set `incomplete: true` if a bound prevents you from proving the result is complete. `restricted` marks a board with item visibility rules.
- A preparer runs as the initiating caller. Use the supplied head and generation for reads, then return additional operations. Work commits the original transition and the returned operations as one atomic batch, with ordinary validation, access checks and expected-head fencing. Submit the transition as a single atomic op with `input`, a command key and the expected head. Keep the preparer free of side effects. [Board declaration and operation schemas](../contract-sources/vocabulary.json)

## Description and admission

Set `interface_version: 1`, `manifest` to your custody entry ID, and `attachment` to your binding that implements `kickside.contract:component`. The custody entry has `meta.type: kickside.work.attachment` and `meta.attachment` pointing at that binding. Its data is for Component custody. Work reads all plugin data from the result of `describe`.

Optional top-level fields are `title`, `description`, `icon`, `category`, `config_schema`, `settings_namespace`, `attachment_actor`, `capabilities` and `placements`. Supply an object JSON Schema for `config_schema` and keep secrets in the attachment's private data or a connection. A plugin that writes to its attachment thread declares its own `system:<plugin namespace>.<actor>` as `attachment_actor`. Work grants it attachment access when registering custody. Give the writer exact Threads policies for its own component and ensure its declared projection before appending. Raw attachment events stay ADMIN-only.

- **`capabilities.schema`** uses `{provider}` for your `schema_provider` binding, or `{template}` for a static fragment.
- **`capabilities.requires`** lists plugin binding IDs that must also be active on the board.
- **`capabilities.projections`** uses `[{kind, worker, input, revision?, events?, start_seq?}]` with a distinct kind, exact `projection.worker` entry ID and positive revision (default 1). Choose `state` for the public feed, or `events` with an event ID list and optional positive start sequence.
- **`capabilities.guards`** uses `[{id, reads?, title?, description?}]` with the binding ID and field codes it reads.
- **`capabilities.scopes` and `capabilities.search_resolvers`** use `[{id, access?, reads?, filters?, projection?, title?, description?}]`. `access` is `read` (default), `write` or `admin`. `filters` maps names to `{type, ops}`, with `type` equal to `text` or `integer`. `projection` is a kind declared by this plugin. Match access to every field or fact the result can reveal.
- **`capabilities.operands`** lists operand binding IDs.
- **`capabilities.preparers`** uses `[{id}]` with preparer binding IDs.
- **`capabilities.field_types`** uses `[{id, form, title?, indexes?, config_schema?}]` backed by Work's existing value forms and index modes.
- **`capabilities.tools`** uses `[{id, access}]` with exact tool IDs and `read` or `write`. Work contributes tools for active plugins on the context board, and the read-only trait lists the tools marked `read`.
- **`capabilities.ui_apps`** uses `[{id, title, icon, page or component}]`. `page` is a same-origin path. `component` is a registered custom element tag. `board.schema_options` lists the app's ID and title.
- **`capabilities.packs`** uses `[{id, title, description, icon, version, data}]`. Include `schema`, `views`, `automations`, `traits`, `requires` and `starter` in `data`. Use empty lists for unused resources and `starter: {items: [], default: false}` for a pack without starter items.
- **`placements`** lists `{id, kind, title, tag?, access?, order?, target?, type_ref?, summary?}` descriptors for consumer slots. A saved-view descriptor uses `{kind: "view", id, component_tag, config_schema?}`.

Keep binding and capability IDs in your own namespaces. Join `kickside.work.security:plugins` with one private policy granting only `contract.open` on your own Work bindings. Work finds implementations of the plugin contract and admits those it can open in that group. Grant discovery for Component custody and any assets or tools separately to the intended audience. Work trusts the declared tool access and reports an invocation failure when a declared tool is absent. [Example group policy](#security_indexyaml)

Kanban publishes the host pack, UI app and saved-view types as registry entries in its non-plugin namespace. Plugin packs, UI apps and saved-view types come from `describe`.

## Board lifecycle and guarantees

1. Install the module and apply its migrations. A board administrator calls `board.schema_options` to list admitted plugins and their authoring choices. Installation and board activation are separate.
2. Add the plugin binding ID to `declaration.plugins[].use`. Add scope IDs to `declaration.scopes` and reference guards or other seams where the board uses them. Use `board.plan_schema` to review the resulting change and `board.apply_schema` to activate it. Supply initial overrides as `plugin_configs[binding_id]`.
3. Work validates effective config, compiles the fragment, and commits the schema and desired attachment under the board's concurrency checks. In the compiled schema, contributed entries identify their owner as `compiled.*[].plugin`. The plugin owns the field definition, and board-level field access can restrict its use.
4. Work registers the owned attachment, calls `attached`, and registers declared projections. Follow `board.plugin_context` for the effective config, attachment ID, access, lifecycle, and projection state. The application should subscribe before reading the current state when it waits for a lifecycle or projection change. Work records lifecycle failures on the plugin and returns them to Core Jobs, which applies backoff to retryable failures.
5. Use `board.configure_plugin` as board ADMIN to replace effective overrides or to retry lifecycle work with saved overrides by omitting `config`. Work reviews provider-backed schema updates through its normal schema path. Work reconciles changed descriptions on board commands and at boot. Reads report stale state without starting reconciliation.
6. Remove the plugin and its references through schema review. Where values exist, resolve field removal through Keep, Archive or Drop at the reviewed generation. Work fences the attachment, unregisters its projections, calls `detached`, and hands deletion to Component. The plugin can be enabled again when Component finishes deleting the previous attachment. The plugin's deletable binding cleans its own rows idempotently. Use bounded cleanup and work by attachment ID.

Work board reads, including `get_schema`, `get`, `query` and `plugin_context`, run under the caller. Match their read stamps when combining results, and use `expected_head` or `expected_generation` on writes as appropriate. `as_of` advances on board facts. Work rechecks authority, validation, and concurrency when writing. On a scoped query, budget counts verification work. If the bound is reached, the query returns verified results with `incomplete: true`. A selection that requires completeness can return `selection_incomplete`. [Work specification](SPEC.md)

### Projections

A state worker uses `board.plugin_feed` in its registered projection execution frame. Pass the board, plugin, attachment, projection registration ID and kind exactly as registered. The feed covers board state, including items restricted from individual users. Its rows are internal projection inputs. Use `board.query` under the caller to recheck visibility and field access before exposing data derived from those rows.

Omit `token` on the first page and reuse the returned token unchanged. `bootstrap` marks the current-state scan. `reset` means the previous position is unusable and the worker must discard or replace its old index before following the new scan. Every change carries `item_id`, `op`, `updated_seq` and `life`. The life values are `live`, `trashed`, `purged` and `moved`. A live upsert includes the snapshot to index. Remove the corresponding row when an item leaves the indexed set. Commit the page before persisting the returned token in the projection checkpoint. Make repeats idempotent. Advance through the worker's input range only when `done` is true. The current feed worker exposes progress through `token` and `done`. Obtain a board read stamp from `plugin_context` or the board read you are combining with the projection.

Declare each worker as a function with `meta.type: projection.worker`. Attach any required permissions as service-only policies with no groups. Core validates and dispatches the registered worker. Its component-owned projection configuration applies to a component's installed primary worker.

An event worker receives the selected retained events through its Core registration. Choose state input when current item state is sufficient. Event consumers must account for the retention floor and handle a gap visibly.

## UI slot protocol v1

Ask `board.get_schema`, or the authenticated `POST /work/boards/{board}/get_schema`, for `include_extensions: true`. Work returns active, admitted placements as `{id, slot, tag?, title, order, access, plugin, target, summary?}`. Historical generations omit placements. Work checks the caller's board access and filter targets, orders by `order` (default 100) then ID, caps each slot at 16, and picks the first eligible panel for each board role.

Filter placements with a missing or denied operand or scope binding are omitted. Other errors opening an operand or scope binding are returned by `get_schema`.

- **Card badge**. `kind: "card"`. Target `item` or use `type_ref` to target one item type. Render inline and compact. A card shows up to two optional badges, with overflow available in the drawer. Props are `item` (authorized card data), `summary` (optional batch result for that card). The badge emits no events.
- **Drawer panel**. `kind: "panel"`, target `item` and optional `type_ref`. Fit the drawer width and mount when the drawer opens. Props are `board`, `item`. Events are `item-changed` to invalidate the item.
- **Board panel**. `kind: "panel"`, target `board:<role>`. Fill the panel width and let the host own the tab and scrolling. Props are `board-id`, `can-write`, `sequence`. Events are `issue-open` with the item ID, `board-changed` with the committed `seq`, `error` for an unavailable panel.
- **Filter**. `kind: "filter"`, target `field:<code>`, `scope:<binding ID>` or `operand:<binding ID>`. Fit the filter row. A tagless declaration can use a host control. Props are `board`, `target`, `selection`. Events are `work-filter` with a typed filter or scope selection.

Hosts load each tag lazily through the shell. A card's optional `summary: {method, path}` names a same-origin endpoint. Prefer `POST` with `{items: [id, ...]}` for a batch. Substitute the encoded board ID into `{board}`. The host batches up to 200 visible IDs per placement per loaded window and passes a card only its own returned summary, keyed by item ID. Return entries only for the requested items and fields admitted under live access. A host without a summary loader can still render the base card. Use your own `api_router` requirement for routes under `/work/` and bind it to the authenticated installation router. Keep route paths unique to your module. The route's access policy and Work calls still apply under the request actor. [Example batch endpoint](#apisummarylua)

## Optional capabilities and boundaries

For a capability shared between plugins, put the public contract definition and provider group in the capability owner's module. The provider joins that group with `contract.open` on its own binding and declares the binding as the default. Document optional integrations in the consumer module description. Wippy v0.3.70a requires every policy group declared on a function to resolve when the function runs. For an installed provider, the consumer opens the contract by definition ID so the platform selects the default. Treat absence as feature off. Keep real provider errors visible.

Use your own `target_db` requirement and put SQL in `persist/` and migrations. Work and other modules expose data through their public contracts. Keep host and platform private entries, tables, and libraries outside your dependency surface. Put plugin events and automation ports on your own attachment component. Keep Work's host source independent of plugin IDs.

Declare an attachment's output events in its binding's `meta.events.output`. Each event has a registry entry with `meta.type` set to `kickside.core.threads.event`, `meta.output_kind` set to the attachment binding ID, and a payload `schema`. An Automation port declares `meta.type` as `kickside.automation.port` and names the attachment in `binding` and the event entry in `event`. Set `config_schema.thread_id` to a component picker and declare the picker class on the attachment binding's `meta.class`. Provide registry access to the attachment kind, event, and port for the intended audience. The public Threads `emit` method takes `{component_id, impl_id, type, body, external?}` and provisions the attachment thread on first use.

## Example Shelf

Example Shelf adds a `shelf_label` field to Work's `task` type. A board can use the label guard on a transition to `shelved`. A projected scope supplies candidates for the administrator's shelved selection. The read-only tool suggests a cleaned label. The badge endpoint derives display data from caller-authorized item reads.

The Work harness installs `example/shelf` as a local workspace dependency with a pinned lock entry. It supplies values for the example's database, authenticated router and static server requirements. Run `make -C work setup`, then `cd work/test` and `./run.sh example_shelf_test` for the focused SQLite test. From the repository root, `make -C work verify` and `make -C work test-pg` run the full harness on each engine. [Harness wiring](../test/src/_index.yaml) · [Public behavior tests](../test/src/example_shelf_test.lua)

### wippy.yaml

Defines the module package and its registry owner. [Source](../test/plugins/example-shelf/wippy.yaml)

<!-- source: test/plugins/example-shelf/wippy.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
organization: example
module: shelf
description: A small, independently installed Work plugin for shelving tasks.
type: plugin
license: LicenseRef-KickSide-Community-1.0
embed: [example.shelf.ui:files]
```

### _index.yaml

Declares the module, dependencies, host requirements, and the Work bindings. The custody entry points to the Component kind. [Source](../test/plugins/example-shelf/src/_index.yaml)

<!-- source: test/plugins/example-shelf/src/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf
entries:
- name: definition
  kind: ns.definition
  meta: {title: Example Shelf}
- name: dep.work
  kind: ns.dependency
  component: kickside/work
  version: '>=0.1.52'
- name: dep.component
  kind: ns.dependency
  component: kickside/component
  version: '>=0.3.31'
- name: dep.contract
  kind: ns.dependency
  component: kickside/contract
  version: '>=0.3.13'
- name: dep.core
  kind: ns.dependency
  component: kickside/core
  version: '>=0.3.47'
- name: dep.migration
  kind: ns.dependency
  component: wippy/migration
  version: '>=0.3.26'
- name: dep.security
  kind: ns.dependency
  component: kickside/security
  version: '>=0.2.29'
- name: target_db
  kind: ns.requirement
  meta: {value_kind: db.sql}
  targets:
  - {entry: 'example.shelf:db_config', path: .meta.db_id}
  - {entry: 'example.shelf.migrations:01_shelf', path: .meta.target_db}
  - {entry: 'example.shelf.security:db_access', path: .policy.resources}
- name: api_router
  kind: ns.requirement
  meta: {value_kind: http.router}
  targets:
  - {entry: 'example.shelf.api:summary.endpoint', path: .meta.router}
- name: ui_server
  kind: ns.requirement
  meta: {value_kind: http.service}
  targets:
  - {entry: 'example.shelf.ui:static', path: .meta.server}
- name: db_config
  kind: registry.entry
  meta: {private: true}
- name: plugin
  kind: contract.binding
  contracts:
  - contract: kickside.work:plugin
    methods:
      describe: example.shelf.binding:describe
      validate_config: example.shelf.binding:validate_config
      attached: example.shelf.binding:attached
      detached: example.shelf.binding:detached
- name: custody
  kind: registry.entry
  meta: {type: kickside.work.attachment, attachment: 'example.shelf:attachment'}
- name: attachment
  kind: contract.binding
  meta:
    placement: {parents: [root], fixed: true}
  contracts:
  - contract: kickside.contract:component
    methods: {get_status: 'kickside.core.threads:thread_status'}
  - contract: kickside.contract:deletable
    context_required: [component_id]
    methods: {delete: 'example.shelf.binding:delete'}
- name: schema
  kind: contract.binding
  contracts:
  - contract: kickside.work:schema_provider
    methods: {resolve: 'example.shelf.binding:resolve'}
- name: require_label
  kind: contract.binding
  contracts:
  - contract: kickside.work:guard
    methods: {evaluate: 'example.shelf.binding:evaluate'}
- name: shelved
  kind: contract.binding
  contracts:
  - contract: kickside.work:scope
    methods: {match: 'example.shelf.binding:match'}
```

### security/_index.yaml

Joins the Work host group with the four exact binding IDs. The remaining policies cover member access, the tool and route, and the worker’s database access. [Source](../test/plugins/example-shelf/src/security/_index.yaml)

<!-- source: test/plugins/example-shelf/src/security/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.security
entries:
- name: work_plugin
  kind: security.policy
  meta: {private: true}
  groups: [kickside.work.security:plugins]
  policy:
    resources: ['example.shelf:plugin', 'example.shelf:schema', 'example.shelf:require_label', 'example.shelf:shelved']
    actions: [contract.open]
    effect: allow
- name: user_security_scope
  kind: ns.requirement
  meta: {value_kind: security.scope}
  default: kickside.security.groups:members
  targets:
  - {entry: 'example.shelf.security:module_access', path: '.groups +='}
  - {entry: 'example.shelf.security:tool_access', path: '.groups +='}
  - {entry: 'example.shelf.security:summary_access', path: '.groups +='}
- name: module_access
  kind: security.policy
  groups: []
  meta: {title: Example Shelf, surface: example.shelf, intent: module_access}
  policy:
    resources: ['example.shelf:definition', 'example.shelf:plugin', 'example.shelf:custody', 'example.shelf:attachment', 'example.shelf.ui:badge']
    actions: [registry.get, registry.find]
    effect: allow
- name: tool_access
  kind: security.policy
  groups: []
  policy:
    resources: ['example.shelf.traits:suggest_label']
    actions: [registry.get, registry.find, funcs.call]
    effect: allow
- name: summary_access
  kind: security.policy
  groups: []
  policy:
    resources: ['example.shelf.api:summary.endpoint']
    actions: [access]
    effect: allow
- name: db_config_access
  kind: security.policy
  meta: {private: true, service_only: true}
  policy: {resources: ['example.shelf:db_config'], actions: [registry.get], effect: allow}
- name: db_access
  kind: security.policy
  meta: {private: true, service_only: true}
  policy: {resources: [], actions: [db.get], effect: allow}
```

### binding/_index.yaml

Registers the function entries behind the Work and Component bindings and gives database access to the methods that use it. [Source](../test/plugins/example-shelf/src/binding/_index.yaml)

<!-- source: test/plugins/example-shelf/src/binding/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.binding
entries:
- name: describe
  kind: function.lua
  source: file://plugin.lua
  method: describe
- name: validate_config
  kind: function.lua
  source: file://plugin.lua
  method: validate_config
- name: resolve
  kind: function.lua
  source: file://plugin.lua
  method: resolve
- name: evaluate
  kind: function.lua
  source: file://guard.lua
  method: evaluate
  imports:
    label: example.shelf.domain:label
    work: kickside.work:types
- name: attached
  kind: function.lua
  source: file://attachment.lua
  method: attached
  modules: [ctx]
  imports: &store
    db: example.shelf.persist:db
    repo: example.shelf.persist:shelf_repo
    work: kickside.work:types
  security: &database
    policies: ['example.shelf.security:db_access', 'example.shelf.security:db_config_access']
- name: detached
  kind: function.lua
  source: file://attachment.lua
  method: detached
  modules: [ctx]
  imports: *store
  security: *database
- name: delete
  kind: function.lua
  source: file://attachment.lua
  method: delete
  modules: [ctx]
  imports: *store
  security: *database
- name: match
  kind: function.lua
  source: file://scope.lua
  method: match
  imports: *store
  security: *database
```

### binding/plugin.lua

Describes the plugin and its capabilities, accepts the empty configuration, and resolves the field fragment. [Source](../test/plugins/example-shelf/src/binding/plugin.lua)

<!-- source: test/plugins/example-shelf/src/binding/plugin.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local M = {}

function M.describe(): { [string]: unknown }
    return {
        interface_version = 1,
        title = "Example Shelf",
        manifest = "example.shelf:custody",
        attachment = "example.shelf:attachment",
        config_schema = { type = "object", additionalProperties = false },
        capabilities = {
            schema = { provider = "example.shelf:schema" },
            guards = { { id = "example.shelf:require_label", reads = { "shelf_label" } } },
            scopes = { { id = "example.shelf:shelved", access = "admin", projection = "example.shelf:membership" } },
            projections = { { kind = "example.shelf:membership", input = "state", worker = "example.shelf.jobs:feed" } },
            tools = { { id = "example.shelf.traits:suggest_label", access = "read" } },
        },
        placements = { { id = "example.shelf:badge", kind = "card", title = "Shelf label",
            tag = "example-shelf-badge", type_ref = "task",
            summary = { method = "POST", path = "/work/boards/{board}/shelf/summary" } } },
    }
end

function M.validate_config(): boolean
    return true
end

function M.resolve(): { [string]: unknown }
    return { fragment = {
        fields = { { code = "shelf_label", form = "text" } },
        item_types = { { id = "task", fields = { "shelf_label" } } },
    } }
end

return M
```

### domain/_index.yaml

Registers the label rules as a pure library. [Source](../test/plugins/example-shelf/src/domain/_index.yaml)

<!-- source: test/plugins/example-shelf/src/domain/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.domain
entries:
- name: label
  kind: library.lua
  source: file://label.lua
```

### domain/label.lua

Shares the same label rule across the guard, projection, tool, and badge. [Source](../test/plugins/example-shelf/src/domain/label.lua)

<!-- source: test/plugins/example-shelf/src/domain/label.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function clean(value: unknown): string?
    if type(value) ~= "string" then return nil end
    local trimmed = value:match("^%s*(.-)%s*$")
    if not trimmed or trimmed == "" or #trimmed > 64 then return nil end
    return trimmed
end

return { clean = clean }
```

### binding/guard.lua

Denies a shelving transition when the caller cannot supply a valid label. [Source](../test/plugins/example-shelf/src/binding/guard.lua)

<!-- source: test/plugins/example-shelf/src/binding/guard.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local label = require("label")
local work = require("work")

local function evaluate(input: work.GuardRequest): work.GuardResult
    if label.clean(input.item.values.shelf_label) then
        return { allow = true, findings = table.create(1, 0) }
    end
    return { allow = false, findings = { { code = "shelf_label_required",
        message = "Give the item a shelf label before shelving it.", field = "shelf_label" } } }
end

return { evaluate = evaluate }
```

### binding/scope.lua

Returns a keyset page from the plugin repository. Work verifies and intersects the candidates with the board query. [Source](../test/plugins/example-shelf/src/binding/scope.lua)

<!-- source: test/plugins/example-shelf/src/binding/scope.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local repo = require("repo")
local work = require("work")

local function match(input: work.ScopeRequest): (work.ScopeResult?, error?)
    return db.with_db(function(ex)
        return repo.match(ex, input.board_id, input.after or "", input.limit)
    end)
end

return { match = match }
```

### binding/attachment.lua

Initializes attachment storage, fences detached workers, and removes a bounded page on each teardown call. [Source](../test/plugins/example-shelf/src/binding/attachment.lua)

<!-- source: test/plugins/example-shelf/src/binding/attachment.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local ctx = require("ctx")
local db = require("db")
local repo = require("repo")
local work = require("work")
local M = {}

function M.attached(input: work.PluginActivation): (boolean?, error?)
    return db.with_db(function(ex)
        return repo.attach(ex, input.attachment_id, input.board_id)
    end)
end

function M.detached(input: work.PluginDetachment): (boolean?, error?)
    return db.with_db(function(ex)
        return repo.detach(ex, input.attachment_id)
    end)
end

function M.delete(): ({ success: boolean }?, error?)
    local id = ctx.get("component_id") :: string
    local done, err = db.with_tx(function(tx): (boolean?, error?)
        local row, lock_err = repo.lock(tx, id)
        if lock_err then return nil, lock_err end
        if not row then return true, nil end
        local drained, drain_err = repo.drain(tx, id)
        if drain_err or not drained then return drained, drain_err end
        return repo.remove_attachment(tx, id)
    end)
    if err then return nil, err end
    if not done then
        return nil, errors.new({ kind = errors.CONFLICT, retryable = true, message = "Shelf cleanup has another page",
            details = { code = "cleanup_pending", cleanup_pending = true, needs_continue = true } })
    end
    return { success = true }, nil
end

return M
```

### migrations/_index.yaml

Registers the single migration on the database supplied through the module requirement. [Source](../test/plugins/example-shelf/src/migrations/_index.yaml)

<!-- source: test/plugins/example-shelf/src/migrations/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.migrations
entries:
- name: 01_shelf
  kind: function.lua
  meta: {type: migration, tags: [example-shelf], timestamp: '2026-11-29T00:00:00Z'}
  source: file://01_shelf.lua
  method: migrate
  imports:
    migration: wippy.migration:migration
```

### migrations/01_shelf.lua

Creates the attachment fence and indexed membership table on SQLite and PostgreSQL. [Source](../test/plugins/example-shelf/src/migrations/01_shelf.lua)

<!-- source: test/plugins/example-shelf/src/migrations/01_shelf.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local migration_api = require("migration")

local function create(db)
    assert(db:execute([[CREATE TABLE example_shelf_attachment (
        attachment_id TEXT PRIMARY KEY, board_id TEXT NOT NULL, active BOOLEAN NOT NULL
    )]]))
    assert(db:execute([[CREATE INDEX example_shelf_board ON example_shelf_attachment (board_id, active, attachment_id)]]))
    assert(db:execute([[CREATE TABLE example_shelf_item (
        attachment_id TEXT NOT NULL REFERENCES example_shelf_attachment (attachment_id),
        item_id TEXT NOT NULL, PRIMARY KEY (attachment_id, item_id)
    )]]))
end

local function drop(db)
    assert(db:execute("DROP TABLE example_shelf_item"))
    assert(db:execute("DROP TABLE example_shelf_attachment"))
end

return migration_api.define(function()
    migration("01 create Shelf membership index", function()
        database("sqlite", function() up(create); down(drop) end)
        database("postgres", function() up(create); down(drop) end)
    end)
end)
```

### persist/_index.yaml

Registers the database and repository libraries. [Source](../test/plugins/example-shelf/src/persist/_index.yaml)

<!-- source: test/plugins/example-shelf/src/persist/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.persist
entries:
- name: db
  kind: library.lua
  source: file://db.lua
  modules: [sql, registry]
- name: shelf_repo
  kind: library.lua
  source: file://shelf_repo.lua
  imports:
    db: example.shelf.persist:db
    work: kickside.work:types
```

### persist/db.lua

Opens the configured database and closes handles and transactions around repository calls. [Source](../test/plugins/example-shelf/src/persist/db.lua)

<!-- source: test/plugins/example-shelf/src/persist/db.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local sql = require("sql")
local registry = require("registry")

type Executor = sql.DB | sql.Transaction
local M = { Executor = Executor }

function M.with_db<T>(run: (sql.DB) -> (T?, error?)): (T?, error?)
    local config, config_err = registry.get("example.shelf:db_config")
    if not config then return nil, config_err end
    local db, err = sql.get(config.meta.db_id :: string)
    if not db then return nil, err end
    local value, run_err = run(db)
    local _, release_err = db:release()
    if run_err or release_err then return nil, run_err or release_err end
    return value, nil
end

function M.with_tx<T>(run: (sql.Transaction) -> (T?, error?)): (T?, error?)
    return M.with_db(function(db: sql.DB): (T?, error?)
        local tx, err = db:begin()
        if not tx then return nil, err end
        local value, run_err = run(tx)
        if run_err then
            tx:rollback()
            return nil, run_err
        end
        local _, commit_err = tx:commit()
        if commit_err then return nil, commit_err end
        return value, nil
    end)
end

return M
```

### persist/shelf_repo.lua

Uses only Shelf tables for indexed reads and bounded writes. The executor is the first repository argument. [Source](../test/plugins/example-shelf/src/persist/shelf_repo.lua)

<!-- source: test/plugins/example-shelf/src/persist/shelf_repo.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local db = require("db")
local work = require("work")

local M = {}
local PAGE = 200

function M.attach(ex: db.Executor, id: string, board: string): (boolean?, error?)
    local result, err = ex:execute([[INSERT INTO example_shelf_attachment (attachment_id, board_id, active)
        VALUES ($1, $2, TRUE) ON CONFLICT (attachment_id) DO NOTHING]], { id, board })
    return result ~= nil or nil, err
end

function M.detach(ex: db.Executor, id: string): (boolean?, error?)
    local result, err = ex:execute("UPDATE example_shelf_attachment SET active=FALSE WHERE attachment_id=$1", { id })
    return result ~= nil or nil, err
end

function M.lock(ex: db.Executor, id: string): ({ active: boolean }?, error?)
    local rows, err = ex:query([[UPDATE example_shelf_attachment SET active=active WHERE attachment_id=$1
        RETURNING CASE WHEN active THEN 1 ELSE 0 END AS is_active]], { id })
    if err or not rows or not rows[1] then return nil, err end
    return { active = tonumber(rows[1].is_active) == 1 }, nil
end

function M.record(ex: db.Executor, id: string, item: string, shelved: boolean): (boolean?, error?)
    local statement = shelved and [[INSERT INTO example_shelf_item (attachment_id, item_id) VALUES ($1, $2)
        ON CONFLICT (attachment_id, item_id) DO NOTHING]] or
        "DELETE FROM example_shelf_item WHERE attachment_id=$1 AND item_id=$2"
    local result, err = ex:execute(statement, { id, item })
    return result ~= nil or nil, err
end

function M.drain(ex: db.Executor, id: string): (boolean?, error?)
    local result, err = ex:execute([[DELETE FROM example_shelf_item WHERE attachment_id=$1 AND item_id IN (
        SELECT item_id FROM example_shelf_item WHERE attachment_id=$1 ORDER BY item_id LIMIT $2)]], { id, PAGE })
    if not result then return nil, err end
    return result.rows_affected < PAGE, nil
end

function M.remove_attachment(ex: db.Executor, id: string): (boolean?, error?)
    local result, err = ex:execute("DELETE FROM example_shelf_attachment WHERE attachment_id=$1", { id })
    return result ~= nil or nil, err
end

function M.match(ex: db.Executor, board: string, after: string, limit: integer): (work.ScopeResult?, error?)
    local rows, err = ex:query([[SELECT i.item_id FROM example_shelf_attachment a
        JOIN example_shelf_item i ON i.attachment_id=a.attachment_id
        WHERE a.board_id=$1 AND a.active=TRUE AND i.item_id>$2 ORDER BY i.item_id LIMIT $3]], { board, after, limit + 1 })
    if not rows then return nil, err end
    local ids: { string } = table.create(1, 0)
    for i = 1, math.min(#rows, limit) do ids[i] = rows[i].item_id :: string end
    return { ids = ids, after = rows[limit + 1] and ids[limit] or nil }, nil
end

return M
```

### jobs/_index.yaml

Registers the projection worker and its exact database policies. [Source](../test/plugins/example-shelf/src/jobs/_index.yaml)

<!-- source: test/plugins/example-shelf/src/jobs/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.jobs
entries:
- name: feed
  kind: function.lua
  meta: {type: projection.worker}
  source: file://feed.lua
  method: run
  imports:
    board_client: kickside.work:client
    db: example.shelf.persist:db
    repo: example.shelf.persist:shelf_repo
    label: example.shelf.domain:label
  security:
    policies: ['example.shelf.security:db_access', 'example.shelf.security:db_config_access']
```

### jobs/feed.lua

Consumes one public feed page, folds live shelved tasks, and returns the new checkpoint after commit. [Source](../test/plugins/example-shelf/src/jobs/feed.lua)

<!-- source: test/plugins/example-shelf/src/jobs/feed.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local board_client = require("board_client")
local db = require("db")
local repo = require("repo")
local label = require("label")

type Tick = {
    thread_id: string,
    projection: { id: string, kind: string, body: { worker_config: { attachment_id: string }, token: string? } },
    range: { from_seq: integer, to_seq: integer },
}
type Result = { last_seq: integer, patch: { token: string }? }

local function run(input: Tick): (Result?, error?)
    local body = input.projection.body
    local id = body.worker_config.attachment_id
    local board, open_err = board_client.board()
    if not board then return nil, open_err end
    local page, feed_err = board:plugin_feed({ board_id = input.thread_id, attachment_id = id,
        plugin = "example.shelf:plugin", kind = input.projection.kind, projection_id = input.projection.id, token = body.token })
    if not page then return nil, feed_err end
    return db.with_tx(function(tx): (Result?, error?)
        local row, lock_err = repo.lock(tx, id)
        if lock_err then return nil, lock_err end
        if not row or not row.active then
            return nil, errors.new({ kind = errors.CONFLICT, message = "Shelf attachment is inactive",
                details = { code = "shelf_attachment_inactive" } })
        end
        local waiting = input.range.from_seq - 1
        if not body.token or page.reset then
            local drained, drain_err = repo.drain(tx, id)
            if drain_err then return nil, drain_err end
            if not drained then return { last_seq = waiting }, nil end
        end
        for _, item in ipairs(page.changes) do
            local shelved = item.life == "live" and item.state == "shelved"
                and label.clean(item.values and item.values.shelf_label) ~= nil
            local _, err = repo.record(tx, id, item.item_id, shelved)
            if err then return nil, err end
        end
        return { last_seq = page.done and input.range.to_seq or waiting, patch = { token = page.token } }, nil
    end)
end

return { run = run }
```

### traits/_index.yaml

Registers the read-only tool and its input and output schemas. [Source](../test/plugins/example-shelf/src/traits/_index.yaml)

<!-- source: test/plugins/example-shelf/src/traits/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.traits
entries:
- name: suggest_label
  kind: function.lua
  meta:
    type: tool
    title: Suggest shelf label
    llm_alias: SuggestShelfLabel
    llm_description: Trim a proposed shelf label and check that it fits the shelf label limit.
    mcp: {required_scopes: [state.read]}
    input_schema: '{"type":"object","properties":{"label":{"type":"string","maxLength":255}},"required":["label"],"additionalProperties":false}'
    output_schema: '{"type":"object","properties":{"label":{"type":"string"}},"required":["label"],"additionalProperties":false}'
  source: file://suggest_label.lua
  method: run
  imports:
    label: example.shelf.domain:label
```

### traits/suggest_label.lua

Returns the cleaned label or a native validation error. [Source](../test/plugins/example-shelf/src/traits/suggest_label.lua)

<!-- source: test/plugins/example-shelf/src/traits/suggest_label.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local label = require("label")

local function run(input: { label: string }): ({ label: string }?, error?)
    local clean = label.clean(input.label)
    if not clean then
        return nil, errors.new({ kind = errors.INVALID, message = "A shelf label uses 1 to 64 bytes after trimming",
            details = { code = "shelf_label_invalid" } })
    end
    return { label = clean }, nil
end

return { run = run }
```

### api/_index.yaml

Registers the summary endpoint on the installation’s authenticated router. [Source](../test/plugins/example-shelf/src/api/_index.yaml)

<!-- source: test/plugins/example-shelf/src/api/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.api
entries:
- name: summary
  kind: function.lua
  source: file://summary.lua
  method: run
  modules: [http, json]
  imports:
    board_client: kickside.work:client
    http_errors: kickside.contract:http_errors
    label: example.shelf.domain:label
- name: summary.endpoint
  kind: http.endpoint
  method: POST
  path: /work/boards/{board}/shelf/summary
  func: summary
```

### api/summary.lua

Reads the active attachment and checks the same board stamp on a single Work query over the requested item IDs. Returns Shelf badges for caller-readable labels. [Source](../test/plugins/example-shelf/src/api/summary.lua)

<!-- source: test/plugins/example-shelf/src/api/summary.lua -->
```lua
-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local http = require("http")
local json = require("json")
local http_errors = require("http_errors")
local board_client = require("board_client")
local label = require("label")

local INPUT = assert(json.decode([[{"type":"object","required":["items"],"properties":{"items":{"type":"array","minItems":1,
    "maxItems":200,"uniqueItems":true,"items":{"type":"string","minLength":1,"maxLength":255}}},"additionalProperties":false}]]))
type Badge = { item: string, badge: string }

local function summary(board_id: string, items: { string }): ({ items: { Badge } }?, error?)
    local board, open_err = board_client.board()
    if not board then return nil, open_err end
    local context, context_err = board:plugin_context({ board_id = board_id, plugin = "example.shelf:plugin" })
    if not context then return nil, context_err end
    local page, query_err = board:query({ board_id = board_id, where = { field = "id", op = "in", value = items },
        min_seq = context.as_of, limit = #items, order = { field = "id" } })
    if not page then return nil, query_err end
    if page.as_of ~= context.as_of or page.generation ~= context.generation or page.incomplete or page.reindexing then
        return nil, errors.new({ kind = errors.UNAVAILABLE, retryable = true,
            message = "The board selection changed or is incomplete", details = { code = "shelf_selection_unavailable" } })
    end
    local badges: { Badge } = table.create(1, 0)
    for _, item in ipairs(page.items) do
        if item.type == "task" and label.clean(item.values.shelf_label) then
            badges[#badges + 1] = { item = item.id, badge = "shelf" }
        end
    end
    return { items = badges }, nil
end

local function run()
    local req, res = http.request(), http.response()
    if not req or not res then return end
    local body = json.decode(req:body() or "")
    local valid = body and json.validate(INPUT, body)
    local data, err
    if valid then
        local items = (body :: { items: { string } }).items :: { string }
        data, err = summary(req:param("board") :: string, items)
    else
        err = errors.new({ kind = errors.INVALID, message = "Supply 1 to 200 distinct item IDs",
            details = { code = "shelf_summary_invalid" } })
    end
    if err then
        res:set_status(http_errors.classify(err))
        return res:write_json(http_errors.response(err))
    end
    res:set_status(http.STATUS.OK)
    return res:write_json({ success = true, data = data })
end

return { run = run }
```

### ui/_index.yaml

Registers the module-relative static asset and its custom element. [Source](../test/plugins/example-shelf/src/ui/_index.yaml)

<!-- source: test/plugins/example-shelf/src/ui/_index.yaml -->
```yaml
# SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
version: '1.0'
namespace: example.shelf.ui
entries:
- name: files
  kind: fs.directory
  directory: ./src/ui/assets
  base: module
  readonly: true
- name: static
  kind: http.static
  path: /example-shelf
  fs: example.shelf.ui:files
  options:
    mime_types: {.js: application/javascript}
- name: badge
  kind: registry.entry
  meta:
    type: view.component
    title: Shelf badge
    tag_name: example-shelf-badge
    base_path: example-shelf
    entry_point: badge.js
    announced: true
    auto_register: true
    props:
      type: object
      properties:
        item: {type: object, description: Authorized Work card data}
        summary: {type: object, description: Shelf badge data for this card}
```

### ui/assets/badge.js

Renders the badge supplied for this card. The host owns summary fetching and placement. [Source](../test/plugins/example-shelf/src/ui/assets/badge.js)

<!-- source: test/plugins/example-shelf/src/ui/assets/badge.js -->
```js
// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
class ShelfBadge extends HTMLElement {
  set summary(value) {
    this.textContent = value?.badge === 'shelf' ? 'Shelf' : ''
  }
}

customElements.define('example-shelf-badge', ShelfBadge)
```
