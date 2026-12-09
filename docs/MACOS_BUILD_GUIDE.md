# SyncWeave — Native macOS (Darwin) Build & Development Guide

This guide describes how to set up a development environment and build SyncWeave natively on macOS (Apple Silicon or Intel).

---

## 1. Prerequisites & Tool Installation

Install the required tools using [Homebrew](https://brew.sh/):

```bash
# 1. Java 21 JDK (Temurin)
brew install --cask temurin@21

# 2. Apache Ant
brew install ant

# 3. Python 3
brew install python3

# 4. Xcode Command Line Tools (for native C compilers)
xcode-select --install
```

---

## 2. Environment Configuration

Source the provided environment script in your terminal (`~/.zshrc` or `~/.bash_profile`):

```bash
cd /path/to/SyncWeave
source setup_env.sh
```

### Environment Variables

```bash
export JAVA_HOME="/Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home"
export PATH="$JAVA_HOME/bin:$PATH"

export ANT_HOME="/opt/homebrew/opt/ant"  # or /usr/local/opt/ant on Intel Mac
export PATH="$ANT_HOME/bin:$PATH"

export TOOLS_HOME="/path/to/SyncWeave/tools"
```

---

## 3. One-Time Setup: Apache Ivy

Copy `ivy.jar` into Ant's library directory:

```bash
cp ./ivy/ivy.jar "$ANT_HOME/libexec/lib/ivy.jar"
```

---

## 4. Building the Project

### Step 1: Resolve Dependencies
```bash
ant resolve rename_jars
```

### Step 2: Developer Build (`ant package`)
Builds all Java code, OSGi plugins, and generates the macOS Eclipse Configuration Editor (CE) RCP application (`macosx.cocoa.x86_64` or `macosx.cocoa.aarch64`):
```bash
ant package
```

### Step 3: Full Release Build (`ant images`)
```bash
ant images
```

---

## 5. Running Unit & Verification Tests

```bash
cd unit_tests/bin
chmod +x *.sh
./runTestSuite.sh
./runcvt.sh
```

---

## 6. Troubleshooting macOS Build Issues

### 1. `Host plug-in JavaSE_0.0.0 has not been found` during Eclipse build
- Run `python3 build/scripts/patch_osgi_ee_profiles.py $TOOLS_HOME/eclipse/eclipse_runtime/4.39.0/eclipse/plugins`

### 2. Eclipse PDE Architecture mismatch on Apple Silicon (M1/M2/M3)
- If targeting macOS ARM64 specifically, pass:
  ```bash
  ant -Dbaseos=macosx -Dbasews=cocoa -Dbasearch=aarch64 package
  ```
