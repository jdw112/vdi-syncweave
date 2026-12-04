# SyncWeave Native Windows Build System Migration Plan

## Top-Level Overview
This plan establishes a robust, fully native Windows build and developer workflow for the SyncWeave (IBM Verify Directory Integrator / VDI) project while ensuring cross-platform architectural compatibility across Windows, Linux, and macOS.

SyncWeave is primarily a Java application (Java 11/17/21) built using Apache Ant and Apache Ivy, with native C/C++ components for Windows services and connectors (`src/com/ibm/di/Win32/`), Unix/C utility libraries (`ibm_vdi_unzip.c`), and an Eclipse Rich Client Platform (RCP) configuration editor (`ce_rcp/`). Currently, non-Windows environments build via Linux/WSL containers executing hardcoded `/bin/sh` shell scripts during Ant targets and hardcoded POSIX path separators.

The migration strategy resolves four core architectural pillars:
1. **Toolchain & Environment Standardization**: Native Windows prerequisites (JDK 11/17/21, Apache Ant 1.10.15+, MSVC Build Tools 2019/2022, Python 3) with PowerShell and Batch environment initializers.
2. **Build Configuration Modernization**: Decoupling hardcoded `/bin/sh` calls from `build.xml` using cross-platform Python scripts and Ant-native tasks, replacing hardcoded colon (`:`) classpath separators with Ant `<path>` / `${path.separator}`, and making Eclipse RCP OS/WS/arch dynamically selectable for Windows (`win32/win32/x86_64`), Linux (`linux/gtk/x86_64`), and macOS (`macosx/cocoa/x86_64` & `aarch64`).
3. **Native C/C++ Windows Compilation**: Updating and integrating Win32 service and connector compilation (`ibmdiservice.exe`, `NT4UserMetaDataConnector`, `DominoChangeDetectionConnector`, COMProxy) into Ant using modern MSVC 64-bit toolchains.
4. **Parity Verification & Documentation**: Comprehensive CVT/Unit test execution, binary and JAR artifact verification against WSL baseline outputs, and clear developer onboarding guides.

---

## Sub-Tasks

### Sub-Task 1: Environment & Toolchain Specification for Windows & macOS
- **Intent**: Define exact dependency requirements, toolchains, and environment bootstrap scripts (`setup_env.ps1`, `setup_env.sh`) that configure `JAVA_HOME`, `ANT_HOME`, `TOOLS_HOME`, and MSVC compiler environments without requiring WSL.
- **Expected Outcomes**:
  - Deterministic environment initialization across Windows PowerShell (5.1 and 7+) and Unix/macOS shells.
  - Automated detection of installed JDKs, Ant, Python 3, and Visual Studio / MSVC build tools.
- **Todo List**:
  1. Define version matrix: Java 11 (build compiler) / Java 17/21 (runtime targets), Ant 1.10.15+, Python 3.9+, Visual Studio 2019/2022 C++ Build Tools (Windows), and Clang/Xcode Command Line Tools (macOS).
  2. Create `setup_env.ps1` (Windows PowerShell 5.1 and PowerShell 7+) for Windows native environment variables and PATH setup.
  3. Update `non_docker_build.sh` and create `setup_env.sh` for POSIX/macOS compatibility.
  4. Implement automated detection of `vcvarsall.bat` / MSVC environment in Windows bootstrap scripts.
- **Relevant Context**:
  - `non_docker_build.sh`
  - `bin/setupCmdLine.bat`
  - `bin/setupCmdLine.sh`
- **Status**: [x] done

