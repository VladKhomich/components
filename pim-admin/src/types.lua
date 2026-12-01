-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
type PrincipalRef = { type: "user" | "group", id: string }
type PrincipalRefs = { refs: { PrincipalRef } }
type PrincipalLabel = { type: string, id: string, label: string, sublabel: string? }
type Directory = { resolve: (self: Directory, PrincipalRefs) -> ({ principals: { PrincipalLabel } }?, error?) }
return { PrincipalRefs = PrincipalRefs, Directory = Directory }
