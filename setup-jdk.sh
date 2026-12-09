#!/usr/bin/env bash
# Downloads the IBM Semeru 21 runtimes the build needs.
#   - adks/ibm/jre : the six installer JREs that 'ant images' bundles into the
#                    install packages (all platforms). Needed on every host.
#   - adks/ibm/jdk : a build JDK. Only fetched on Linux; macOS compiles with an
#                    installed macOS JDK 21 (see docs/MACOS_BUILD_GUIDE.md), so
#                    the Linux x64 JDK tarball is not downloaded there.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
cd "${SCRIPT_DIR}"

REL="https://github.com/ibmruntimes/semeru21-binaries/releases/download/jdk-21.0.12.0"

# Pick a downloader that is actually installed (macOS ships curl, not wget).
if command -v curl >/dev/null 2>&1; then
    fetch() { curl -fL --retry 3 -o "$1" "$2"; }
elif command -v wget >/dev/null 2>&1; then
    fetch() { wget -O "$1" "$2"; }
else
    echo "ERROR: need 'curl' or 'wget' on PATH to download the runtimes." >&2
    exit 1
fi

mkdir -p adks/ibm/jdk adks/ibm/jre

os="$(uname -s)"

if [ "${os}" = "Linux" ]; then
    jdk=ibm-semeru-open-jdk_x64_linux_21.0.12.0.tar.gz
    echo "Downloading build JDK 21 (${jdk})..."
    fetch "adks/ibm/jdk/${jdk}" "${REL}/${jdk}"
    tar -xf "adks/ibm/jdk/${jdk}" -C adks/ibm/jdk
    rm -f "adks/ibm/jdk/${jdk}"
    echo "Done. JDK is ready."
else
    echo "Skipping build JDK download on ${os}; compile with an installed JDK 21."
fi

jres="
ibm-semeru-open-jre_x64_linux_21.0.12.0.tar.gz
ibm-semeru-open-jre_x64_windows_21.0.12.0.zip
ibm-semeru-open-jre_s390x_linux_21.0.12.0.tar.gz
ibm-semeru-open-jre_ppc64_aix_21.0.12.0.tar.gz
ibm-semeru-open-jre_aarch64_mac_21.0.12.0.tar.gz
ibm-semeru-open-jre_x64_mac_21.0.12.0.tar.gz
"

echo "Downloading installer JREs..."
for jre in ${jres}; do
    echo "  ${jre}"
    fetch "adks/ibm/jre/${jre}" "${REL}/${jre}"
done

echo "Done. JREs are ready."
