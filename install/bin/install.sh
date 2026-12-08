#!/bin/sh

#
# Copyright contributors to the SyncWeave project
set -e

src=`dirname $0`

#############################################################################
# Display a message 

Echo() {
    name=$1; shift

    # Work out the name of the catalog file which is to be used.
    cat_lang=en

    case "$LANG" in
        *de*) cat_lang=de ;;
        *es*) cat_lang=es ;;
        *fr*) cat_lang=fr ;;
        *it*) cat_lang=it ;;
        *ja*) cat_lang=ja ;;
        *ko*) cat_lang=ko ;;
        *pt_BR*) cat_lang=pt_BR ;;
        *zh_CN*) cat_lang=zh_CN ;;
        *zh_TW*) cat_lang=zh_TW ;;
    esac

    cat_file=$src/NLS/install_$cat_lang.json

    if [ ! -f "$cat_file" ] ; then
        echo "Error> the catalog file, $cat_file, is missing!"
        exit 1
    fi

    msg=`grep \"$name\" $cat_file | cut -f 4 -d '"'`

    if [ -z "$msg" ] ; then
        echo "Error> an unknown message was specified: $name!"
        exit 1
    fi

    printf "$msg" $*
    printf "\n"
}

#############################################################################
# Main line.

if [ $# -ne 1 ] ; then
    Echo usage "$0"
    exit 1
fi

dst=$1

if [ -d $dst ] ; then
    Echo already_exists "$dst"
    exit 1
fi

# Check to ensure that this installation is being run on the correct 
# platform.  We do this by checking the platform, and ensuring that the
# corresponding eclipse zip file is present.

file_to_check=

case `uname -a` in
    *Darwin*x86_64*) 
        file_to_check=$src/eclipsece-macosx.cocoa.x86_64.tar.gz
        ;;
    *Darwin*arm64*) 
        file_to_check=$src/eclipsece-macosx.cocoa.aarch64.tar.gz
        ;;
    *Linux*x86_64*) 
        file_to_check=$src/eclipsece-linux.gtk.x86_64.tar.gz
        ;;
    *Linux*s390x*)
        set +e
        file_to_check=`ls $src/ibm-semeru-open-jre_s390x_linux_*.tar.gz 2>/dev/null`
        set -e
        ;;
    *AIX*)
        set +e
        file_to_check=`ls $src/ibm-semeru-open-jre_ppc64_aix_*.tar.gz 2>/dev/null`
        set -e
        ;;
esac

if [ -z "$file_to_check" -o ! -f "$file_to_check" ] ; then
    Echo bad_platform
    exit 1
fi

mkdir -p $dst

if [ `uname` = "AIX" ] ; then
    PATH="$PATH:/usr/lib/instl"
fi

dst=`realpath $dst`

# Extract the TDI zips to the destination directory...
for i in `ls $src/*.zip 2>/dev/null`; do
    extract=0

    if [ `basename $0` = "install_ce.sh" ] ; then
        case `basename $i` in
            TDI_*) extract=1 ;;
            eclipsece-*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    else
        case `basename $i` in
            TDI_Base*) extract=1 ;;
            TDI_Server*) extract=1 ;;
            TDI_Plugins*) extract=1 ;;
            TDI_LUM*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    fi

    if [ $extract -eq 1 ] ; then
        Echo extracting "`basename $i`"
        unzip -q -o $i -d $dst
    fi
done

# Extract the TDI compressed tar files to the destination directory...
for i in `ls $src/*.tar.gz 2>/dev/null`; do
    extract=0

    if [ `basename $0` = "install_ce.sh" ] ; then
        case `basename $i` in
            TDI_*) extract=1 ;;
            eclipsece-*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    else
        case `basename $i` in
            TDI_Base*) extract=1 ;;
            TDI_Server*) extract=1 ;;
            TDI_Plugins*) extract=1 ;;
            TDI_LUM*) extract=1 ;;
            ibm-semeru-*) extract=1 ;;
        esac
    fi

    if [ $extract -eq 1 ] ; then
        Echo extracting "`basename $i`"
        gzip -d -c $i | tar -x -f - -C $dst
    fi
done

# Fix the path for the CE.
if [ -d $dst/eclipsece ] ; then
    mkdir -p $dst/ce
    mv $dst/eclipsece $dst/ce/
fi

