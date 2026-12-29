# Build the TR3600 second-stage U-Boot and package it as the bootloader FIT.
#
# The vendor first-stage U-Boot boots this FIT from the UBI kernel slot with
# `bootm` as an ARM64 Linux image. The control DTB is built from the unmodified
# Cudy GPL R126 mt7987a-spim-nand-rfb DTS files in dts/ and carried as the FIT
# fdt subimage; the second-stage U-Boot consumes the FDT passed in x0.
{ pkgs }:
let
  second = (pkgs.pkgsCross.aarch64-multiplatform.buildUBoot {
    defconfig = "mt7987_rfb_defconfig";
    filesToInstall = [ "u-boot.bin" "u-boot.dtb" ];
    extraConfig = ''
      CONFIG_DEFAULT_DEVICE_TREE="mt7987a-spim-nand-rfb"
      CONFIG_TEXT_BASE=0x41e00000
      CONFIG_OF_BOARD=y
      CONFIG_OF_OMIT_DTB=y
      CONFIG_SAVE_PREV_BL_FDT_ADDR=y
      CONFIG_ENV_SOURCE_FILE="mt7987_rfb"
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
      CONFIG_CMD_UBI=y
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
      # Use the FDT supplied by the previous stage in x0. The FIT carries the
      # control DTB as its fdt subimage so the vendor ARM64 Linux boot path can
      # validate/prepare it and pass it here.
      cat > board/mediatek/mt7987/mt7987_rfb.c <<'EOF'
      // SPDX-License-Identifier: GPL-2.0
      #include <init.h>
      #include <fdtdec.h>
      #include <linux/errno.h>
      #include <linux/libfdt.h>

      int board_fdt_blob_setup(void **fdtp)
      {
          phys_addr_t addr = get_prev_bl_fdt_addr();

          if (!addr || fdt_check_header((void *)addr))
              return -ENODATA;
          *fdtp = (void *)addr;
          return 0;
      }
      EOF
      # Build the control DTB from the official Cudy GPL R126
      # mt7987a-spim-nand-rfb DTS files.
      cp ${./dts}/*.dts ${./dts}/*.dtsi arch/arm/dts/
      # Distro boot / extlinux needs explicit load addresses in the default
      # environment; U-Boot's generic default env does not define them.
      cp ${./mt7987_rfb.env} board/mediatek/mt7987/mt7987_rfb.env
      # The vendor control FDT describes uart0 with clocks but no
      # clock-frequency; serial_mtk is pre-reloc and cannot resolve the clock
      # provider yet. Fall back to the MT7987 UART baud clock (52 MHz).
      perl -0pi -e 's/(dev_err\(dev, "baud clock not defined\\n"\);)\s*return -EINVAL;/$1\n\t\t\tpriv->fixed_clk_rate = 52000000;\n\t\t\terr = 0;/' drivers/serial/serial_mtk.c
      # Hidden Kconfig symbol (no prompt); give MT7987 the ARM64 Linux Image
      # header default so the vendor bootm can hand off via the Linux ABI.
      cat >> arch/arm/mach-mediatek/Kconfig <<'EOF'

      config LINUX_KERNEL_IMAGE_HEADER
      	default y if TARGET_MT7987

      config LNX_KRNL_IMG_TEXT_OFFSET_BASE
      	default 0x40000000 if TARGET_MT7987
      EOF
    '';
  });
in
pkgs.callPackage ./fit.nix {
  u-boot = second;
}
