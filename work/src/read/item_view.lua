-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local item_repo = require("item_repo")
local alias_repo = require("alias_repo")
local identifiers = require("identifiers")
local storage_types = require("storage_types")
local gate = require("gate")
local access = require("access")
local fields = require("fields")
local rules = require("rules")
local visibility_repo = require("visibility_repo")
local domain = require("domain")
local json = require("json")
local M = {}
local EMPTY_FINDINGS = assert(json.decode("[]")) :: { domain.Finding }

-- values_of renders held values under declared field codes.
local function item_view(board: domain.Board, item: domain.Item): (domain.ItemView?, error?)
    local values: { [string]: unknown } = table.create(0, 1)
    local states: { [string]: string } = table.create(0, 1)
    local carried = board.model.item_types[item.type]
    for _, code in ipairs(carried and carried.fields or {}) do
        local f = board.model.fields[code]
        if f and rules.field(board, f, "read", item.document) then
            local cell = item.document[tostring(f.id)]
            states[code] = not cell and "absent" or cell.c == 1 and "cleared" or "provided"
            local value = fields.value(f, item)
            if f.type == "rank" then states[code] = value ~= nil and "provided" or "absent" end
            if value ~= nil then
                local surface, err = fields.surface(f, value)
                if err then return nil, err end
                values[code] = surface
            end
        end
    end
    local findings: { domain.Finding } = {}
    for _, finding in ipairs(item.formula_findings or {}) do findings[#findings + 1] = finding end
    for _, finding in ipairs(item.findings or {}) do findings[#findings + 1] = finding end
    return { board_id = board.board_id, id = item.item_id, key = identifiers.key_of(board.key_prefix, item.number), type = item.type, state = item.work and item.work.regions or item.state, category = item.category, visit = item.visit,
        process_generation = item.process_generation, version = item.version,
        findings = #findings > 0 and findings or EMPTY_FINDINGS, parent = item.parent_id, rank = item.rank, life = item.life, values = values, value_states = states, created_seq = item.created_seq,
        updated_seq = item.updated_seq }
end

local function render(tx: storage_types.Executor, board: domain.Board, item: domain.Item, include_gate: boolean?, include_awaiting: boolean?, projection: boolean?): (domain.ItemView?, error?)
    local view, verr = item_view(board, item)
    if verr or not view then return nil, verr end
    if item.parent_id and board.compiled.visibility and not projection then
        local allowed, err = visibility_repo.permits(tx, board, item.parent_id)
        if err then return nil, err end
        if not allowed then view.parent = nil end
    end
    if include_awaiting == nil then include_awaiting = include_gate end
    if include_gate or include_awaiting then
        local current, waiting, gerr = gate.read(tx, board, item, include_gate, include_awaiting)
        if gerr then return nil, gerr end
        view.gate, view.awaiting = current, waiting
    end
    return view, nil
end

-- find resolves an item reference by id or key.
local function find(tx: storage_types.Executor, board: domain.Board, ref: domain.ItemRef): (domain.Item?, error?)
    if ref.id ~= nil and ref.id ~= "" then
        local allowed, aerr = visibility_repo.permits(tx, board, ref.id)
        if aerr or not allowed then return nil, aerr end
        local item, err = item_repo.get(tx, board.board_id, ref.id)
        if item and not rules.visible(board, item.document) then return nil, nil end
        return item, err
    end
    if ref.key ~= nil and ref.key ~= "" then
        local item, err = alias_repo.resolve_key(tx, ref.key, board.board_id)
        if err or not item then return nil, err end
        if item.board_id ~= board.board_id then return nil, nil end
        local allowed, aerr = visibility_repo.permits(tx, board, item.item_id)
        if aerr or not allowed then return nil, aerr end
        return item, nil
    end
    return nil, access.invalid("item needs an id or a key")
end

M.render = render
M.find = find
return M
