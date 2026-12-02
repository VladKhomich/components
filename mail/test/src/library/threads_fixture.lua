-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local channel = require("channel")
local contract = require("contract")
local ctx = require("ctx")
local process = require("process")
local registry = require("registry")
local time = require("time")

local CONTRACT = "kickside.core:threads"
local REAL = "kickside.core:threads_binding"
local FIXTURE = "app.mail_library_harness:threads_fault_binding"
local METHODS = "app.mail_library_harness:threads_fixture_"
local M = {}

function M.select()
    local real = assert(registry.get(REAL))
    local original = assert(registry.get(REAL))
    local definition = real.data.contracts[1]
    assert(definition.contract == CONTRACT and definition.default)
    definition.default = false
    local methods = {}
    for name, id in pairs(definition.methods) do methods[name] = id end
    methods.find = METHODS .. "find"
    methods.append_events = METHODS .. "append"
    methods.list_events = METHODS .. "list"
    methods.prune_boundary = METHODS .. "boundary"
    local changes = assert(registry.snapshot()):changes()
    assert(changes:update(real))
    assert(changes:create({id = FIXTURE, kind = "contract.binding", meta = {}, data = {
        contracts = {{contract = CONTRACT, default = true, methods = methods}},
    }}))
    assert(changes:apply())
    return function()
        local restore = assert(registry.snapshot()):changes()
        assert(restore:delete(FIXTURE))
        assert(restore:update(original))
        assert(restore:apply())
    end
end

local function real()
    return assert(assert(contract.get(CONTRACT)):open(REAL))
end

local function receive(inbox, timeout_message)
    local timeout = assert(time.after("8s"))
    local wake = channel.select({inbox:case_receive(), timeout:case_receive()})
    local _, err = process.unlisten(inbox)
    if err then return nil, err end
    if wake.channel ~= inbox or not wake.ok then
        return nil, errors.new({kind = errors.TIMEOUT, message = timeout_message})
    end
    return wake.value, nil
end

function M.pause(gate)
    local resume, err = process.listen(gate.topic .. ".resume")
    if err then return nil, err end
    local _, send_err = process.send(gate.observer, gate.topic .. ".paused", true)
    if send_err then
        assert(process.unlisten(resume))
        return nil, send_err
    end
    return receive(resume, "Threads fixture was not released")
end

function M.observe_pause(topic)
    local paused = assert(process.listen(topic .. ".paused", {message = true}))
    local gate = {topic = topic, observer = assert(process.pid())}
    local function wait()
        local message = assert(receive(paused, "Threads fixture did not pause"))
        local pid = message:from()
        return function() assert(process.send(pid, topic .. ".resume", true)) end
    end
    return {gate = gate, wait = wait}, nil
end

function M.append(input)
    local fault = ctx.get("mail_fixture_threads")
    if fault and fault.append == "lost" and input.events[1].type == "kickside.mail.events:asset.restored" then
        return nil, errors.new({kind = errors.UNAVAILABLE, retryable = true,
            message = "Threads did not acknowledge the append",
            details = {code = "fixture_lost_append", cause = {kind = errors.UNAVAILABLE}}})
    end
    if fault and fault.append == "pause" then
        local _, err = M.pause(fault.gate)
        if err then return nil, err end
    end
    return real():append_events(input)
end

function M.find(input)
    local fault = ctx.get("mail_fixture_threads")
    if fault and fault.subject and fault.subject == input.subject then
        local _, err = M.pause(fault.gate)
        if err then return nil, err end
    end
    return real():find(input)
end

function M.list(input)
    local page, err = real():list_events(input)
    local fault = ctx.get("mail_fixture_threads")
    if not err and fault and fault.source_seq ~= nil and fault.source_seq == input.from_seq then
        local _, pause_err = M.pause(fault.gate)
        if pause_err then return nil, pause_err end
    end
    return page, err
end

function M.boundary(input)
    local fault = ctx.get("mail_fixture_threads")
    if fault and fault.missing_boundary then
        return nil, errors.new({kind = errors.NOT_FOUND, message = "Threads fixture has no prune boundary"})
    end
    if fault and fault.pruned then return {max_pruned_seq = fault.pruned}, nil end
    return real():prune_boundary(input)
end

return M
