# SPDX-License-Identifier: GPL-2.0-only
# Adapted from xddxdd/nix-cachyos-kernel, eac/kernel.nix (see LICENSE).
# Modified 2026-12-17: CachyOS binaries, pinned config and build-time ABI checks.
{
  lib,
  stdenv,
  autoPatchelfHook,
  binutils-unwrapped,
  elfutils,
  llvmPackages_23,
  openssl_4_1,
  xxhash,
  zlib,
  fetchurl,
  linuxManualConfig,
  gnupg,
  gmp,
  mpfr,
  libmpc,
  kmod,
  zstd,
  pname,
  release,
  ...
}:
let
  version = lib.replaceStrings [ ".rc" ] [ "-rc" ] (lib.head (lib.splitString "-" release.version));
  inherit (release) modDirVersion;
  configfile = ./configs + "/${pname}";
  fetch = package: fetchurl { inherit (package) url sha256; };
  src = fetch release.kernel;
  headers = fetch release.headers;
  # External modules must use the compiler family recorded in the headers.
  useClang = lib.hasInfix "\nCONFIG_CC_IS_CLANG=y\n" (builtins.readFile configfile);
  metadata = linuxManualConfig {
    stdenv = if useClang then llvmPackages_23.stdenv else stdenv;
    extraMakeFlags = lib.optionals useClang [
      "LD=${llvmPackages_23.lld}/bin/ld.lld"
      "LLVM=1"
    ];
    inherit version modDirVersion src;
    inherit configfile;
  };
in
stdenv.mkDerivation {
  inherit pname;
  inherit version src;
  outputs = [
    "out"
    "dev"
    "modules"
  ];
  nativeBuildInputs = [
    autoPatchelfHook
    zstd
    gnupg
    kmod
  ];
  buildInputs = [
    gmp
    mpfr
    libmpc
    binutils-unwrapped
    elfutils
    openssl_4_1
    stdenv.cc.cc.lib
    xxhash
    zlib
    zstd
  ];
  dontUnpack = true;
  dontFixup = true;

  installPhase = ''
    runHook preInstall
    bash ${./scripts/verify.sh} ${./keys/cachyos.gpg} "$src" "$pname" ${lib.escapeShellArg release.version} \
      <<< ${lib.escapeShellArg release.kernel.pgpSig}
    bash ${./scripts/verify.sh} ${./keys/cachyos.gpg} ${headers} "$pname-headers" ${lib.escapeShellArg release.version} \
      <<< ${lib.escapeShellArg release.headers.pgpSig}
    dir=lib/modules/${modDirVersion}
    mkdir -p "$out" "$modules" "$dev"
    tar -xf "$src" -C "$modules" --strip-components=1 "usr/$dir"
    tar -xf ${headers} -C "$dev" --strip-components=1 "usr/$dir/build"
    build="$dev/$dir/build"
    test "$(cat "$build/include/config/kernel.release")" = "${modDirVersion}"
    cmp "$build/.config" ${configfile}
    # The bundled GCC plugins were built against CachyOS's GCC. Rebuild them
    # with the compiler NixOS uses for external modules.
    for plugin in "$build"/scripts/gcc-plugins/*.so; do
      test -e "$plugin" || continue
      g++ -shared -fPIC -fno-rtti -fno-exceptions -Wno-narrowing \
        -include "$build/include/linux/compiler-version.h" \
        -DPLUGIN_VERSION='"${version}"' \
        -I "$(gcc -print-file-name=plugin)/include" \
        -o "$plugin" "''${plugin%.so}.c"
    done
    # CachyOS ships a single prepared tree and dynamically linked host tools.
    ln -s build "$dev/$dir/source"
    autoPatchelf "$build/scripts" "$build/tools"
    if test -d "$build/rust"; then
      autoPatchelf "$build/rust"
    fi
    ln -s "$build/vmlinux" "$dev/vmlinux"
    cp "$build/System.map" "$out/System.map"
    mv "$modules/$dir/vmlinuz" "$out/bzImage"
    rm -f "$modules/$dir/pkgbase"
    # The shipped modules are already signed by CachyOS. NixOS appends
    # external module certificates to this list when merging module trees.
    touch "$modules/$dir/modules.cer"
    depmod -b "$modules" "${modDirVersion}"
    test -s "$modules/$dir/modules.dep"
    test -s "$out/bzImage"
    test -s "$dev/vmlinux"
    runHook postInstall
  '';

  passthru = {
    inherit modDirVersion;
    inherit (metadata)
      config
      configfile
      kernelOlder
      kernelAtLeast
      moduleBuildDependencies
      commonMakeFlags
      target
      buildDTBs
      ;
    kernelPatches = [ ];
    extraMakeFlags = [ ];
    isLTS = pname == "linux-cachyos-lts";
    isZen = false;
    withRust = metadata.config.isYes "RUST";
    features = {
      efiBootStub = metadata.config.isYes "EFI_STUB";
      netfilterRPFilter = metadata.config.isEnabled "IP_NF_MATCH_RPFILTER";
      ia32Emulation = metadata.config.isYes "IA32_EMULATION";
    };
  };

  meta = {
    platforms = [ "x86_64-linux" ];
    license = lib.licenses.gpl2Only;
    homepage = "https://cachyos.org/";
  };
}
