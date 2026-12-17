# nix-cachyos-kernel-bin

A Nix flake for using official [CachyOS kernel](https://wiki.cachyos.org/features/kernel/) binaries on x86_64 NixOS systems.

## Usage

```nix
inputs.cachyos = {
  url = "github:akazdayo/nix-cachyos-kernel-bin";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

```nix
boot.kernelPackages = pkgs.linuxPackages_cachyos;
```

## Supported kernel flavors

- Default (`pkgs.linuxPackages_cachyos`)
- BMQ (`pkgs.linuxPackages_cachyos-bmq`)
- BORE (`pkgs.linuxPackages_cachyos-bore`)
- Deckify (`pkgs.linuxPackages_cachyos-deckify`)
- EEVDF (`pkgs.linuxPackages_cachyos-eevdf`)
- Hardened (`pkgs.linuxPackages_cachyos-hardened`)
- LTS (`pkgs.linuxPackages_cachyos-lts`)
- RC (`pkgs.linuxPackages_cachyos-rc`)
- RT BORE (`pkgs.linuxPackages_cachyos-rt-bore`)
- Server (`pkgs.linuxPackages_cachyos-server`)

## Package verification

The flake verifies SHA-256 hashes and PGP signatures for both the kernel and its headers.

## License

[GPL-2.0-only](LICENSE). [kernel.nix](kernel.nix) is based on [xddxdd/nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel/blob/master/eac/kernel.nix).

The update workflow is adapted from [akazdayo/proton-nix](https://github.com/akazdayo/proton-nix) and is licensed under the [MIT License](.github/workflows/LICENSE.proton-nix).
