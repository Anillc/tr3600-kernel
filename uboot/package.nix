# Build the TR3600 second-stage U-Boot and package it as the bootloader FIT.
#
# The vendor first-stage U-Boot boots this FIT from the UBI kernel slot with
# `bootm`. U-Boot embeds its own control DTB built from the unmodified Cudy
# GPL R126 mt7987a-spim-nand-rfb DTS files in dts/.
{ pkgs }:
let
  second = (pkgs.pkgsCross.aarch64-multiplatform.buildUBoot {
    defconfig = "mt7987_rfb_defconfig";
    filesToInstall = [ "u-boot.bin" ];
    extraConfig = ''
      CONFIG_DEFAULT_DEVICE_TREE="mt7987a-spim-nand-rfb"
      CONFIG_TEXT_BASE=0x41e00000
      CONFIG_ENV_IS_NOWHERE=y
      CONFIG_CMD_GPIO_READ=y
      # CONFIG_ENV_IS_IN_UBI is not set
      # CONFIG_ENV_IS_IN_MTD is not set
      CONFIG_AUTOBOOT=y
      CONFIG_BOOTDELAY=0
      CONFIG_USE_BOOTCOMMAND=y
      CONFIG_BOOTCOMMAND="if gpio input 0; then setenv ethrotate no; setenv ethprime ethernet@15110200; setenv ethaddr d4:0d:ab:9f:9c:71; setenv ethact ethernet@15110200; setenv ipaddr 192.168.77.1; setenv serverip 192.168.77.2; setenv netmask 255.255.255.0; setenv ncip 192.168.77.2:6666; setenv stdin serial,nc; setenv stdout serial,nc; setenv stderr serial,nc; echo 'TR3600 netconsole active'; else setenv stdin serial; setenv stdout serial; setenv stderr serial; usb start; bootflow scan -lb usb; fi"
      CONFIG_NETCONSOLE=y
      CONFIG_ARP_TIMEOUT=500
      CONFIG_NET_RETRY_COUNT=2
      CONFIG_CONSOLE_MUX=y
      CONFIG_SYS_CONSOLE_IS_IN_ENV=y
      CONFIG_SYS_CBSIZE=2048
      CONFIG_SYS_PBSIZE=2304
      CONFIG_HUSH_PARSER=y
      CONFIG_HUSH_OLD_PARSER=y
      CONFIG_BOOTSTD=y
      CONFIG_BOOTSTD_FULL=y
      CONFIG_BOOTMETH_EXTLINUX=y
      CONFIG_CMD_BOOTFLOW=y
      CONFIG_CMD_BOOTFLOW_FULL=y
      CONFIG_FS_EXT4=y
      CONFIG_FS_FAT=y
      CONFIG_CMD_EXT4=y
      CONFIG_CMD_FAT=y
      CONFIG_CMD_FS_GENERIC=y
      CONFIG_USB=y
      CONFIG_USB_XHCI_HCD=y
      CONFIG_USB_XHCI_MTK=y
      CONFIG_USB_STORAGE=y
      CONFIG_PHY=y
      CONFIG_PHY_MTK_TPHY=y
      CONFIG_CMD_USB=y
      CONFIG_SCSI=y
      CONFIG_DOS_PARTITION=y
      CONFIG_EFI_PARTITION=y
      # The env-overwrite callback re-enters iomux_doenv during console_init_r
      # and is unsafe for a RAM-only second stage.
      # CONFIG_SYS_CONSOLE_ENV_OVERWRITE is not set
    '';
  }).overrideAttrs (old: {
    postPatch = old.postPatch + ''
      # Build the control DTB inside U-Boot from the official Cudy GPL R126
      # mt7987a-spim-nand-rfb DTS files.
      cp ${./dts}/*.dts ${./dts}/*.dtsi arch/arm/dts/
      # The vendor control FDT describes uart0 with clocks but no
      # clock-frequency; serial_mtk is pre-reloc and cannot resolve the clock
      # provider yet. Fall back to the MT7987 UART baud clock (52 MHz).
      perl -0pi -e 's/(dev_err\(dev, "baud clock not defined\\n"\);)\s*return -EINVAL;/$1\n\t\t\tpriv->fixed_clk_rate = 52000000;\n\t\t\terr = 0;/' drivers/serial/serial_mtk.c
    '';
  });
in
pkgs.callPackage ./fit.nix {
  u-boot = second;
}
