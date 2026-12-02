-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
-- Automated stage declarations and the stage report shared by the stage run suites.
local test = require("test")
local fixture = require("fixture")
local steps = require("steps")

type Map = { [string]: unknown }
local function declaration(): Map
    return { key_prefix = fixture.fresh_prefix(), fields = { { code = "title", form = "text" } },
        item_types = { { id = "task", process = "flow", fields = { "title" } } },
        processes = { { id = "flow", initial = "triage", states = {
            { id = "triage", category = "started", kind = "automated", run = { stage = "triage", on_pass = "implement" } },
            { id = "implement", category = "started", kind = "automated", run = { stage = "implement", on_pass = "verify" } },
            { id = "verify", category = "started", kind = "automated", run = { stage = "verify", on_pass = "complete", on_cancel = "stop", on_fail = "stop" } },
            { id = "done", category = "completed" }, { id = "canceled", category = "canceled" },
        }, transitions = {
            { id = "implement", from = { "triage" }, to = "implement" },
            { id = "verify", from = { "implement" }, to = "verify" },
            { id = "complete", from = { "verify" }, to = "done" },
            { id = "stop", from = { "verify" }, to = "canceled" },
        } } } }
end
local function transition_process(): Map
    local d = declaration()
    d.processes[1].states = {
        { id = "triage", category = "started", kind = "automated", run = { stage = "build" } },
        { id = "done", category = "completed" }, { id = "canceled", category = "canceled" },
    }
    d.processes[1].transitions = {
        { id = "passed", from = { "triage" }, to = "done" },
        { id = "canceled", from = { "triage" }, to = "canceled" },
        { id = "restart", from = { "done" }, to = "triage" },
    }
    return d
end
-- report applies a passing or failing stage report with outputs, progress and trace context.
local function report(h: fixture.Handle, id: string, visit: integer, outcome: string)
    local out, err = h.call("report", { item = id, visit = visit, attempt = 1, outcome = outcome,
        outputs = { artifact = "https://example.com/build", count = 3 }, progress = { build = "complete" }, trace_context = { trace_id = "stage-trace", run_id = "flow-123" } })
    assert(out, steps.detail(err))
    test.eq(out.outcomes[1].status, "applied")
end

return { declaration = declaration, transition_process = transition_process, report = report }
