#!/usr/bin/env bash
# =========================================================================
#  SyncWeave Build Environment Initializer (Linux / macOS / POSIX)
#  Usage: source setup_env.sh
# =========================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
export SYNC_HOME="${SCRIPT_DIR}"
export TOOLS_HOME="${SYNC_HOME}/tools"

# This script is sourced, so it runs in the user's shell. zsh aborts on an
# unmatched glob (e.g. jdk-21*) by default, where bash leaves the literal (which
# the -f tests below then simply reject). Turn that off for the discovery globs
# and restore it afterwards, so sourcing in zsh does not error out.
_sw_restore_nomatch=0
if [ -n "${ZSH_VERSION:-}" ]; then
    if setopt 2>/dev/null | grep -qx nomatch; then _sw_restore_nomatch=1; fi
    unsetopt nomatch 2>/dev/null || true
fi

echo "=========================================================="
echo "  SyncWeave Build Environment Setup (Linux / macOS)"
echo "=========================================================="

# 1. Discover / Validate JAVA_HOME
if [ -z "${JAVA_HOME:-}" ] || [ ! -f "${JAVA_HOME}/bin/javac" ]; then
    # Look for local JDK in adks or system paths
    for candidate in \
        "${SYNC_HOME}/adks/ibm/jdk"/jdk-21* \
        "${SYNC_HOME}/adks/ibm/jdk"/jdk-11* \
        /usr/lib/jvm/java-21* \
        /usr/lib/jvm/java-17* \
        /usr/lib/jvm/java-11* \
        /Library/Java/JavaVirtualMachines/temurin-21.jdk/Contents/Home \
        /Library/Java/JavaVirtualMachines/semeru-21.jdk/Contents/Home; do
        if [ -f "${candidate}/bin/javac" ]; then
            export JAVA_HOME="${candidate}"
            break
        fi
    done
fi

if [ -n "${JAVA_HOME:-}" ] && [ -f "${JAVA_HOME}/bin/javac" ]; then
    export PATH="${JAVA_HOME}/bin:${PATH}"
    echo "[OK] JAVA_HOME : ${JAVA_HOME}"
else
    echo "[WARN] JAVA_HOME is not set to a valid JDK."
fi

# 2. Discover / Validate ANT_HOME
# ANT_HOME must hold lib/ant-launcher.jar. On Homebrew the launch scripts are
# in .../opt/ant/bin but the jars are under .../opt/ant/libexec, so ANT_HOME is
# the libexec dir, not the opt dir.
if [ -z "${ANT_HOME:-}" ] || [ ! -f "${ANT_HOME}/lib/ant-launcher.jar" ]; then
    for candidate in \
        "${SYNC_HOME}/ant"/apache-ant-* \
        /opt/homebrew/opt/ant/libexec \
        /usr/local/opt/ant/libexec \
        /opt/homebrew/opt/ant \
        /usr/local/opt/ant; do
        if [ -f "${candidate}/lib/ant-launcher.jar" ] && [ -f "${candidate}/bin/ant" ]; then
            export ANT_HOME="${candidate}"
            break
        fi
    done
fi

if [ -n "${ANT_HOME:-}" ] && [ -f "${ANT_HOME}/bin/ant" ]; then
    export PATH="${ANT_HOME}/bin:${PATH}"
    echo "[OK] ANT_HOME  : ${ANT_HOME}"
elif command -v ant >/dev/null 2>&1; then
    echo "[OK] Ant found in PATH: $(command -v ant)"
else
    echo "[WARN] Apache Ant not found in ANT_HOME or PATH."
fi

# 3. Ivy on Ant's classpath.
# Ivy has to be on Ant's own classpath. "-lib" in ANT_ARGS does that for every
# ant run without copying ivy.jar into the Ant installation.
IVY_JAR="${SYNC_HOME}/ivy/ivy.jar"
if [ -n "${ANT_HOME:-}" ] && ls "${ANT_HOME}/lib"/ivy*.jar >/dev/null 2>&1; then
    echo "[OK] Ivy       : in ${ANT_HOME}/lib"
elif [ -f "${IVY_JAR}" ]; then
    case "${ANT_ARGS:-}" in
        *ivy.jar*) : ;;
        *) export ANT_ARGS="${ANT_ARGS:+${ANT_ARGS} }-lib ${IVY_JAR}" ;;
    esac
    echo "[OK] Ivy       : ${IVY_JAR} (through ANT_ARGS)"
else
    echo "[WARN] ivy.jar not found at ${IVY_JAR}."
fi

# 4. Python 3 (+ lxml off Linux).
# The build drives Python 3 on every platform (OSGi/PDE helper steps). The TMS
# XML -> .properties conversion needs lxml only off Linux: on Linux it runs the
# native tmsxml_to_properties binary instead (see rules_mk/doc_rules.xml), so
# lxml is not required there.
# On macOS, Homebrew's Python forbids 'pip install' into it (PEP 668), so lxml
# lives in a repo-local virtualenv that this script puts first on PATH if present.
VENV_DIR="${SYNC_HOME}/.buildvenv"
if [ -x "${VENV_DIR}/bin/python3" ] && "${VENV_DIR}/bin/python3" -c "import lxml" >/dev/null 2>&1; then
    export PATH="${VENV_DIR}/bin:${PATH}"
fi

if command -v python3 >/dev/null 2>&1; then
    PY=python3
elif command -v python >/dev/null 2>&1; then
    PY=python
else
    PY=""
fi

if [ -n "${PY}" ]; then
    echo "[OK] Python    : $(command -v ${PY}) ($(${PY} --version 2>&1))"
    if [ "$(uname -s)" = "Linux" ]; then
        : # lxml not needed on Linux (native TMS XML converter is used)
    elif ${PY} -c "import lxml" >/dev/null 2>&1; then
        echo "[OK] lxml      : present"
    else
        echo "[WARN] lxml not found. 'ant images' needs it for the TMS XML conversion."
        echo "       Create the build virtualenv once, then re-source this script:"
        echo "         python3 -m venv .buildvenv && .buildvenv/bin/pip install lxml"
    fi
else
    echo "[WARN] Python 3 not found in PATH."
fi

echo "=========================================================="
echo "Environment configured. Run 'ant resolve rename_jars images' to build."
echo "=========================================================="

# Restore zsh's nomatch option if we turned it off above.
if [ -n "${ZSH_VERSION:-}" ] && [ "${_sw_restore_nomatch}" = 1 ]; then
    setopt nomatch 2>/dev/null || true
fi
unset _sw_restore_nomatch
