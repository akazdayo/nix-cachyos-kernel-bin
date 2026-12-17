# SPDX-License-Identifier: GPL-2.0-only
{
  description = "Official CachyOS binary kernels for NixOS";
  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      inherit (nixpkgs) lib;
      pkgs = nixpkgs.legacyPackages.x86_64-linux;
      releases = lib.importJSON ./release.json;
      kernelsFor =
        p: lib.mapAttrs (pname: release: p.callPackage ./kernel.nix { inherit pname release; }) releases;
      kernels = kernelsFor pkgs;
      packageSet = name: "linuxPackages_" + lib.removePrefix "linux-" name;
      externalModule =
        name: kernel:
        pkgs.runCommandCC "external-module-${name}"
          {
            nativeBuildInputs = kernel.moduleBuildDependencies ++ [ pkgs.kmod ];
          }
          ''
            dir=${kernel.dev}/lib/modules/${kernel.modDirVersion}
            echo 'obj-m := cachyos_probe.o' > Makefile
            cat > cachyos_probe.c <<'EOF'
            #include <linux/module.h>
            MODULE_DESCRIPTION("CachyOS external module build test");
            MODULE_LICENSE("GPL");
            EOF
            make -C "$dir/source" O="$dir/build" M="$PWD" ${lib.escapeShellArgs kernel.commonMakeFlags} modules
            test "$(modinfo -F vermagic cachyos_probe.ko | cut -d ' ' -f1)" = "${kernel.modDirVersion}"
            make -C "$dir/source" O="$dir/build" M="$PWD" ${lib.escapeShellArgs kernel.commonMakeFlags} \
              INSTALL_MOD_PATH="$out" DEPMOD=true modules_install
          '';
      checkModules =
        name:
        pkgs.makeModulesClosure {
          kernel =
            (nixpkgs.lib.nixosSystem {
              system = "x86_64-linux";
              modules = [
                ({ pkgs, ... }: {
                  nixpkgs.overlays = [ self.overlays.default ];
                  boot.kernelPackages = pkgs.${packageSet name};
                  boot.extraModulePackages = [ (externalModule name pkgs.${name}) ];
                  system.stateVersion = "26.05";
                })
              ];
            }).config.system.modulesTree;
          rootModules = [
            "cachyos_probe"
            "virtio_blk"
            "ext4"
            "uas"
          ];
          firmware = pkgs.emptyDirectory;
        };
    in
    {
      packages.x86_64-linux = kernels // {
        default = kernels.linux-cachyos;
      };
      overlays.default =
        final: _:
        kernelsFor final
        // lib.mapAttrs' (
          name: _: lib.nameValuePair (packageSet name) (final.linuxPackagesFor final.${name})
        ) releases;
      checks.x86_64-linux =
        kernels // lib.mapAttrs' (name: _: lib.nameValuePair "initrd-${name}" (checkModules name)) releases;
    };
}
