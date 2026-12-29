{
  description = "TR3600 second-stage U-Boot FIT inputs";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-26.11";

  outputs = { self, nixpkgs }: {
    packages.x86_64-linux.default =
      nixpkgs.legacyPackages.x86_64-linux.callPackage ./package.nix { };
    packages.x86_64-linux.tr3600-uboot-fit =
      self.packages.x86_64-linux.default;
  };
}