### Sub-Task 2: Cross-Platform Build Helper Script Migration
- **Intent**: Eliminate hardcoded `/bin/sh` calls in `build.xml` by converting shell scripts (`update_manifest.sh`, `fix_osgi_bundles.sh`, `patch_axis2_kernel.sh`, `patch_osgi_ee_profiles.sh`) into cross-platform Python 3 scripts or Ant-native XML tasks.
- **Expected Outcomes**:
  - `build.xml` executes reliably on Windows (cmd.exe / PowerShell), Linux, and macOS without requiring `/bin/sh`, WSL, Cygwin, or Git Bash.
  - Manifest modification, JAR repackaging, Axis2 XML patching, and OSGi profile generation execute identically across platforms.
- **Todo List**:
  1. Convert `build/scripts/update_manifest.sh` into `build/scripts/update_manifest.py` (zip/manifest manipulation via Python `zipfile`).
  2. Convert `build/scripts/fix_osgi_bundles.sh` into `build/scripts/fix_osgi_bundles.py` (cross-platform JAR extraction, manifest replacement, repackaging).
  3. Standardize `build/scripts/patch_axis2_kernel.sh` into `build/scripts/patch_axis2_kernel.py`.
  4. Convert `build/scripts/patch_osgi_ee_profiles.sh` into `build/scripts/patch_osgi_ee_profiles.py`.
  5. Refactor `build.xml` `rename_jars` and `init` targets to invoke Python executable via `${python.exec}` or OS-independent `<exec>` definitions.
- **Relevant Context**:
  - `build.xml:211-233`
  - `build/scripts/update_manifest.sh`
  - `build/scripts/fix_osgi_bundles.sh`
  - `build/scripts/patch_axis2_kernel.sh`
  - `build/scripts/patch_osgi_ee_profiles.sh`
- **Status**: [x] done

### Sub-Task 3: Path Separators, Line Endings, and File System Compatibility
- **Intent**: Fix path-related incompatibilities including hardcoded colon (`:`) classpath separators, file separator assumptions, and CRLF/LF line ending handling during packaging.
- **Expected Outcomes**:
  - Windows drive letters (`C:\...`) do not break classpath definitions.
  - Ant targets execute without string-splitting errors.
  - Packaged archives maintain proper LF endings for shell scripts and CRLF for batch files regardless of the host OS where the build was run.
- **Todo List**:
  1. Refactor `rules_mk/tools_setup.xml` properties (`root.tms_props_jars`, `root.tms_sgml_jars`, `sca_src_paths`) from colon-delimited strings to Ant `<path>` structures with `<fileset>` and `<pathelement>`.
  2. Update `pathconvert` tasks in `rules_mk/tools_setup.xml` to dynamically use `${path.separator}` instead of hardcoded `pathsep=":"`.
  3. Ensure all `<fixcrlf>` tasks in `build.xml` and `rules_mk/install_zip_rules.xml` explicitly specify `eol="crlf"` for `.bat`/`.cmd` files and `eol="lf"` for `.sh`/scripts regardless of build OS.
  4. Verify case-sensitivity in Ant file includes/excludes to avoid Windows-specific casing drift.
- **Relevant Context**:
  - `rules_mk/tools_setup.xml:45,55,87,92`
  - `rules_mk/install_zip_rules.xml:96-209,559`
  - `build.xml:1232-1234`
- **Status**: [x] done

### Sub-Task 4: Dynamic Eclipse RCP Build Configuration for Windows, macOS, and Linux
- **Intent**: Update Eclipse PDE build macros in `rules_mk/eclipse_rules.xml` to dynamically select target OS (`baseos`), window system (`basews`), and architecture (`basearch`) based on the host operating system or target property override.
- **Expected Outcomes**:
  - Eclipse RCP builds target `win32/win32/x86_64` on Windows.
  - Eclipse RCP builds target `linux/gtk/x86_64` on Linux.
  - Eclipse RCP builds target `macosx/cocoa/x86_64` or `macosx/cocoa/aarch64` on macOS.
