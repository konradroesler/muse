{
  description = "Muse: Flutter dev shell with Android SDK and emulator";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";
  };

  outputs = {nixpkgs, ...}: let
    system = "x86_64-linux";
    pkgs = import nixpkgs {
      inherit system;
      config = {
        allowUnfree = true;
        android_sdk.accept_license = true;
      };
    };

    # Versions follow what Flutter's Gradle plugin expects
    # (packages/flutter_tools/gradle/src/main/kotlin/FlutterExtension.kt).
    platformVersion = "36";
    buildToolsVersion = "36.0.0";
    systemImageType = "google_apis";
    abi = "x86_64";

    android = pkgs.androidenv.composeAndroidPackages {
      # 34: compileSdk of some locked plugins (record_android, sqflite, ...).
      # Gradle can't install missing platforms into the read-only store.
      platformVersions = ["34" platformVersion];
      buildToolsVersions = [buildToolsVersion];
      includeNDK = true;
      ndkVersions = ["28.2.13676358"];
      cmakeVersions = ["3.22.1"];
      includeEmulator = true;
      includeSystemImages = true;
      systemImageTypes = [systemImageType];
      abiVersions = [abi];
    };
    sdk = "${android.androidsdk}/libexec/android-sdk";

    avdName = "muse";

    # Creates the AVD on first use (it lives in ~/.android/avd, outside the
    # store) and boots it.
    emulator = pkgs.writeShellScriptBin "muse-emulator" ''
      set -euo pipefail
      if ! ${sdk}/cmdline-tools/latest/bin/avdmanager list avd -c | grep -qx ${avdName}; then
        echo "Creating AVD '${avdName}'..."
        echo no | ${sdk}/cmdline-tools/latest/bin/avdmanager create avd \
          --name ${avdName} \
          --package "system-images;android-${platformVersion};${systemImageType};${abi}" \
          --device pixel_7
      fi
      exec ${sdk}/emulator/emulator -avd ${avdName} "$@"
    '';
  in {
    devShells.${system}.default = pkgs.mkShell {
      packages = [
        pkgs.flutter
        pkgs.jdk21
        android.androidsdk
        emulator
      ];

      ANDROID_HOME = sdk;
      ANDROID_SDK_ROOT = sdk;
      JAVA_HOME = pkgs.jdk21.home;
      # Gradle otherwise downloads a dynamically linked aapt2 that can't run
      # on NixOS.
      GRADLE_OPTS = "-Dorg.gradle.project.android.aapt2FromMavenOverride=${sdk}/build-tools/${buildToolsVersion}/aapt2";
    };

    formatter.${system} = pkgs.alejandra;
  };
}
