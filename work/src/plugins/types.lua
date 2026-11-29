-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")
local funcs = require("funcs")

type Choices = { guards: { work.AuthoringChoice }, scopes: { work.AuthoringChoice }, ui_apps: { work.UIAppOption } }
type Label = { id: string, title: string }
type GuardClient = { evaluate_async: (GuardClient, work.GuardRequest) -> (funcs.Future?, error?) }
type GuardDeclarations = { [string]: { [string]: work.AuthoringChoice } }

type SearchClient = { resolve_ids: (SearchClient, work.SearchRequest) -> (work.SearchMatch?, error?) }
type ScopeClient = { match: (ScopeClient, work.ScopeRequest) -> (work.ScopeResult?, error?) }
type ScopePages = { batches: { { string } }, remaining: integer, incomplete: boolean? }
return { SearchClient = SearchClient, ScopeClient = ScopeClient, ScopePages = ScopePages, Choices = Choices, Label = Label, GuardClient = GuardClient, GuardDeclarations = GuardDeclarations }
