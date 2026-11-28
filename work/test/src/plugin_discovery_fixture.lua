-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
local function describe(): { [string]: unknown }
    return { manifest = "app:discovery_custody", attachment = "app:work_attachment",
        title = "Discovery fixture", interface_version = 1 }
end

return { describe = describe }
