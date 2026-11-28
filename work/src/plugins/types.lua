-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

type IdSet = { [string]: boolean }
type Choices = { guards: { work.AuthoringChoice }, scopes: { work.AuthoringChoice }, ui_apps: { work.UIAppOption } }
type Label = { id: string, title: string }
type RuleKind = { kind: string, name: string, target: { work.AuthoringChoice } }

return { IdSet = IdSet, Choices = Choices, Label = Label, RuleKind = RuleKind }
