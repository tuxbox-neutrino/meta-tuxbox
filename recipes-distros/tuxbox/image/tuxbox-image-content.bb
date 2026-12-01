SUMMARY = "Tuxbox-OS image content"
DESCRIPTION = "Depends on the packages a Tuxbox-OS image lists for \
installation, so that a package upgrade also brings what a newer image \
adds. The boot package group and the image features are installed by the \
image itself."
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COREBASE}/meta/COPYING.MIT;md5=3da9cfbcb788c80a0384361b4de20420"

require recipes-distros/tuxbox/image/tuxbox-image-content.inc

# A changed list reaches a box only with a higher package revision. A build
# with a PR service raises it by itself; without one the revision stays.
PR = "r0"

# The list differs between machines.
PACKAGE_ARCH = "${MACHINE_ARCH}"
INHIBIT_DEFAULT_DEPS = "1"
PACKAGES = "${PN}"
# Only an image that installs it needs it; the list is not meant to be
# buildable for every machine of a world build.
EXCLUDE_FROM_WORLD = "1"

# tuxbox-dvb-force-load loads the proprietary DVB modules before
# systemd-modules-load, so that a module version CRC differing only by the
# toolchain does not block the boot.
RDEPENDS:${PN} = "${TUXBOX_IMAGE_CONTENT} tuxbox-dvb-force-load"

# Packages that left the image and have no successor. The updater removes
# them from a box that still has them. Names stay on the list for the whole
# version line, so that a box can skip any number of feed states. A package
# that another one replaces needs no entry: its successor names it in
# RREPLACES and RCONFLICTS.
TUXBOX_REMOVED_PACKAGES ?= ""

do_configure[noexec] = "1"
do_compile[noexec] = "1"

do_install () {
	install -d ${D}${datadir}/tuxbox
	{
		echo "# Packages that left the image without a successor, one per line."
		for name in ${TUXBOX_REMOVED_PACKAGES}; do
			# The updater could not remove what this package depends on.
			case " ${RDEPENDS:${PN}} " in
				*" $name "*) bbfatal "TUXBOX_REMOVED_PACKAGES names $name, which the image still installs" ;;
			esac
			echo "$name"
		done
	} > ${D}${datadir}/tuxbox/removed-packages
}

FILES:${PN} = "${datadir}/tuxbox/removed-packages"
