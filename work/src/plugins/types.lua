-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local work = require("work")

type Choices = { guards: { work.AuthoringChoice }, scopes: { work.AuthoringChoice }, ui_apps: { work.UIAppOption } }
type Label = { id: string, title: string }

return { Choices = Choices, Label = Label }
