{ stdenv, ubootTools, dtc, u-boot }:
stdenv.mkDerivation {
  pname = "tr3600-uboot-fit";
  version = "1";

  nativeBuildInputs = [ ubootTools dtc ];

  dontUnpack = true;

  buildPhase = ''
    runHook preBuild

    cp ${u-boot}/u-boot.bin ./u-boot.bin
    cp ${u-boot}/u-boot.dtb ./u-boot.dtb
    cp ${./fit.its} ./fit.its

    mkimage -f fit.its fit.itb

    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out
    cp fit.itb $out/fit.itb
    runHook postInstall
  '';
}
