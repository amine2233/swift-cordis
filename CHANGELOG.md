# [1.2.0](https://github.com/amine2233/swift-cordis/compare/1.1.0...1.2.0) (2026-12-24)


## Features


* add mermaid, graphviz and metrics visitors (#24) ([fb6d1fb](https://github.com/amine2233/swift-cordis/commit/fb6d1fbb1d19c6c7f85ea8d94f46175e6a19ad4f))
* add explicit graph validation (#23) ([8f74c9c](https://github.com/amine2233/swift-cordis/commit/8f74c9c0264862f734bb6101631f8b0277a7faf9))


# [1.1.0](https://github.com/amine2233/swift-cordis/compare/1.0.0...1.1.0) (2026-12-24)


## Features


* add on-demand dependency diagnostics (#20) ([3d214e6](https://github.com/amine2233/swift-cordis/commit/3d214e689ff4a6d21295869d1be69717d56aac0a))


# 1.0.0 (2026-12-17)


## Features


* add CordisShowcase pluggable iOS, iPadOS and macOS app (#17) ([246256b](https://github.com/amine2233/swift-cordis/commit/246256b9b52f5b5aa265023c806eb6226554960d))
* add CordisTesting test-support module (Proposal 0013) (#12) ([a07ccd4](https://github.com/amine2233/swift-cordis/commit/a07ccd4fe06ad1f9ef6fa4d92277be157b9f4860))
* track provider occurrences and add in-place service update (Proposal 0009) (#10) ([bb09851](https://github.com/amine2233/swift-cordis/commit/bb098514f51a32db7a918aa6146917bfef1ff139))
* add declarative LoadPlan loader (Proposal 0006) (#7) ([cd5571c](https://github.com/amine2233/swift-cordis/commit/cd5571ccbee2a912f7bdf9964eda2281363ad188))
* skip no-op plugin updates (Proposal 0008) (#9) ([081ae22](https://github.com/amine2233/swift-cordis/commit/081ae225272d6d0c817e58788e26eee711791c6a))
* validate plugin config before update teardown (Proposal 0007) (#8) ([21d0987](https://github.com/amine2233/swift-cordis/commit/21d098719ff51ebdd6ce78d954651901ec00416c))
* add generation-owned timer effects (Proposal 0005) (#6) ([e6d9585](https://github.com/amine2233/swift-cordis/commit/e6d95855af4b3f88ba6949155f7a0f98c217938a))
* add read-only runtime snapshot (Proposal 0004) (#5) ([90af51a](https://github.com/amine2233/swift-cordis/commit/90af51ad73b06e069610cd73e7fe73c7c7389aaf))
* add service intercept layers (Proposal 0003) (#4) ([188200a](https://github.com/amine2233/swift-cordis/commit/188200a74a5a861c878eb3d648b50295e3ef860f))
* add zone-scoped event routing (Proposal 0002) (#3) ([0e826f0](https://github.com/amine2233/swift-cordis/commit/0e826f0909290a8fd15dfb5a3079ecd356f65866))
* report teardown failures and run every teardown (Proposal 0001) (#2) ([18d652d](https://github.com/amine2233/swift-cordis/commit/18d652d9a58d823a0b300f483fd579e57d98fce0))
* bootstrap swift-cordis with kernel, ServicePlugin sugar, demo, docs and release tooling ([0066d15](https://github.com/amine2233/swift-cordis/commit/0066d157307f07d513addeba92a5ec302d5b446d))
* first commit ([9670c3d](https://github.com/amine2233/swift-cordis/commit/9670c3de031d341a12144f6dd4b87b1f979acb41))


## Bug Fixes


* release the parent registration when a plugin handle is disposed (#18) ([70ccace](https://github.com/amine2233/swift-cordis/commit/70ccace6fc7238e6e59f39f87dbef9706c58abb6))
* undo registrations on a disposed scope before returning (#16) ([14832a3](https://github.com/amine2233/swift-cordis/commit/14832a3438d07923481149774bd927e1dea81b04))
* halt plugins stuck in a restart loop (#15) ([ba4ce14](https://github.com/amine2233/swift-cordis/commit/ba4ce14194ea55a39b58211a95db835f2f328f19))
* identify contexts and forks with graph-unique IDs (#14) ([54dcffe](https://github.com/amine2233/swift-cordis/commit/54dcffe58cbf4c28cef88cb3102c45017e9fdae2))
* keep disposed forks disposed across reentrant lifecycle calls (#13) ([901c4ec](https://github.com/amine2233/swift-cordis/commit/901c4ec09cbbb786bd90a8dcf13cc38ccb05406f))
* add lint task to run code and documentation checks in CI ([c6a951c](https://github.com/amine2233/swift-cordis/commit/c6a951c8f1a057094488d28d83f3ab9320aa2a14))


## Performance Improvements


* add CordisBench baseline and compare script (Proposal 0010) (#11) ([303f9e8](https://github.com/amine2233/swift-cordis/commit/303f9e81853903fd19606df755839fd2433a69da))


