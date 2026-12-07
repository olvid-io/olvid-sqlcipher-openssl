#!/bin/bash

# Builds SQLCipher for Android linked against OpenSSL. Since 4.14 the community AAR on Maven Central
# uses LibTomCrypt, which has no CPU crypto instructions and is several times slower.
#
# The build happens in build/sqlcipher/ and the resulting AAR is unpacked into libs/ (classes.jar and
# jni/<abi>/libsqlcipher.so), from where build.gradle re-bundles it for publication to Maven Central.
#
# Usage: script/build_sqlcipher_android.sh
# Needs: git, curl, perl, make, unzip, the Android SDK with NDK 25.2.9519653, a JDK 17+.

set -euo pipefail
# an exported CDPATH makes cd print the directory, which breaks $(cd ... && pwd)
unset CDPATH

SQLCIPHER_ANDROID_VERSION=4.19.1
OPENSSL_VERSION=3.5.9
OPENSSL_SHA256=603f5602e2eef00d77fbd429d34dcd5822bb301757a1bc9cdb24c670f1eb859a
MIN_SDK=23
ABIS="armeabi-v7a:android-arm arm64-v8a:android-arm64 x86:android-x86 x86_64:android-x86_64"

ROOT=$(cd "$(dirname "$0")/.." && pwd)
WORK=$ROOT/build/sqlcipher
mkdir -p "$WORK"
ANDROID_HOME=${ANDROID_HOME:-/opt/android-sdk}
export ANDROID_NDK_ROOT=$ANDROID_HOME/ndk/25.2.9519653
case "$(uname -s)" in
    Darwin*) HOST_TAG=darwin-x86_64 ;;
    *) HOST_TAG=linux-x86_64 ;;
esac
export PATH=$ANDROID_NDK_ROOT/toolchains/llvm/prebuilt/$HOST_TAG/bin:$PATH

# OpenSSL: static libcrypto per ABI
cd "$WORK"
TARBALL=openssl-$OPENSSL_VERSION.tar.gz
[ -f "$TARBALL" ] || curl -sSLO "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/$TARBALL"
echo "$OPENSSL_SHA256  $TARBALL" | shasum -a 256 -c -

[ -d sqlcipher-android ] || git clone --quiet https://github.com/sqlcipher/sqlcipher-android.git
cd sqlcipher-android
git fetch --quiet --tags
git checkout --quiet "v$SQLCIPHER_ANDROID_VERSION"
git submodule update --init --quiet
LIBS=$PWD/sqlcipher/src/main/jni/sqlcipher/android-libs
rm -rf "$LIBS" && mkdir -p "$LIBS/include"

for pair in $ABIS; do
    abi=${pair%%:*}
    target=${pair##*:}
    echo "OpenSSL $OPENSSL_VERSION for $abi"
    src=$WORK/openssl-$abi
    rm -rf "$src" && mkdir -p "$src"
    tar -xzf "$WORK/$TARBALL" -C "$src" --strip-components=1
    (cd "$src" \
        && ./Configure "$target" -D__ANDROID_API__=$MIN_SDK no-shared no-tests no-apps no-docs no-ui-console no-engine no-legacy no-dso -fPIC > /dev/null \
        && make -j"$(getconf _NPROCESSORS_ONLN)" build_libs > /dev/null)
    mkdir -p "$LIBS/$abi" "$LIBS/include/$abi"
    cp "$src/libcrypto.a" "$LIBS/$abi/"
    # configuration.h differs per ABI, so headers go in the per-ABI include dir only
    cp -R "$src/include/openssl" "$LIBS/include/$abi/"
    rm -rf "$src"
done

# the default CFLAGS of sqlcipher/src/main/jni/sqlcipher/Android.mk, with OpenSSL instead of LibTomCrypt
export SQLCIPHER_CFLAGS="-DSQLITE_HAS_CODEC -DSQLCIPHER_CRYPTO_OPENSSL -DSQLITE_TEMP_STORE=2 -DSQLITE_THREADSAFE=1 \
 -DSQLITE_ENABLE_COLUMN_METADATA -DSQLITE_ENABLE_FTS3_PARENTHESIS -DSQLITE_ENABLE_FTS4 -DSQLITE_ENABLE_FTS4_UNICODE61 \
 -DSQLITE_ENABLE_FTS5 -DSQLITE_ENABLE_MEMORY_MANAGEMENT -DSQLITE_ENABLE_UNLOCK_NOTIFY -DSQLITE_ENABLE_RTREE -DSQLITE_SOUNDEX \
 -DHAVE_USLEEP -DSQLITE_ENABLE_LOAD_EXTENSION -DSQLITE_ENABLE_STAT3 -DSQLITE_ENABLE_STAT4 -DSQLITE_ENABLE_JSON1 \
 -DSQLITE_ENABLE_EXPLAIN_COMMENTS -DSQLITE_DEFAULT_WAL_SYNCHRONOUS=1 -DSQLITE_MAX_VARIABLE_NUMBER=99999 \
 -DSQLITE_DEFAULT_JOURNAL_SIZE_LIMIT=1048576 -DSQLITE_ENABLE_SESSION -DSQLITE_ENABLE_PREUPDATE_HOOK -DSQLITE_ENABLE_DBSTAT_VTAB \
 -DSQLITE_ENABLE_SNAPSHOT -DSQLITE_USE_URI -DSQLITE_EXTRA_INIT=sqlcipher_extra_init -DSQLITE_EXTRA_SHUTDOWN=sqlcipher_extra_shutdown"
echo "sdk.dir=$ANDROID_HOME" > local.properties
./gradlew --quiet :sqlcipher:assembleRelease

# unpack the AAR into libs/: classes.jar, jni/<abi>/libsqlcipher.so and the consumer proguard.txt
AAR=$WORK/sqlcipher-android/sqlcipher/build/outputs/aar/sqlcipher-android-$SQLCIPHER_ANDROID_VERSION-release.aar
OUT=$ROOT/libs
rm -rf "$OUT/classes.jar" "$OUT/jni" "$OUT/proguard.txt"
mkdir -p "$OUT"
unzip -q -o "$AAR" classes.jar proguard.txt 'jni/*' -d "$OUT"

for pair in $ABIS; do
    abi=${pair%%:*}
    [ -f "$OUT/jni/$abi/libsqlcipher.so" ] || { echo "Missing $OUT/jni/$abi/libsqlcipher.so"; exit 1; }
done
grep -qa "OpenSSL $OPENSSL_VERSION" "$OUT/jni/arm64-v8a/libsqlcipher.so" || { echo "libsqlcipher.so does not contain OpenSSL $OPENSSL_VERSION"; exit 1; }
echo "Unpacked $AAR into $OUT"
