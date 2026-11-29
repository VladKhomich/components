-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")
local funcs = require("funcs")

type Choices = { guards: { work.AuthoringChoice }, scopes: { work.AuthoringChoice }, ui_apps: { work.UIAppOption } }
type Label = { id: string, title: string }
type GuardClient = { evaluate_async: (GuardClient, work.GuardRequest) -> (funcs.Future?, error?) }
type GuardDeclarations = { [string]: { [string]: work.AuthoringChoice } }

return { Choices = Choices, Label = Label, GuardClient = GuardClient, GuardDeclarations = GuardDeclarations }