# On macOS the Eclipse 4.39 product archive lands flat under eclipsece/
# (Info.plist, MacOS/miadmin, Resources/, configuration/, plugins/, features/
# and .eclipseproduct sit directly in eclipsece/). Reassemble it into the
# miadmin.app bundle macOS requires:
#   miadmin.app/Contents/Info.plist
#   miadmin.app/Contents/MacOS/miadmin
#   miadmin.app/Contents/Resources/
#   miadmin.app/Contents/Eclipse/{configuration,plugins,features,.eclipseproduct}
eclipse_root=$dst/ce/eclipsece
if [ `uname` = "Darwin" -a -d $eclipse_root ] ; then
    app=$eclipse_root/miadmin.app
    mkdir -p $app/Contents/Eclipse

    [ -e $eclipse_root/Info.plist ] && mv $eclipse_root/Info.plist $app/Contents/
    [ -d $eclipse_root/MacOS ]      && mv $eclipse_root/MacOS      $app/Contents/
    if [ -d $eclipse_root/Resources ] ; then
        mv $eclipse_root/Resources $app/Contents/
    else
        mkdir -p $app/Contents/Resources
    fi
    for item in configuration plugins features .eclipseproduct ; do
        [ -e $eclipse_root/$item ] && mv $eclipse_root/$item $app/Contents/Eclipse/
    done
    chmod 755 $app/Contents/MacOS/miadmin

    # Write the launcher ini. The native launcher needs -startup (the equinox
    # launcher jar) and --launcher.library (the arch fragment holding the
    # companion eclipse_*.so) or it aborts with "unable to locate its companion
    # shared library". Paths are relative to the launcher binary in
    # Contents/MacOS, hence ../Eclipse/plugins/...  Discover the exact names so
    # this stays correct across Eclipse versions and both architectures. -vm
    # points at the bundled JVM (set up further below) so miadmin launches
    # without requiring a system JDK on PATH.  -Dcom.ibm.di.loader.IDILoader.path
    # gives the TDI class-loader hook (osgi.framework.extensions=com.ibm.tdi.loader)
    # the install root for a direct .app launch, matching what bin/ibmditk passes.
    # Note: bin/ibmditk is the supported launcher on Unix/macOS (it also sets
    # -Duser.dir to the solution directory and the DYLD library path); run the CE
    # through ibmditk with the server up to connect to the server process.
    plugdir=$app/Contents/Eclipse/plugins
    launcher_jar=`ls -1d $plugdir/org.eclipse.equinox.launcher_*.jar 2>/dev/null | head -1`
    launcher_jar=`basename "$launcher_jar"`
    launcher_lib=""
    for d in $plugdir/org.eclipse.equinox.launcher.cocoa.macosx.* ; do
        if [ -d "$d" ] && ls "$d"/eclipse_*.so >/dev/null 2>&1 ; then
            launcher_lib=`basename "$d"`
            break
        fi
    done
    cat > $app/Contents/Eclipse/miadmin.ini <<EOF
-startup
../Eclipse/plugins/$launcher_jar
--launcher.library
../Eclipse/plugins/$launcher_lib
-vm
$dst/jvm/bin
-vmargs
-Dosgi.requiredJavaVersion=21
-Dcom.ibm.di.loader.IDILoader.path=$dst
-Xms256m
-Xmx1024m
EOF

    # We also want to correct the default workspace location.
    echo "osgi.instance.area.default=$dst/workspace" \
            >> $app/Contents/Eclipse/configuration/config.ini
fi

# Fix the permissions.
chmod 755 $dst/bin/*
chmod 755 $dst/ibm*
chmod 755 $dst/serverapi/*.sh

# Scripts outside bin/. The nested tars are built by Ant with mode 644, so
# their exec bits are set here. Not every install has these folders.
for f in $dst/performance/*.sh $dst/tools/CSMigration/*.sh; do
    if [ -f "$f" ] ; then
        chmod 755 "$f"
    fi
done

if [ -f $dst/ce/eclipsece/miadmin ] ; then
    chmod 755 $dst/ce/eclipsece/miadmin
fi

# Set up Java.
Echo extracting_java

jvm_dir=$dst/jvm

if [ `uname` = "Darwin" ] ; then
    ln -sf $dst/jdk-21.*-jre/Contents/Home $jvm_dir
else
    mkdir -p $jvm_dir

    mv $dst/jdk-21.*-jre $jvm_dir/jre
fi

# Fix up the global.properties file.  We use sed for this.  It would be
# nice to be able to use the 'sed -i' for inplace editing, but this doesn't
# work on MAC systems.

prop=$dst/etc/global.properties

sed "s|\\\$TDI_SYSTEM_STORE_PORT\\$|1527|g" $prop > $prop.tmp
mv $prop.tmp $prop

sed "s|\\\$TDI_REST_API_PORT\\$|1098|g" $prop > $prop.tmp
mv $prop.tmp $prop

sed "s|\\\$TDI_SERVER_PORT\\$|1099|g" $prop > $prop.tmp
mv $prop.tmp $prop

# Set up TDI
$dst/bin/tdiSetJavaHome.sh $dst/jvm
$dst/bin/setDefaultSolDir.sh $dst
$dst/bin/tdiSetBackupDir.sh default

# We also want to protect the properties within the global.properties file.
export PATH="$dst/serverapi:$PATH"

cryptoutils.sh -input $prop -output $prop -mode encrypt_props \
    -keystore $dst/testserver.jks -storepass server -alias server

# On a MacOS box the application is marked as quarantined.  We need to
# remove the quarantine, otherwise the application won't start.

if [ `uname` = "Darwin" -a -d $dst/ce ] ; then
    xattr -r -d com.apple.quarantine $dst/ce/eclipsece/miadmin.app
fi

# Create the registry file.
cat > $dst/.registry << EOF
<FIXES>
</FIXES>
<EDITION>
   Identity
</EDITION>
<LICENSE>
   Full
</LICENSE>
<LEVEL>
   `grep version $src/build.properties | cut -f 2 -d '='`
</LEVEL>
<BASE>
</BASE>
<SERVER>
</SERVER>
EOF

if [ `basename $0` = "install_ce.sh" ] ; then
cat >> $dst/.registry << EOF
<CE>
</CE>
<EXAMPLES>
</EXAMPLES>
<PLUGINS>
</PLUGINS>
EOF
fi

# Finished.
Echo complete

exit 0

