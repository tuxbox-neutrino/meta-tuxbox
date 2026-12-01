# The packages a Tuxbox-OS image lists for installation, next to the boot
# package group and the image features. The image recipes and the package
# tuxbox-image-content read the list from here.

# WiFi user-space tools are included by default to support USB sticks.
# Set TUXBOX_WIFI = "0" to disable in local.conf.user.inc.
TUXBOX_WIFI ?= "1"

# Optional parity set for common community image defaults.
# Set TUXBOX_COMMUNITY_PARITY = "1" to enable in local.conf.user.inc.
TUXBOX_COMMUNITY_PARITY ?= "0"

# Runtime bootlogo shown before Neutrino starts. Only for systemd images
# and not on Coolstream machines.
TUXBOX_RUNTIME_BOOTLOGO ?= "1"
TUXBOX_RUNTIME_BOOTLOGO_SYSTEMD = "${@bb.utils.contains('DISTRO_FEATURES', 'systemd', '1', '0', d)}"
TUXBOX_RUNTIME_BOOTLOGO_PACKAGE = "${@'tuxbox-runtime-bootlogo' if d.getVar('TUXBOX_RUNTIME_BOOTLOGO') == '1' and d.getVar('TUXBOX_RUNTIME_BOOTLOGO_SYSTEMD') == '1' and not (d.getVar('MACHINE') or '').startswith('coolstream-') else ''}"

TUXBOX_IMAGE_CONTENT = " \
    packagegroup-tuxbox-base \
    packagegroup-tuxbox-neutrino \
    packagegroup-tuxbox-tools-core \
    ${@bb.utils.contains('TUXBOX_WIFI', '1', 'packagegroup-tuxbox-wifi', '', d)} \
    ${@bb.utils.contains('TUXBOX_WIFI', '1', 'packagegroup-tuxbox-wifi-drivers', '', d)} \
    ${@bb.utils.contains('TUXBOX_COMMUNITY_PARITY', '1', 'packagegroup-tuxbox-community-parity', '', d)} \
    packagegroup-tuxbox-multimedia \
    packagegroup-tuxbox-network \
    ${@bb.utils.contains('MACHINE_FEATURES', 'bootsplash', 'tuxbox-bootlogo', '', d)} \
    ${TUXBOX_RUNTIME_BOOTLOGO_PACKAGE} \
    vim-tiny \
    flash-script \
    ${@bb.utils.contains('TUXBOX_FLASH_MACHINE_CAP_OFGWRITE', '1', 'ofgwrite', '', d)} \
    chrony \
    chronyc \
    ntfs-3g-ntfsprogs \
    exfat-utils \
"
