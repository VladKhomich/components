# Changelog

## [0.1.16](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.15...agent-onboarding-v0.1.16) (2026-12-03)


### Bug Fixes

* **agent-onboarding:** declare the view base path without a leading slash ([#523](https://github.com/kicksideai/components/issues/523)) ([7b5c840](https://github.com/kicksideai/components/commit/7b5c84059af0a1f059939aff55d3c873ccf27769))

## [0.1.15](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.14...agent-onboarding-v0.1.15) (2026-11-24)


### Bug Fixes

* restore Work Admin, onboarding and notices checks ([#427](https://github.com/kicksideai/components/issues/427)) ([94c5789](https://github.com/kicksideai/components/commit/94c5789d5180db9d00476cd14c56168608e7a392))

## [0.1.14](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.13...agent-onboarding-v0.1.14) (2026-11-24)


### Bug Fixes

* **agent-onboarding:** gate model setup by caller access ([#405](https://github.com/kicksideai/components/issues/405)) ([b48287e](https://github.com/kicksideai/components/commit/b48287e0bc8e687bac98c1f8647fa7b8c522bf22))

## [0.1.13](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.12...agent-onboarding-v0.1.13) (2026-11-19)


### Bug Fixes

* **ui:** adopt SDK 0.0.70 lifecycle helpers ([#143](https://github.com/kicksideai/components/issues/143)) ([7f09eb7](https://github.com/kicksideai/components/commit/7f09eb72ad77984c00cfeb3b161f467b4d14775b))

## [0.1.12](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.11...agent-onboarding-v0.1.12) (2026-11-17)


### Bug Fixes

* preserve web component host contracts and eager bundles ([#36](https://github.com/kicksideai/components/issues/36)) ([4384075](https://github.com/kicksideai/components/commit/43840756fd53380d09c80f1743f95b786fd3a5f7))

## [0.1.11](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.10...agent-onboarding-v0.1.11) (2026-11-12)


### Bug Fixes

* **agent-onboarding:** scope personal memory creation authority ([#91](https://github.com/kicksideai/components/issues/91)) ([82cad37](https://github.com/kicksideai/components/commit/82cad37909f263d94f476bff10dbcdc0d185eed4))

## [0.1.10](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.9...agent-onboarding-v0.1.10) (2026-11-11)


### Features

* **agent-onboarding:** create personal memory with the first agent ([#46](https://github.com/kicksideai/components/issues/46)) ([cddad18](https://github.com/kicksideai/components/commit/cddad183a8ab2142e4779a512092b40c8d9275d7))

## [0.1.9](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.8...agent-onboarding-v0.1.9) (2026-11-08)


### Bug Fixes

* **agent-onboarding:** give model setup its own view and size the agent dialog to its fields ([#37](https://github.com/kicksideai/components/issues/37)) ([8b0abe5](https://github.com/kicksideai/components/commit/8b0abe584689d826b3dc078f09654f5906a3ea1e))

## [0.1.8](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.7...agent-onboarding-v0.1.8) (2026-11-06)


### Bug Fixes

* **docscout:** exclude host application and test support entries from the package ([346d872](https://github.com/kicksideai/components/commit/346d872445f3e8985a42d1d2bd3e5c34fcfa5596))

## [0.1.7](https://github.com/kicksideai/components/compare/agent-onboarding-v0.1.6...agent-onboarding-v0.1.7) (2026-10-25)


### Bug Fixes

* **agent-onboarding:** honor injected postgres connection vars ([#15](https://github.com/kicksideai/components/issues/15)) ([8a3b20e](https://github.com/kicksideai/components/commit/8a3b20e5708fab89b3fd5dc0e77f88c35ed130d1))

## 0.1.6 (2026-10-17)

- Declare registry entry requirements with value_kind and default bindings.

## 0.1.2 (2026-10-08)

- test(agent-onboarding): reject all exact npm semver forms (372b2d2)
- test(agent-onboarding): accept ranged dependency declarations (b5d0e9e)
- chore: refresh locks to latest published dependencies (362c931)
- fix: bind Security in the Agent Onboarding host (f7def3e)
- fix(agent-onboarding): declare typescript ^5.0.0 like every other KickSide UI (5e52b29)
- build: rebuild bundles from source (5b84d7a)
- chore: refresh locks to latest published dependencies (bd2c140)
- Add selectable module access policies and native scope tests (fe816ae)
- test: refresh harnesses to current Hub dependencies (b76e090)
- test: declare local sibling component harness replacements (f9c21b0)
- test: refresh component harness dependencies (0488ae1)
- Include File Manager in the first agent's default capabilities (56ed5c4)
- Start the first agent as My Assistant with All Capabilities and Artifacts (3141432)
- Explain the general-purpose default once in first-agent onboarding (bbe4552)
- Present first-agent onboarding in a compact dialog (b0151b2)

## 0.1.0

First-agent onboarding for authenticated users who own no agent. Presets and
custom capabilities create a personal agent through the agents module and open
its chat. Completion and dismissal persist in the user's profile.
