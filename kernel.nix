# SPDX-License-Identifier: GPL-2.0-only
# Adapted from xddxdd/nix-cachyos-kernel, eac/kernel.nix (see LICENSE).
# Modified 2026-12-17: CachyOS binaries, pinned config and build-time ABI checks.
{
  lib,
  stdenvNoCC,
  fetchurl,
  linuxManualConfig,
  gnupg,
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
  # Reuse nixpkgs' config parser without building a kernel.
  metadata = linuxManualConfig {
    inherit version modDirVersion src;
    inherit configfile;
  };
in
stdenvNoCC.mkDerivation {
  inherit pname;
  inherit version src;
  outputs = [
    "out"
    "dev"
    "modules"
  ];
  nativeBuildInputs = [
    zstd
    gnupg
    kmod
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
    ln -s "$build/vmlinux" "$dev/vmlinux"
    cp "$build/System.map" "$out/System.map"
    mv "$modules/$dir/vmlinuz" "$out/bzImage"
    rm -f "$modules/$dir/pkgbase"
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
