# Changelog

## [3.0.0](https://github.com/wsdjeg/tasks.nvim/compare/v2.0.1...v3.0.0) (2026-12-31)


### ⚠ BREAKING CHANGES

* requires code-runner.nvim with `keep` / `show` support, and the `tasks.background` module is gone.

### Features

* convert tasks into code-runner runners via code-runner.open() ([0688d2a](https://github.com/wsdjeg/tasks.nvim/commit/0688d2abd3e500e06c5d384fe623e6e1e4629644))
* **tasks:** handle background tasks and problem matchers in tasks.nvim ([a6a5fa1](https://github.com/wsdjeg/tasks.nvim/commit/a6a5fa17ecc530dacc73ec4a2c68fb0410a56ea0))


### Bug Fixes

* **make:** use -u NONE for install-deps to avoid toml circular dependency ([5d26a4c](https://github.com/wsdjeg/tasks.nvim/commit/5d26a4cd71ed3c563f4bfff196254220ac8a77b9))


### Code Refactoring

* hand all task execution to code-runner ([5a2d37c](https://github.com/wsdjeg/tasks.nvim/commit/5a2d37c7daf057a8990fadb3372fbe293850947b))


### Documentation

* **agents:** restore Test dependency table separator ([0bcce58](https://github.com/wsdjeg/tasks.nvim/commit/0bcce58d0c97d142a0b09a83da8d2758e6d861ae))
* **agents:** 修正 code-runner keep/show 语义说明 ([2158306](https://github.com/wsdjeg/tasks.nvim/commit/2158306e685b32016e7de10de70d38b3353ee923))
* document options.encoding and problem matcher properties ([6622366](https://github.com/wsdjeg/tasks.nvim/commit/66223662ea732d34deadc21cf5e06dacdcda37ba))
* improve README with features, multi-install, and structured sections ([81ea36d](https://github.com/wsdjeg/tasks.nvim/commit/81ea36d8a9c930a3afe7fb43105f6d7c46d36ef1))


### Tests

* replace mock toml with real toml.nvim and add comprehensive test coverage ([1a7c0be](https://github.com/wsdjeg/tasks.nvim/commit/1a7c0bed5c59afe3bbee51fb806ad4e437dcbc4d))
* **utils:** fix unify_path absolute path check for Windows ([c2c5e5c](https://github.com/wsdjeg/tasks.nvim/commit/c2c5e5c47b89e2b3bbd398a313a0cf208df7ce93))

## [2.0.1](https://github.com/wsdjeg/tasks.nvim/compare/v2.0.0...v2.0.1) (2025-11-23)


### Bug Fixes

* fix luarocks dependencies ([3ad9d18](https://github.com/wsdjeg/tasks.nvim/commit/3ad9d18a22e4253985f85e389ee7994f26550d20))

## [2.0.0](https://github.com/wsdjeg/tasks.nvim/compare/v1.0.0...v2.0.0) (2025-10-29)


### ⚠ BREAKING CHANGES

* **depends:** use upstream toml plugin

### Features

* add picker.nvim source ([285f8d5](https://github.com/wsdjeg/tasks.nvim/commit/285f8d5b96fe213ab61a9d3c8e0cc4c87f18d78f))


### Bug Fixes

* **depends:** use upstream toml plugin ([69bc0f9](https://github.com/wsdjeg/tasks.nvim/commit/69bc0f9a97ff7ad0f3748b23e511241f537455c3))
* fix docs ([4436d35](https://github.com/wsdjeg/tasks.nvim/commit/4436d359926f5c348d8646aea191e79c843e001d))
* fix sring format ([d4c4394](https://github.com/wsdjeg/tasks.nvim/commit/d4c439415f7556d0e5ce9c9b01b2782d1dd826b4))
* implement logger for tasks.nvim ([569d642](https://github.com/wsdjeg/tasks.nvim/commit/569d64295d3aedc90d85233b843cd0406a51df79))

## 1.0.0 (2025-03-13)


### Bug Fixes

* change file format ([1275b60](https://github.com/wsdjeg/tasks.nvim/commit/1275b601554c3d2bd80c5cc27bfe9cb0c68d8136))