- **Todo List**:
  1. Add OS/architecture detection logic in `rules_mk/project_setup.xml` setting `target.os`, `target.ws`, and `target.arch`.
  2. Parameterize `rules_mk/eclipse_rules.xml` macro `build_eclipse_plugin` and `build_eclipse_plugin_updatesite` to use `${target.os}`, `${target.ws}`, and `${target.arch}` instead of hardcoded `linux/gtk/x86_64`.
  3. Ensure PDE launcher invocation works with both Windows path syntax (`java.exe`) and POSIX paths.
- **Relevant Context**:
  - `rules_mk/eclipse_rules.xml:41,62`
  - `rules_mk/project_setup.xml`
- **Status**: [x] done

### Sub-Task 5: Native Win32 C/C++ Build Toolchain Modernization
- **Intent**: Modernize Windows native C/C++ compilation for `src/com/ibm/di/Win32/` components (`WinService`, `NT4UserMetaDataConnector`, `DominoChangeDetectionConnector`, `automation/win32`) from legacy Visual Studio 9.0 (2008) to modern MSVC (Visual Studio 2019/2022 / Build Tools) with 64-bit support.
- **Expected Outcomes**:
  - Native Windows binaries (`ibmdiservice.exe`, `ibmdiservice.pdb`, DLLs) compile cleanly with modern MSVC compilers (cl.exe, link.exe, mc.exe, rc.exe).
  - Clean integration into Ant via a dedicated `<target name="compile-win32-native">` that runs conditionally when building on Windows.
- **Todo List**:
  1. Update `src/com/ibm/di/Win32/WinService/build.bat` to detect modern Visual Studio installations (via `vswhere.exe` or standard VC paths) and run 64-bit `nmake.exe /f Makefile64`.
  2. Modernize compiler and linker flags in `Makefile64` across all Win32 subprojects (`/EHsc`, `/W3`, `/O2`, modern SDK library links like `Advapi32.lib`, `Netapi32.lib`, `Ole32.lib`, `OleAut32.lib`).
  3. Update `NT4UserMetaDataConnector` and `DominoChangeDetectionConnector` makefiles to support MSVC 64-bit compilation with JDK JNI headers (`%JAVA_HOME%\include` and `%JAVA_HOME%\include\win32`).
  4. Add Ant target in `build.xml` to trigger Win32 compilation when running on Windows.
- **Relevant Context**:
  - `src/com/ibm/di/Win32/WinService/build.bat`
  - `src/com/ibm/di/Win32/WinService/Makefile64`
  - `src/com/ibm/di/Win32/NT4UserMetaDataConnector/build.bat`
  - `src/com/ibm/di/Win32/DominoChangeDetectionConnector/build.bat`
- **Status**: [x] done

### Sub-Task 6: Build Verification, Parity Testing, and Developer Documentation
- **Intent**: Validate that artifacts generated from native Windows builds match WSL/Linux build outputs, execute unit/CVT test suites natively on Windows, and provide comprehensive documentation.
- **Expected Outcomes**:
  - Complete verification that JARs, bundles, and product images generated on native Windows match WSL baseline outputs.
  - Native Windows test execution scripts (`runTestSuite.bat`, `runcvt.bat`) work without error.
  - Step-by-step developer guides published in `docs/` and root README.
- **Todo List**:
  1. Run native Windows build target (`ant init compile package images`) and verify output directories (`export/`, `ship/`).
  2. Perform binary/checksum comparison of Java JARs and metadata against WSL baseline builds.
  3. Execute `unit_tests/bin/runTestSuite.bat` and `unit_tests/bin/runcvt.bat` under native Windows environment.
  4. Create `docs/WINDOWS_BUILD_GUIDE.md` detailing tool installation, configuration, build commands, and troubleshooting.
  5. Document macOS build instructions and prerequisites in `docs/MACOS_BUILD_GUIDE.md`.
- **Relevant Context**:
  - `unit_tests/bin/runTestSuite.bat`
  - `unit_tests/bin/runcvt.bat`
  - `docs/`
- **Status**: [x] done
