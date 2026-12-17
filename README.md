# nix-cachyos-kernel-bin

[CachyOS のカーネル](https://wiki.cachyos.org/features/kernel/)を NixOS で使うための flake です。
公式の x86_64 バイナリを使用します。

## 使い方

```nix
inputs.cachyos = {
  url = "github:akazdayo/nix-cachyos-kernel-bin";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

```nix
boot.kernelPackages = pkgs.linuxPackages_cachyos;
```

## 対応フレーバー

- 標準 (`pkgs.linuxPackages_cachyos`)
- BMQ (`pkgs.linuxPackages_cachyos-bmq`)
- BORE (`pkgs.linuxPackages_cachyos-bore`)
- Deckify (`pkgs.linuxPackages_cachyos-deckify`)
- EEVDF (`pkgs.linuxPackages_cachyos-eevdf`)
- Hardened (`pkgs.linuxPackages_cachyos-hardened`)
- LTS (`pkgs.linuxPackages_cachyos-lts`)
- RC (`pkgs.linuxPackages_cachyos-rc`)
- RT BORE (`pkgs.linuxPackages_cachyos-rt-bore`)
- Server (`pkgs.linuxPackages_cachyos-server`)

## パッケージの検証

カーネルとヘッダーの両方で、SHA-256 ハッシュと PGP 署名を検証します。

## ライセンス

[GPL-2.0-only](LICENSE)。[kernel.nix](kernel.nix) は [xddxdd/nix-cachyos-kernel](https://github.com/xddxdd/nix-cachyos-kernel/blob/master/eac/kernel.nix) をもとにしています。

[akazdayo/proton-nix](https://github.com/akazdayo/proton-nix) をもとにした更新ワークフローには [MIT License](.github/workflows/LICENSE.proton-nix) が適用されます。
