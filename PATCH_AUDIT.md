# Patch Audit — 2026-12-11

Audit of every active `.patch` file in `f-droid-patches/`, `play-store-patches/`, and `plugins/`
against fresh upstream clones (shallow, default branch HEAD).

## Environment

| Source | Commit audited |
| :--- | :--- |
| `termux/termux-app` | `5dbc6ec` |
| `termux/termux-tasker` | `dbf685f` |
| `termux/termux-float` | `75352bd` |
| `termux/termux-api` | `7d907a4` |
| `termux/termux-widget` | `b3aacb8` |
| `termux/termux-gui` | `be24a5f` |
| `termux/termux-packages` (f-droid) | `1cecaa1` |
| `termux-play-store/termux-apps` | `fea9fe2` |
| `termux-play-store/termux-packages` | `1d36a62` |

## Method

1. Shallow-cloned every upstream repository the patches target.
2. For each patch set, ran `patch -p1 --batch --forward --dry-run` in the same order the
   generator applies them (sorted filename order), then applied cumulatively.
3. Plugin patches were tested both before and after the base bootstrap patches; both orders
   apply cleanly.
4. A patch was marked **FAIL (Obsolete)** when `patch` reported "Reversed (or previously
   applied)" or when the current upstream file already contained the patch logic.
5. A patch was marked **FAIL (Rebase)** when the target still needed the change but the
   context/version had drifted.
6. Optional checks: download + hash verification for version-bump patches.

## Results

| Patch File | Status | Action Taken | Notes |
| :--- | :--- | :--- | :--- |
| `f-droid-patches/app-patches/auto-hide-extra-keys.patch` | PASS | Kept | Applies exactly. |
| `f-droid-patches/app-patches/increase-gradle-memory.patch` | PASS | Kept | Applies exactly. |
| `f-droid-patches/app-patches/local-bootstraps.patch` | PASS | Kept | Applies with a +2 line offset; context intact. |
| `f-droid-patches/app-patches/local-maven.patch` | PASS | Kept | Critical patch; applies with a +4 line offset. |
| `f-droid-patches/app-patches/local-termux-am-library.patch` | PASS | Kept | Applies with a +1 line offset. |
| `f-droid-patches/app-patches/local-termux-gui.patch` | PASS | Kept | Applies exactly. |
| `f-droid-patches/bootstrap-patches/build-bootstraps.patch` | PASS | Kept | Hunk #6 at offset -48; remaining hunks exact. |
| `f-droid-patches/bootstrap-patches/build-package-support-subpackages.patch` | PASS | Kept | Applied with fuzz 2; resulting sub-package lookup block verified correct. |
| `f-droid-patches/bootstrap-patches/docker-fixes.patch` | PASS | Kept | Small fuzz/offsets in toolchain, free-space and run-docker hunks; all target lines verified. |
| `f-droid-patches/bootstrap-patches/name-change-helper.patch` | PASS | Kept | Small offsets/fuzz; all four target regions verified. |
| `f-droid-patches/bootstrap-patches/opengl-actual-package.patch` | PASS | Kept | Applies exactly. |
| `f-droid-patches/bootstrap-patches/subversion-apr.patch` | PASS | Kept | Applies with a +1 line offset. |
| `play-store-patches/app-patches/local-bootstraps.patch` | PASS | Kept | Applies exactly to the play-store monorepo. |
| `play-store-patches/bootstrap-patches/apt-gitlab-mirror.patch` | FAIL (Rebase) | Updated | Rebased to apt `3.3.3`: salsa archive URL and new SHA-256. Tarball downloaded, `gzip -t` passed, SHA-256 verified (`41e52319906637…`). |
| `play-store-patches/bootstrap-patches/build-bootstraps.patch` | PASS | Kept | Applies exactly. |
| `play-store-patches/bootstrap-patches/build-package-support-subpackages.patch` | PASS | Kept | Applies exactly. |
| `play-store-patches/bootstrap-patches/docker-fixes.patch` | FAIL (Rebase) | Updated | Upstream deleted `termux_setup_toolchain_29.sh`; retargeted to `_30.sh` and regenerated all toolchain/free-space/run-docker hunks against play-store HEAD. |
| `play-store-patches/bootstrap-patches/enable-root-and-x11-packages.patch` | PASS | Kept | Applies exactly. |
| `play-store-patches/bootstrap-patches/name-change-helper.patch` | PASS | Kept | Applies exactly. |
| `play-store-patches/bootstrap-patches/opengl-actual-package.patch` | PASS | Kept | Applies exactly. |
| `play-store-patches/bootstrap-patches/valac-depend-gir.patch` | PASS | Kept | Applies exactly. |
| `plugins/gradle-project/f-droid-patches/bootstrap-patches/disable-mirrors.patch` | PASS | Kept | Applies exactly. |
| `plugins/gradle-project/f-droid-patches/bootstrap-patches/openjdk-minimal-bootstrap.patch` | FAIL (Rebase) | Updated | Upstream renamed `bzip2` → `libbz2` and drifted the bootstrap package list; regenerated the replaced block. Still reduces the bootstrap to `PACKAGES+=("openjdk-21")`. |
| `play-store-patches/bootstrap-patches/apr-util-1.6.5.patch` | FAIL (Obsolete) | Removed | Upstream is already `1.6.5` with the same SHA-256. |
| `play-store-patches/bootstrap-patches/bash-hostbuild.patch` | FAIL (Obsolete) | Removed | Upstream `packages/bash/build.sh` now exports `CC_FOR_BUILD="clang-${TERMUX_HOST_LLVM_MAJOR_VERSION}"`. |
| `play-store-patches/bootstrap-patches/foot-checksum.patch` | FAIL (Obsolete) | Removed | Upstream is now `1.28.0`; downloaded tarball SHA-256 matches upstream (`4296be40…`). |
| `play-store-patches/bootstrap-patches/golang-1.26.5.patch` | FAIL (Obsolete) | Removed | Upstream is now Go `1.27.2` (package and `termux_setup_golang.sh` agree). |
| `play-store-patches/bootstrap-patches/tar-autoreconf.patch` | FAIL (Obsolete) | Removed | Upstream tar is `1.35` revision `3`, quoted variables, and already runs `autoreconf -fi`. |
| `play-store-patches/bootstrap-patches/termux_download_ubuntu_packages.patch` | FAIL (Obsolete) | Removed | Upstream already defaults to `resolute`, and `libxml2` host build already uses `libfmt10 libspdlog1.15 libxapian30` at revision `1`. |

## Summary

- **23 active patches** remain; all apply successfully in the production order.
- **3 patches rebased** (`apt-gitlab-mirror`, `docker-fixes`, `openjdk-minimal-bootstrap`).
- **6 obsolete patches removed**; every feature they carried is present upstream.
- Plugin patches verified in both orderings (plugins→base and base→plugins).
- No `.rej` files produced; only expected offset/fuzz backups (`.orig`) inside the throwaway clones.
- `f-droid-patches/multi-window.patch.disabled` is intentionally excluded (not a `.patch` file)
  and remains outside the directory scanned by `apply_patches`.
