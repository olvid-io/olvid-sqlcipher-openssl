# Olvid SQLCipher with OpenSSL

[Olvid](https://olvid.io/) is a private and secure end-to-end encrypted messenger.

This repository contains what is required to rebuild [SQLCipher for Android](https://github.com/sqlcipher/sqlcipher-android), with [OpenSSL](https://github.com/openssl/openssl) as the underlying cryptographic library, as used within Olvid.


# Building the library

The build script is located [`script/build_sqlcipher_android.sh`](script/build_sqlcipher_android.sh) and assumes either your `ANDROID_HOME` is defined or the Android SDK is in `/opt/android-sdk/`. NDK version 25.2.9519653 is used.

This script rebuilds the `.aar` from the original SQLCipher for Android sources and the OpenSSL sources (working in `build/sqlcipher/`), and extracts its `classes.jar` and `jni/<abi>/libsqlcipher.so` into `libs/` so they can be re-bundled under an Olvid namespace for publication to Maven Central.


# License

SQLCipher for Android is licensed by Zetetic as stated in [`LICENSE_ZETETIC`](LICENSE_ZETETIC).

Olvid is licensed under the GNU Affero General Public License v3. The full license is available in [`LICENSE`](LICENSE).

    Olvid SQLCipher with OpenSSL
    Copyright © 2019-2026 Olvid SAS
    
    Olvid is free software: you can redistribute it and/or modify
    it under the terms of the GNU Affero General Public License, version 3,
    as published by the Free Software Foundation.
    
    Olvid is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU Affero General Public License for more details.
    
    You should have received a copy of the GNU Affero General Public License
    along with Olvid.  If not, see <https://www.gnu.org/licenses/>.
