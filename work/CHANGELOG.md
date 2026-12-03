# Changelog

## [0.1.60](https://github.com/kicksideai/components/compare/work-v0.1.59...work-v0.1.60) (2026-12-03)


### Bug Fixes

* **work:** order retention checkpoint row locks ([#528](https://github.com/kicksideai/components/issues/528)) ([b8d0538](https://github.com/kicksideai/components/commit/b8d053873fea6976abf70d6b517cbb7a209be559))
* **work:** publish follow migration status on boards ([#526](https://github.com/kicksideai/components/issues/526)) ([647685a](https://github.com/kicksideai/components/commit/647685a4bbc3ae83abffcf689db8d1a9cdb4d2af))

## [0.1.59](https://github.com/kicksideai/components/compare/work-v0.1.58...work-v0.1.59) (2026-12-03)


### Bug Fixes

* declare encryption keys for Work modules ([#515](https://github.com/kicksideai/components/issues/515)) ([494601b](https://github.com/kicksideai/components/commit/494601b503a9c6cec1c38b1d5b2912eebfc7f3d0))
* declare package dependencies and preserve Work errors ([#517](https://github.com/kicksideai/components/issues/517)) ([f21487c](https://github.com/kicksideai/components/commit/f21487c408d071fc46fb4595ffad28688f9256e1))
* return native errors from PIM, Work, and Work Templates ([#516](https://github.com/kicksideai/components/issues/516)) ([1774a09](https://github.com/kicksideai/components/commit/1774a09671064e59ca628f908ab99c9b7df6f62d))

## [0.1.58](https://github.com/kicksideai/components/compare/work-v0.1.57...work-v0.1.58) (2026-12-03)


### Bug Fixes

* Work Admin request errors; Templates events namespace; Mail listener policy private ([#483](https://github.com/kicksideai/components/issues/483)) ([67f4eb2](https://github.com/kicksideai/components/commit/67f4eb2e26544d61c34cb7bb18103b77e93f948c))
* **work:** hand concurrent writes back to Core Jobs ([#491](https://github.com/kicksideai/components/issues/491)) ([a54e4a7](https://github.com/kicksideai/components/commit/a54e4a77094c06a53899ccbb04e83764eef3a3ff))
* **work:** preserve native errors and use registered limits ([#505](https://github.com/kicksideai/components/issues/505)) ([b46c60a](https://github.com/kicksideai/components/commit/b46c60a193d5edb800196a418eac765387b5d020))
* **work:** report plugin failures and use platform defaults and retention ([#503](https://github.com/kicksideai/components/issues/503)) ([597d010](https://github.com/kicksideai/components/commit/597d010062edf1839802b867a05771cd392fc7a6))
* **work:** retry failed board job metadata publication ([#509](https://github.com/kicksideai/components/issues/509)) ([7efd08f](https://github.com/kicksideai/components/commit/7efd08f27961abe25899798bae0cb42f79b18f2c))
* **work:** return projection and filter binding errors ([#497](https://github.com/kicksideai/components/issues/497)) ([42b4ae1](https://github.com/kicksideai/components/commit/42b4ae1a1647547c560610c138adc31ce8dad0cb))

## [0.1.57](https://github.com/kicksideai/components/compare/work-v0.1.56...work-v0.1.57) (2026-12-02)


### Bug Fixes

* **work,pim:** prefix run-time generated tables with the module name ([#479](https://github.com/kicksideai/components/issues/479)) ([6f40d23](https://github.com/kicksideai/components/commit/6f40d23842c73460045a790cb066ce20f161d22f))

## [0.1.56](https://github.com/kicksideai/components/compare/work-v0.1.55...work-v0.1.56) (2026-12-02)


### Features

* **work:** handbook conformance rewrite of the Work family ([#474](https://github.com/kicksideai/components/issues/474)) ([753fe24](https://github.com/kicksideai/components/commit/753fe2465929c9de2c3f6e7011e224d301e704e9))


### Bug Fixes

* default boot, member time logging, Search resolvers, PIM tools and Mail table names ([#476](https://github.com/kicksideai/components/issues/476)) ([4942e1c](https://github.com/kicksideai/components/commit/4942e1c398e70bcb5ea79f90a8cbb17a1c09c3b2))
* PIM retention deadline lost mid-pass; host-bound UI gateways; module consistency ([#478](https://github.com/kicksideai/components/issues/478)) ([a40089c](https://github.com/kicksideai/components/commit/a40089c600578914ce75d26f10970330d15c901f))

## [0.1.55](https://github.com/kicksideai/components/compare/work-v0.1.54...work-v0.1.55) (2026-11-29)


### Features

* **mail:** mail module and mail admin ([#460](https://github.com/kicksideai/components/issues/460)) ([3dbcb60](https://github.com/kicksideai/components/commit/3dbcb60e3d7714fa3fbfb3b04feb4e8169a3ca1a))

## [0.1.54](https://github.com/kicksideai/components/compare/work-v0.1.53...work-v0.1.54) (2026-11-28)


### Bug Fixes

* **work:** converge concurrent plugin attachment registration ([#470](https://github.com/kicksideai/components/issues/470)) ([de57b74](https://github.com/kicksideai/components/commit/de57b74082d87beeb59171a9daa684281e69ce2b))

## [0.1.53](https://github.com/kicksideai/components/compare/work-v0.1.52...work-v0.1.53) (2026-11-28)


### Bug Fixes

* **work:** remove the temporary source version after publication ([#468](https://github.com/kicksideai/components/issues/468)) ([2c57cf6](https://github.com/kicksideai/components/commit/2c57cf6761904267c616556c38fefa76f83c6ae9))


### Performance Improvements

* **work:** avoid repeated board scans during maintenance ([#467](https://github.com/kicksideai/components/issues/467)) ([2b105fa](https://github.com/kicksideai/components/commit/2b105fa78fe8499d5151a4bd3731db170a12d940))

## [0.1.52](https://github.com/kicksideai/components/compare/work-v0.1.51...work-v0.1.52) (2026-11-25)


### Bug Fixes

* **work:** keep Planning snapshots stable across index rebuilds ([#451](https://github.com/kicksideai/components/issues/451)) ([6fafe2b](https://github.com/kicksideai/components/commit/6fafe2bd2a9ca5c814a13a2c6293b9ba76024831))

## [0.1.51](https://github.com/kicksideai/components/compare/work-v0.1.50...work-v0.1.51) (2026-11-24)


### Bug Fixes

* **work:** reconcile plugin projections on Hub updates ([#448](https://github.com/kicksideai/components/issues/448)) ([f100eb6](https://github.com/kicksideai/components/commit/f100eb63cb9d82377eaedbc49ab600b1e2980fc4))

## [0.1.50](https://github.com/kicksideai/components/compare/work-v0.1.49...work-v0.1.50) (2026-11-24)


### Bug Fixes

* **work:** probe plugin scopes by item key ([#433](https://github.com/kicksideai/components/issues/433)) ([f65a935](https://github.com/kicksideai/components/commit/f65a935c69dfc0e515a051be7d9d98400e162321))

## [0.1.49](https://github.com/kicksideai/components/compare/work-v0.1.48...work-v0.1.49) (2026-11-24)


### Bug Fixes

* **work:** keep plugin projections current for restricted items ([#432](https://github.com/kicksideai/components/issues/432)) ([5e8b193](https://github.com/kicksideai/components/commit/5e8b1939b361a9b0d87c539df6a91452c380a0a2))

## [0.1.48](https://github.com/kicksideai/components/compare/work-v0.1.47...work-v0.1.48) (2026-11-24)


### Features

* group plugins by purpose in Work and PIM administration ([#415](https://github.com/kicksideai/components/issues/415)) ([cfc263e](https://github.com/kicksideai/components/commit/cfc263ed9c5586c935a9b07be8cc1e94a88360a5))

## [0.1.47](https://github.com/kicksideai/components/compare/work-v0.1.46...work-v0.1.47) (2026-11-24)


### Bug Fixes

* **work:** validate provider configuration through schema admission ([#422](https://github.com/kicksideai/components/issues/422)) ([fa1f1f3](https://github.com/kicksideai/components/commit/fa1f1f3b408a2d63163a71f2705ed80f928c1b4f))

## [0.1.46](https://github.com/kicksideai/components/compare/work-v0.1.45...work-v0.1.46) (2026-11-24)


### Bug Fixes

* **work:** require review before removing populated fields ([#414](https://github.com/kicksideai/components/issues/414)) ([1b3c70d](https://github.com/kicksideai/components/commit/1b3c70d4481be97950fbca93494268e2a34d008b))

## [0.1.45](https://github.com/kicksideai/components/compare/work-v0.1.44...work-v0.1.45) (2026-11-23)


### Bug Fixes

* **work:** discover board consumer extensions ([#397](https://github.com/kicksideai/components/issues/397)) ([1461585](https://github.com/kicksideai/components/commit/1461585147a28febe25bfdd738946beeeda5adb3))

## [0.1.44](https://github.com/kicksideai/components/compare/work-v0.1.43...work-v0.1.44) (2026-11-22)


### Bug Fixes

* share plugin schema resolution across Work and PIM ([#392](https://github.com/kicksideai/components/issues/392)) ([bc4fc6a](https://github.com/kicksideai/components/commit/bc4fc6aabf3fdce07483dded778b5d9bed0cca72))

## [0.1.43](https://github.com/kicksideai/components/compare/work-v0.1.42...work-v0.1.43) (2026-11-22)


### Bug Fixes

* **work:** share test helpers and drive stale timers directly ([#386](https://github.com/kicksideai/components/issues/386)) ([7bc9b57](https://github.com/kicksideai/components/commit/7bc9b5767fdc4b8a414e381daf1c899888ba9e10))

## [0.1.42](https://github.com/kicksideai/components/compare/work-v0.1.41...work-v0.1.42) (2026-11-22)


### Bug Fixes

* **work:** separate pack and service boundaries ([#382](https://github.com/kicksideai/components/issues/382)) ([94e4fc5](https://github.com/kicksideai/components/commit/94e4fc59b4a64ba781a23f80c12f83e782b92dab))

## [0.1.41](https://github.com/kicksideai/components/compare/work-v0.1.40...work-v0.1.41) (2026-11-22)


### Bug Fixes

* **work:** prepare plugin schemas and propagate rollup errors ([#375](https://github.com/kicksideai/components/issues/375)) ([9f7a8d5](https://github.com/kicksideai/components/commit/9f7a8d53abd570816af0b7863461607ca2305eb7))

## [0.1.40](https://github.com/kicksideai/components/compare/work-v0.1.39...work-v0.1.40) (2026-11-22)


### Bug Fixes

* **work:** consolidate template vocabulary, delivery and receipts ([#379](https://github.com/kicksideai/components/issues/379)) ([c50fa98](https://github.com/kicksideai/components/commit/c50fa98c94ea7efad0ba25acde17c2790f6af5d7))

## [0.1.39](https://github.com/kicksideai/components/compare/work-v0.1.38...work-v0.1.39) (2026-11-22)


### Bug Fixes

* **work:** consolidate apply receipts, relation ordering and comment reads ([#374](https://github.com/kicksideai/components/issues/374)) ([0f05a13](https://github.com/kicksideai/components/commit/0f05a138dc4ef029f64f199ec5baa6ec26f95dc3))

## [0.1.38](https://github.com/kicksideai/components/compare/work-v0.1.37...work-v0.1.38) (2026-11-22)


### Bug Fixes

* **work:** streamline reads and contract vocabulary ([#367](https://github.com/kicksideai/components/issues/367)) ([0e9f113](https://github.com/kicksideai/components/commit/0e9f11333ab1ee09fc4061f7d6fda3eb338dc1f6))

## [0.1.37](https://github.com/kicksideai/components/compare/work-v0.1.36...work-v0.1.37) (2026-11-22)


### Bug Fixes

* **work-admin:** consolidate admin validation and stabilize queue tests ([#365](https://github.com/kicksideai/components/issues/365)) ([33e9876](https://github.com/kicksideai/components/commit/33e98763b0e73ef2114940c7581f1e504468430f))

## [0.1.36](https://github.com/kicksideai/components/compare/work-v0.1.35...work-v0.1.36) (2026-11-22)


### Bug Fixes

* **work:** keep move subtree lookups on the item primary key ([#357](https://github.com/kicksideai/components/issues/357)) ([ee3d91a](https://github.com/kicksideai/components/commit/ee3d91a95a39323c1060c723fd05618e5eab03d6))

## [0.1.35](https://github.com/kicksideai/components/compare/work-v0.1.34...work-v0.1.35) (2026-11-22)


### Bug Fixes

* **work:** satisfy module conventions and refresh dependency notices ([#355](https://github.com/kicksideai/components/issues/355)) ([604a745](https://github.com/kicksideai/components/commit/604a745e711ffe4d38f506052bfc2b0fbcd6a896))

## [0.1.34](https://github.com/kicksideai/components/compare/work-v0.1.33...work-v0.1.34) (2026-11-22)


### Bug Fixes

* unify Work Admin plugin and link settings ([#351](https://github.com/kicksideai/components/issues/351)) ([e781c75](https://github.com/kicksideai/components/commit/e781c756f27b08071a1ac41e168c0eb074192211))

## [0.1.33](https://github.com/kicksideai/components/compare/work-v0.1.32...work-v0.1.33) (2026-11-21)


### Features

* **work:** adopt reviewed transition command rules ([03d3a77](https://github.com/kicksideai/components/commit/03d3a77f4bb27ff9db7da39fa3b6002145804b12))
* **work:** guard named transitions against schema changes ([9adf45d](https://github.com/kicksideai/components/commit/9adf45dfccfcd6fc8ffbe424e5f0632cdc5e2238))

## [0.1.32](https://github.com/kicksideai/components/compare/work-v0.1.31...work-v0.1.32) (2026-11-21)


### Bug Fixes

* **work:** enforce prepared transitions and preserve command compatibility ([#304](https://github.com/kicksideai/components/issues/304)) ([fddde16](https://github.com/kicksideai/components/commit/fddde162787404aeec738ed0c80cc40b86ceefa3))

## [0.1.31](https://github.com/kicksideai/components/compare/work-v0.1.30...work-v0.1.31) (2026-11-21)


### Bug Fixes

* **work:** consolidate grouped reads and index move planning ([#300](https://github.com/kicksideai/components/issues/300)) ([937c340](https://github.com/kicksideai/components/commit/937c340552bdd7df8a80840985dee21ea4032456))
* **work:** expose named plugin recovery ([#284](https://github.com/kicksideai/components/issues/284)) ([a90146a](https://github.com/kicksideai/components/commit/a90146ab577061cd05a123e6977bb1e25c5799bf))
* **work:** unify command and continuation contracts ([#291](https://github.com/kicksideai/components/issues/291)) ([d6b2fa7](https://github.com/kicksideai/components/commit/d6b2fa7430d4539207f39bcd96870f8f2b53f41b))

## [0.1.30](https://github.com/kicksideai/components/compare/work-v0.1.29...work-v0.1.30) (2026-11-21)


### Bug Fixes

* **work:** bound grouped reads, search, move edges and board discovery ([#289](https://github.com/kicksideai/components/issues/289)) ([c171f3e](https://github.com/kicksideai/components/commit/c171f3e26ade8ef043efdbecbf6fb7c589c6b6e0))
* **work:** move template storage and sprint routes to their owners ([#286](https://github.com/kicksideai/components/issues/286)) ([691a489](https://github.com/kicksideai/components/commit/691a489435dacfc553c7fe2dd72817adf6b8c18c))
* **work:** retain ownership of the published sprint routes ([#295](https://github.com/kicksideai/components/issues/295)) ([25eed73](https://github.com/kicksideai/components/commit/25eed7373da8e95ba0d3511a1d451416a678cb77))

## [0.1.29](https://github.com/kicksideai/components/compare/work-v0.1.28...work-v0.1.29) (2026-11-21)


### Bug Fixes

* **work:** bound waits, stage reads, alias resolution and search writes ([#287](https://github.com/kicksideai/components/issues/287)) ([66d4b19](https://github.com/kicksideai/components/commit/66d4b196c6249cba691a79df5d1185d0c9c78723))

## [0.1.28](https://github.com/kicksideai/components/compare/work-v0.1.27...work-v0.1.28) (2026-11-21)


### Bug Fixes

* **work:** harden third-party plugin lifecycle and callbacks ([#279](https://github.com/kicksideai/components/issues/279)) ([14e93d5](https://github.com/kicksideai/components/commit/14e93d516acbd8f2a2e6283dc226e02c58e315dd))
* **work:** type schema narrowing and stabilize harness checks ([#283](https://github.com/kicksideai/components/issues/283)) ([87a3a63](https://github.com/kicksideai/components/commit/87a3a636b1ec63d38bce9adee8e0368caddc19e7))

## [0.1.27](https://github.com/kicksideai/components/compare/work-v0.1.26...work-v0.1.27) (2026-11-21)


### Bug Fixes

* **work:** enforce process-only transitions and typed relations ([#271](https://github.com/kicksideai/components/issues/271)) ([fd3b221](https://github.com/kicksideai/components/commit/fd3b221c527edd9a8e8baa625768f072ca975cd1))
* **work:** support recoverable agent pipelines ([#270](https://github.com/kicksideai/components/issues/270)) ([2be8562](https://github.com/kicksideai/components/commit/2be8562ed54dd0d24e9e86cd0b4adc1832e36fdc))

## [0.1.26](https://github.com/kicksideai/components/compare/work-v0.1.25...work-v0.1.26) (2026-11-20)


### Bug Fixes

* **work:** bind boards to registered UI apps ([#266](https://github.com/kicksideai/components/issues/266)) ([7f8d525](https://github.com/kicksideai/components/commit/7f8d52524b3cdaa344977a19ed2819ae0ec31507))
* **work:** migrate stored board UI bindings ([#268](https://github.com/kicksideai/components/issues/268)) ([6e56b18](https://github.com/kicksideai/components/commit/6e56b1895ebf2067a2b500799fcb517c685e9580))

## [0.1.25](https://github.com/kicksideai/components/compare/work-v0.1.24...work-v0.1.25) (2026-11-20)


### Bug Fixes

* **work:** distinguish top-level placement from user item types ([51da163](https://github.com/kicksideai/components/commit/51da1630383ca9d7ffbea2102339262dbc1c52ca))
* **work:** distinguish top-level placement from user item types ([5c23889](https://github.com/kicksideai/components/commit/5c238899816bd81eb3bb791c8f24cd5bb4aac726))
* **work:** validate stored references when adopting target types ([180f13e](https://github.com/kicksideai/components/commit/180f13eabf7897034dd1679794ec87e43327eaa5))
* **work:** validate stored references when adopting target types ([ce01e5c](https://github.com/kicksideai/components/commit/ce01e5c2bdacb48fa1194d349a7232c8555b58b6))

## [0.1.24](https://github.com/kicksideai/components/compare/work-v0.1.23...work-v0.1.24) (2026-11-20)


### Bug Fixes

* **work:** expose template and sprint planning operations over HTTP ([#251](https://github.com/kicksideai/components/issues/251)) ([3100463](https://github.com/kicksideai/components/commit/310046356f25aaafbd265ad6b1d0c12a10dce847))
* **work:** reuse the configured router for sprint HTTP endpoints ([#253](https://github.com/kicksideai/components/issues/253)) ([3e4a6dd](https://github.com/kicksideai/components/commit/3e4a6dd07576fee3eafd23dd2a00fb3aa366dede))

## [0.1.23](https://github.com/kicksideai/components/compare/work-v0.1.22...work-v0.1.23) (2026-11-20)


### Bug Fixes

* **work:** register plugin attachments under board custody ([#244](https://github.com/kicksideai/components/issues/244)) ([51cadeb](https://github.com/kicksideai/components/commit/51cadeb11ceb212b8d3429cf60eb9cded88ab03c))

## [0.1.22](https://github.com/kicksideai/components/compare/work-v0.1.21...work-v0.1.22) (2026-11-20)


### Bug Fixes

* **work:** register shared views under board custody ([#241](https://github.com/kicksideai/components/issues/241)) ([79877ac](https://github.com/kicksideai/components/commit/79877accd15f6c529c8765c05ca038031764e911))

## [0.1.21](https://github.com/kicksideai/components/compare/work-v0.1.20...work-v0.1.21) (2026-11-20)


### Bug Fixes

* **work:** add versioned task templates and recurring creation ([#217](https://github.com/kicksideai/components/issues/217)) ([8d23046](https://github.com/kicksideai/components/commit/8d230462b16c9bad165deb49c7d38305317c5ebe))

## [0.1.20](https://github.com/kicksideai/components/compare/work-v0.1.19...work-v0.1.20) (2026-11-20)


### Bug Fixes

* **work:** include plugin configuration in pack discovery ([ce206ea](https://github.com/kicksideai/components/commit/ce206ea183a532a79255bbf3a10d2c6557937bbf))

## [0.1.19](https://github.com/kicksideai/components/compare/work-v0.1.18...work-v0.1.19) (2026-11-20)


### Bug Fixes

* **work:** add cross-board saved views and bound bulk selections ([#216](https://github.com/kicksideai/components/issues/216)) ([610e34f](https://github.com/kicksideai/components/commit/610e34ff4c542d180753dd59a3bbd60933965353))

## [0.1.18](https://github.com/kicksideai/components/compare/work-v0.1.17...work-v0.1.18) (2026-11-20)


### Features

* **work-planning:** add sprint and milestone planning ([097cf0b](https://github.com/kicksideai/components/commit/097cf0b21b87646cd0d10d985421913c8336ad23))

## [0.1.17](https://github.com/kicksideai/components/compare/work-v0.1.16...work-v0.1.17) (2026-11-20)


### Features

* **work-search:** ship lexical search for Work boards ([4fb9581](https://github.com/kicksideai/components/commit/4fb95812b365125078b9f7de608dbffcbde4585d))

## [0.1.16](https://github.com/kicksideai/components/compare/work-v0.1.15...work-v0.1.16) (2026-11-20)


### Features

* **work:** page grouped queries and sum measures ([#192](https://github.com/kicksideai/components/issues/192)) ([c0b0349](https://github.com/kicksideai/components/commit/c0b0349523e87ea2243466fe8f4544c1406cba5e))


### Bug Fixes

* **work:** derive tool schemas from contract vocabulary ([#227](https://github.com/kicksideai/components/issues/227)) ([d04e69b](https://github.com/kicksideai/components/commit/d04e69b1ab4bc9e78eb9f9391912f99967122bf1))

## [0.1.15](https://github.com/kicksideai/components/compare/work-v0.1.14...work-v0.1.15) (2026-11-20)


### Bug Fixes

* **work:** return custom field type descriptors ([#219](https://github.com/kicksideai/components/issues/219)) ([c4422a4](https://github.com/kicksideai/components/commit/c4422a496860722fed415503a797f91ef5421998))
* **work:** version plugin contracts and replay retained events ([#183](https://github.com/kicksideai/components/issues/183)) ([2e5d59c](https://github.com/kicksideai/components/commit/2e5d59c7ffaf35650047822d7e29d9ad426cc469))

## [0.1.14](https://github.com/kicksideai/components/compare/work-v0.1.13...work-v0.1.14) (2026-11-20)


### Bug Fixes

* **work:** scope key reads and seek link pages ([14fcec0](https://github.com/kicksideai/components/commit/14fcec06cc914cc22fd68bd9b33c1c557908cc03))

## [0.1.13](https://github.com/kicksideai/components/compare/work-v0.1.12...work-v0.1.13) (2026-11-20)


### Bug Fixes

* **work:** constrain item tools and publish mutation outcomes ([876705c](https://github.com/kicksideai/components/commit/876705c3622c53f274ddef0a43d33054832545dd))

## [0.1.12](https://github.com/kicksideai/components/compare/work-v0.1.11...work-v0.1.12) (2026-11-20)


### Features

* **work:** expose per-field edit capabilities ([68de4c4](https://github.com/kicksideai/components/commit/68de4c4d46ab4b782a2fa4e4607572512e5d47f9))

## [0.1.11](https://github.com/kicksideai/components/compare/work-v0.1.10...work-v0.1.11) (2026-11-20)


### Bug Fixes

* **work:** allow saving every application default ([5b68334](https://github.com/kicksideai/components/commit/5b683342050c6d9b64dfad1b92ad104f7fa393b9))
* **work:** restore feed continuation and operation tracking ([#180](https://github.com/kicksideai/components/issues/180)) ([fd23628](https://github.com/kicksideai/components/commit/fd236284486fbd2b67da74f4037db3472cd9c974))

## [0.1.10](https://github.com/kicksideai/components/compare/work-v0.1.9...work-v0.1.10) (2026-11-20)


### Bug Fixes

* **work:** invalidate cross-board links and fence plugin scopes ([#177](https://github.com/kicksideai/components/issues/177)) ([71366a4](https://github.com/kicksideai/components/commit/71366a4d5da7f45af17602776b4ae9208fa920e0))
* **work:** preserve stage reports when routing is refused ([#181](https://github.com/kicksideai/components/issues/181)) ([cb12c63](https://github.com/kicksideai/components/commit/cb12c6352b25405cb8e5eafe3486cbeda69547ad))

## [0.1.9](https://github.com/kicksideai/components/compare/work-v0.1.8...work-v0.1.9) (2026-11-19)


### Bug Fixes

* **work:** validate board creation and allow visibility removal ([e7b5f5e](https://github.com/kicksideai/components/commit/e7b5f5ea22e667dd3ad6409e7a30b3b6adb0cd4d))

## [0.1.8](https://github.com/kicksideai/components/compare/work-v0.1.7...work-v0.1.8) (2026-11-19)


### Bug Fixes

* **work:** acknowledge writes at their committed sequence ([162a37b](https://github.com/kicksideai/components/commit/162a37b31a6b085a6076e640049b5a6887b86938))

## [0.1.7](https://github.com/kicksideai/components/compare/work-v0.1.6...work-v0.1.7) (2026-11-19)


### Bug Fixes

* **work:** cancel the parked job when a move prepare conflicts ([#175](https://github.com/kicksideai/components/issues/175)) ([26a6a96](https://github.com/kicksideai/components/commit/26a6a96c575d044b32dcdb0866a9dc0ef29bf2bb))

## [0.1.6](https://github.com/kicksideai/components/compare/work-v0.1.5...work-v0.1.6) (2026-11-19)


### Bug Fixes

* **work:** release move keys after prepare conflicts ([#173](https://github.com/kicksideai/components/issues/173)) ([d9a999a](https://github.com/kicksideai/components/commit/d9a999ab0c6d5d723d8f2dbc65038e913787e3a9))

## [0.1.5](https://github.com/kicksideai/components/compare/work-v0.1.4...work-v0.1.5) (2026-11-19)


### Bug Fixes

* **work:** harden public API correctness ([#170](https://github.com/kicksideai/components/issues/170)) ([449814c](https://github.com/kicksideai/components/commit/449814c81a06d0773d0c50bde92f4e80e4c82b07))

## [0.1.4](https://github.com/kicksideai/components/compare/work-v0.1.3...work-v0.1.4) (2026-11-19)


### Bug Fixes

* **work:** declare the registry admin grant as an object literal ([#140](https://github.com/kicksideai/components/issues/140)) ([7ff6406](https://github.com/kicksideai/components/commit/7ff6406c64725020adfc9a6ce6fec3d43cd7c7e7))
* **work:** enforce access across reads and stage delivery ([#159](https://github.com/kicksideai/components/issues/159)) ([6b440ec](https://github.com/kicksideai/components/commit/6b440ecfad04093ce4bf6e01aee8cdb20f96c45e))
* **work:** enforce schema admission and pack contracts ([#150](https://github.com/kicksideai/components/issues/150)) ([25e4f21](https://github.com/kicksideai/components/commit/25e4f21f2b8eb6aeddc22642c8cbdf850f3803e3))
* **work:** keep board projections advancing and scoped ([#148](https://github.com/kicksideai/components/issues/148)) ([19b47a6](https://github.com/kicksideai/components/commit/19b47a64da7b65fa10a7879b5287cb8488c1b967))
* **work:** pace fleet retention rediscovery ([#163](https://github.com/kicksideai/components/issues/163)) ([d1e328d](https://github.com/kicksideai/components/commit/d1e328d7fb510c72904bce5b8a485580c29f2aa5))
* **work:** preserve process outcomes and decisions ([#153](https://github.com/kicksideai/components/issues/153)) ([dddb0f1](https://github.com/kicksideai/components/commit/dddb0f16242970ab8ea9bfff5e7a011c7020da8f))
* **work:** preserve query order and index seeks under read budgets ([#160](https://github.com/kicksideai/components/issues/160)) ([77b8bb4](https://github.com/kicksideai/components/commit/77b8bb4ad63da177ac1a5044e65f8e10f63720c2))
* **work:** preserve retention and paging continuity ([#155](https://github.com/kicksideai/components/issues/155)) ([5c14750](https://github.com/kicksideai/components/commit/5c147502d53afac63d73a94c7ea69fd5f599f922))
* **work:** synchronize stage launches and preserve visit deadlines ([#156](https://github.com/kicksideai/components/issues/156)) ([466a2fd](https://github.com/kicksideai/components/commit/466a2fdfddb34118bdc566ee38d6407aeff72daa))

## [0.1.3](https://github.com/kicksideai/components/compare/work-v0.1.2...work-v0.1.3) (2026-11-17)


### Features

* **work:** bind stages to Flows and complete launched runs ([#132](https://github.com/kicksideai/components/issues/132)) ([784936f](https://github.com/kicksideai/components/commit/784936f2ec8532fbd997c84dbba8001be59b94fe))


### Bug Fixes

* **work-admin:** correct board creation and settings workflows ([#124](https://github.com/kicksideai/components/issues/124)) ([a89f79f](https://github.com/kicksideai/components/commit/a89f79fb67aad3ce2fa69c948e32ee6beaa96f32))
* **work:** confirm destructive retention decreases ([#136](https://github.com/kicksideai/components/issues/136)) ([c1e05cc](https://github.com/kicksideai/components/commit/c1e05ccf8f7ef59a882bbb1e36fa70e05e9ec4c7))

## [0.1.2](https://github.com/kicksideai/components/compare/work-v0.1.1...work-v0.1.2) (2026-11-17)


### Bug Fixes

* run on wippy 0.3.64a with linear whitespace trims ([#120](https://github.com/kicksideai/components/issues/120)) ([edc935d](https://github.com/kicksideai/components/commit/edc935d50078c907bd9d623d8cfb5b4abd8b31fe))
* **work:** complete administration traits and tool schemas ([#123](https://github.com/kicksideai/components/issues/123)) ([3e9785c](https://github.com/kicksideai/components/commit/3e9785c48822259ac73854e5f6554bbb90fe1a68))
* **work:** publish comment snapshots in the declared feed shape ([#125](https://github.com/kicksideai/components/issues/125)) ([cd8e49b](https://github.com/kicksideai/components/commit/cd8e49bc3c3843561c605e061dd8c90574ae7791))

## [0.1.1](https://github.com/kicksideai/components/compare/work-v0.1.0...work-v0.1.1) (2026-11-15)


### Features

* **work:** add the Work board engine ([#110](https://github.com/kicksideai/components/issues/110)) ([28ad1d7](https://github.com/kicksideai/components/commit/28ad1d742322113a7fa1a82603300da49718747a))


### Bug Fixes

* **work:** exclude test application namespaces from the package ([#111](https://github.com/kicksideai/components/issues/111)) ([6a22f9f](https://github.com/kicksideai/components/commit/6a22f9f010cfbfe6519e8f4c943dc9546a77b984))
* **work:** harden authority, replay and bounded storage ([#112](https://github.com/kicksideai/components/issues/112)) ([229de0f](https://github.com/kicksideai/components/commit/229de0fd532636f9bf9bd5553233d71cfe9689ad))
