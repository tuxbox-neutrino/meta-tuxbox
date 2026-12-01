# Tuxbox-OS Image Recipe
#
# Main image recipe for Tuxbox-OS with Neutrino

require tuxbox-image.inc

DESCRIPTION = "Tuxbox-OS Neutrino Image"
LICENSE = "MIT"

PV = "${DISTRO_VERSION}"
PR = "r15"

# Legacy image targets (aliases for compatibility)
PROVIDES += "neutrino-image noneutrino-image"

# Conditional large image packages (excluded on small flash devices)
# Placeholder for optional large-image extras (add real packagegroups later)
BIG_IMAGE_PACKAGES = ""

# Add big packages only if not small flash
IMAGE_INSTALL += "${@bb.utils.contains('IMAGESIZE', 'small', '', '${BIG_IMAGE_PACKAGES}', d)}"

# The content list goes in through the package tuxbox-image-content, so
# that a box updated by packages follows what a newer image installs.
TUXBOX_IMAGE_INSTALL = "tuxbox-image-content"

# Image variant
IMAGE_BASENAME = "${DISTRO}-image"

# Disable recommends to avoid pulling optional python/charset extras during rootfs
NO_RECOMMENDATIONS = "1"

# Allow systemd and other postinst failures to be deferred to first boot
# Packages with useradd in postinst may warn about missing /bin/false during rootfs build
PACKAGE_INSTALL_ATTEMPTONLY += " ${@bb.utils.contains('DISTRO_FEATURES', 'systemd', 'systemd', '', d)} busybox nfs-utils avahi-daemon "

# Avoid update-alternatives failure on /etc/resolv.conf during rootfs
rootfs_preprocess_resolvconf() {
    rm -f ${IMAGE_ROOTFS}/etc/resolv.conf || true
}
ROOTFS_PREPROCESS_COMMAND += " rootfs_preprocess_resolvconf;"

# Keep hdfastboot8gb signatures stable across day/time changes.
# The gfutures image command appends DATE/IMAGE_NAME into generated artifacts.
do_image_hdfastboot8gb[vardepsexclude] = "DATE DATETIME TIME IMAGE_NAME"
IMAGE_CMD:hdfastboot8gb[vardepsexclude] = "DATE DATETIME TIME IMAGE_NAME"

# gfutures hdfastboot8gb packaging copies deploy artifacts from machine
# partition/bootargs/recovery recipes. Ensure those deploy tasks have run first.
GFUTURES_HDFB_DEPENDS = "${@('gfutures-partitions-%s:do_deploy '\
'gfutures-bootargs-%s:do_deploy '\
'gfutures-recovery-%s:do_deploy') % (d.getVar('MACHINE'), d.getVar('MACHINE'), d.getVar('MACHINE')) if d.getVar('MACHINE') in ('hd60', 'hd61', 'hd66se') else ''}"
do_image_hdfastboot8gb[depends] += " ${GFUTURES_HDFB_DEPENDS}"

# Ensure splash.bin is deployed before emmcimg packaging runs.
do_image_emmcimg[depends] += "tuxbox-bootlogo:do_deploy"

IMAGE_CMD:emmcimg:prepend () {
    # Provide a legacy rootfs.ext4 alias for emmcimg images.
    legacy_ext4="${IMGDEPLOYDIR}/${IMAGE_NAME}.rootfs.ext4"
    if [ ! -e "${legacy_ext4}" ]; then
        if [ -f "${IMGDEPLOYDIR}/${IMAGE_NAME}${IMAGE_NAME_SUFFIX}.ext4" ]; then
            ln -sf "${IMAGE_NAME}${IMAGE_NAME_SUFFIX}.ext4" "${legacy_ext4}"
        elif [ -f "${IMGDEPLOYDIR}/${IMAGE_LINK_NAME}.ext4" ]; then
            ln -sf "${IMAGE_LINK_NAME}.ext4" "${legacy_ext4}"
        fi
    fi

}
