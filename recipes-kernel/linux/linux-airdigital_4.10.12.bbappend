FILESEXTRAPATHS:prepend := "${THISDIR}/linux-airdigital-4.10.12:"

# Override selected upstream kernel patches with refreshed variants to
# avoid patch-fuzz QA warnings on linux-airdigital 4.10.12.
SRC_URI:append = " file://0002-dvb-core-dmxdev-guard-null-feed-priv.patch"

PR:append = ".3"

# The kernel reaches a box with a flashed image. Installing the package
# must not write the kernel partition of the running slot.
pkg_postinst:kernel-image:h7 () {
	true
}
