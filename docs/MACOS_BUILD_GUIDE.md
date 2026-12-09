# SyncWeave — Native macOS (Darwin) Build & Development Guide

This guide describes how to set up a development environment and build SyncWeave
natively on macOS (Apple Silicon or Intel), without Docker or a Linux VM. It
mirrors `docs/WINDOWS_BUILD_GUIDE.md`; only the macOS-specific parts differ.

---

## 1. Prerequisites & Tool Installation

**JDK and installer JREs.** From the repository root, run:

```bash
./setup-jdk.sh
```

This saves the six IBM Semeru 21 JREs that `ant images` bundles into the install
packages (Linux x86_64 / s390x, AIX ppc64, Windows x64, and macOS **aarch64** and
**x86_64**) into `adks/ibm/jre`, which is ignored by git. `ant images` needs all
six. The script uses `curl` (shipped with macOS) or `wget`. On macOS it skips the
Linux build JDK that it fetches on Linux — macOS compiles with an installed macOS
JDK 21 instead (below), so nothing lands in `adks/ibm/jdk`.

**Other tools.** Install with [Homebrew](https://brew.sh/):

```bash
# Java 21 JDK (Temurin). Any JDK 21 — Temurin, Semeru, Oracle — works for compiling.
brew install --cask temurin@21

# Apache Ant (1.10.15+)
brew install ant

# Python 3 (for the TMS XML -> .properties conversion)
brew install python3

# Xcode Command Line Tools (provides the system clang; the macOS build uses no
# project C/C++ compile steps, but some tools expect the CLT to be present)
xcode-select --install
```

**lxml.** The TMS XML to `.properties` conversion runs
`tools/tmsxml_to_properties/tmsxml_to_properties.py`, which needs `lxml`.
Homebrew's Python forbids `pip install` into itself (PEP 668), so put `lxml` in a
repo-local virtualenv once. `setup_env.sh` adds this venv to `PATH` automatically
when it exists, and `.buildvenv` is ignored by git:

```bash
python3 -m venv .buildvenv
.buildvenv/bin/pip install lxml
```

---

## 2. Environment Configuration

Source the environment script in each new shell (`zsh` or `bash`). Without
`source` its settings are lost when it ends:

```bash
cd /path/to/SyncWeave
source setup_env.sh
```

The script reports `[OK]` or `[WARN]` for each item:

| Item | What `setup_env.sh` does |
| :--- | :--- |
| JDK | Keeps `JAVA_HOME` if it points to a JDK; otherwise looks in `adks/ibm/jdk/jdk-21*`, `/Library/Java/JavaVirtualMachines/temurin-21.jdk/...` and `semeru-21.jdk/...`, and common Linux paths. Puts its `bin` first on `PATH` |
| Ant | Keeps `ANT_HOME` if it has `lib/ant-launcher.jar`; otherwise looks in `ant/apache-ant-*` and the Homebrew locations. On Homebrew the jars are under `.../opt/ant/libexec`, so `ANT_HOME` is the `libexec` dir, not the `opt` dir |
| Ivy | Adds `-lib <checkout>/ivy/ivy.jar` to `ANT_ARGS`, unless `ivy.jar` is already in `ANT_HOME/lib` |
| Python / lxml | Prepends `.buildvenv/bin` to `PATH` when that venv has `lxml`, then reports the active `python3` and whether `lxml` imports |
| Other | Sets `SYNC_HOME` to the checkout and `TOOLS_HOME` to its `tools` folder (the Eclipse/OSGi build fails without `TOOLS_HOME`) |

---

## 3. Apache Ivy

Ivy must be on Ant's own classpath. `setup_env.sh` does that with `ANT_ARGS`, so
there is nothing to do. If you run Ant without `setup_env.sh`, set it yourself
(from the checkout root):

```bash
export ANT_ARGS="-lib $PWD/ivy/ivy.jar"
```

---

## 4. Building the Project

Run these in the shell where you sourced `setup_env.sh`.

### Step 1: Resolve dependencies
Download third-party JARs into `lib/ivy/` and fix their OSGi manifests:
```bash
ant resolve rename_jars
```

### Step 2: Developer build (`ant package`)
Compiles all Java code and OSGi bundles, and generates the Eclipse Configuration
Editor (CE) RCP archives:
```bash
ant package
```

**Key outputs from `ant package`:**
- `export/jars/` — core server and connector JARs (`miserver.jar`, `diserverapi.jar`, etc.)
- `export/osgi/embedded/` — OSGi plugin bundles
- `export/ce_eclipse/` — CE platform zips, one per config (see section 5)

### Step 3: Full release build (`ant images`)
Compiles Java, generates Javadocs, and creates the distributable bundles and the
install packages for every platform. It needs the six JREs from `setup-jdk.sh`
in `adks/ibm/jre`:
```bash
ant resolve rename_jars images
```

**Key outputs from `ant images`:**
- `ship/zip_bundles/` — distributable archives
- `ship/install/` — the six install packages:
  - `SyncWeave-<version>-macosx-aarch64.tgz`
  - `SyncWeave-<version>-macosx-x86_64.tgz`
  - `SyncWeave-<version>-linux-x86_64.tgz`
  - `SyncWeave-<version>-linux-s390x.tgz`
  - `SyncWeave-<version>-aix-ppc64.tgz`
  - `SyncWeave-<version>-win32-x86_64.zip`

**Files the build rewrites.** A build in your checkout rewrites a few committed
files: the jars in `lib/ivy` (`rename_jars`), `examples/MSOutlook/MSOutlookConnector.jar`,
and a `build.xml` under `tools/eclipse/eclipse_runtime` (PDE). Don't commit them;
put them back with:
```bash
git restore lib/ivy examples/MSOutlook/MSOutlookConnector.jar tools/eclipse
```

### Native Win32 components
The `compile-win32-*` targets are Windows-only (`if="isWindows"`) and are skipped
on macOS. The committed prebuilt Win32 binaries are packaged into the
`win32-x86_64` install package as-is; see `docs/WINDOWS_BUILD_GUIDE.md` to rebuild
them.

---

## 5. Configuration Editor (CE) RCP archives

`compile_ce_rcp` runs Eclipse PDE with `-Dconfigs` set to the host platform only,
but `ce_rcp/build.properties` builds archives for all four configs. On macOS,
`export/ce_eclipse/` holds:

- `eclipsece-macosx.cocoa.aarch64.zip`
- `eclipsece-macosx.cocoa.x86_64.zip`
- `eclipsece-linux.gtk.x86_64.zip`
- `eclipsece-win32.win32.x86_64.zip`

`rules_mk/project_setup.xml` maps `mac -> macosx/cocoa` and `arm64 -> aarch64`.
The platform-specific SWT and `core.filesystem` fragments come from the Eclipse
features automatically — no edits to `ce_rcp/features/com.ibm.tdi.feature/feature.xml`
are needed for macOS. Each macOS archive carries the right fragments:

- aarch64: `org.eclipse.swt.cocoa.macosx.aarch64`, `org.eclipse.core.filesystem.macosx`
- x86_64: `org.eclipse.swt.cocoa.macosx.x86_64`, `org.eclipse.core.filesystem.macosx`

To check after a build:
```bash
unzip -l export/ce_eclipse/eclipsece-macosx.cocoa.aarch64.zip | grep -E 'swt.cocoa|core.filesystem'
```

---

## 6. Running Unit & Verification Tests

```bash
cd unit_tests/bin
chmod +x *.sh
./runTestSuite.sh
./runcvt.sh
```

---

## 7. Troubleshooting macOS Build Issues

### 1. `Could not find or load main class org.apache.tools.ant.launch.Launcher`
`ANT_HOME` points at the Homebrew `opt/ant` dir instead of its `libexec` dir.
Unset it and re-source `setup_env.sh`, or set `ANT_HOME=/opt/homebrew/opt/ant/libexec`
(Intel: `/usr/local/opt/ant/libexec`).

### 2. `... /${project_env_vars.TOOLS_HOME}/eclipse/... does not exist`
`TOOLS_HOME` is not set. Source `setup_env.sh` (it exports `TOOLS_HOME`), or
`export TOOLS_HOME="$PWD/tools"`.

### 3. `ModuleNotFoundError: No module named 'lxml'` during the docs/TMS step
`lxml` is missing or the wrong `python3` is first on `PATH`. Create the build
venv (section 1) and re-source `setup_env.sh` so `.buildvenv/bin` leads `PATH`.
`error: externally-managed-environment` from `pip install lxml` means you are
installing into Homebrew's Python; use the venv instead.

### 4. Ivy errors (`taskdef ... ivy` not found, unresolved dependencies)
Ivy is not on Ant's classpath. Source `setup_env.sh`, or set
`ANT_ARGS="-lib $PWD/ivy/ivy.jar"` (section 3).

### 5. Targeting one macOS arch explicitly
```bash
ant -Dbaseos=macosx -Dbasews=cocoa -Dbasearch=aarch64 package   # or aarch64 -> x86_64
```

---

## Appendix A. Removing the build tools

To undo the setup from section 1. Work top-down: the repo-local items are always
safe to delete; the Homebrew tools and Command Line Tools may be used by other
projects, so remove them only if nothing else needs them.

### Repo-local (safe; all git-ignored)
Remove the lxml virtualenv, the downloaded runtimes, and the build output:
```bash
cd /path/to/SyncWeave
rm -rf .buildvenv adks/ibm/jre adks/ibm/jdk export ship
```
This also removes `lxml`, which only ever lived in `.buildvenv` (nothing was
installed into the system Python). Put back any build-rewritten committed files
if you have not already:
```bash
git restore lib/ivy examples/MSOutlook/MSOutlookConnector.jar tools/eclipse
```

### Homebrew tools
Remove only the ones no other project needs. Many tools depend on Python, so
Homebrew may refuse to remove it while something still uses it — that refusal is
expected; leave it installed in that case.
```bash
brew uninstall --cask temurin@21
brew uninstall ant
brew uninstall python3        # optional; often a dependency of other formulae
```
If you want to reclaim space from cached downloads afterwards:
```bash
brew autoremove
brew cleanup
```

### Xcode Command Line Tools
Only if you installed them just for this and nothing else needs them (git, many
dev tools do):
```bash
sudo rm -rf /Library/Developer/CommandLineTools
```

### Environment variables
`setup_env.sh` only sets variables for the shell it is sourced in; they vanish
when that shell closes. If you added `source setup_env.sh` (or any `JAVA_HOME` /
`ANT_HOME` exports) to `~/.zshrc` or `~/.bash_profile`, delete those lines.
