PACKAGECONFIG ??= "curl"

DESCRIPTION += "Additional upgrade script. opkg-upgrade, opkg-autoremove"

LICENSE = "GPL-2.0-or-later & AGPL-3.0-only"

LIC_FILES_CHKSUM += " \
		file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788 \
"

SRCREV_opkg-upgrade = "${AUTOREV}"

PR:append = ".7"

SRC_URI += "git://github.com/dbt1/opkg-upgrade.git;protocol=https;name=opkg-upgrade;branch=master"

FILESEXTRAPATHS:prepend := "${THISDIR}/${BPN}:"

# opkg 0.5.0 takes an install that broke off for done: it ends with 0 although
# files are missing or cut short, and later runs call the package up to date.
#
# 0010 to 0012, 0014, 0023 and 0024 make an error of what does not fit on the
# file system. A new package is taken away again, an upgrade is completed by
# the next attempt, and the status file and the lists of the feeds stay whole.
# 0017 and 0019 to 0021 take a half installed package for outdated, install no
# package without what it needs, and forget what a failed install had planned.
# With 0022 a download that broke off does not make the next attempt fail, too.
# 0013, 0015 and 0018 are about packages that an installed one needs in just one
# version: what is installed is not turned down for that, it can be installed
# again, and packages that need each other are upgraded together. 0016 and 0025
# are about packages that nothing needs any more: what another package needs
# stays, and one that is named twice is removed once. With 0026 a package that
# a command names and that goes with another one as well is removed once, too.
SRC_URI += " \
    file://0010-opkg_archive-take-a-file-that-does-not-fit-for-an-error.patch \
    file://0011-opkg_install-write-the-list-of-files-before-the-files.patch \
    file://0012-opkg_conf-keep-the-status-file-if-the-new-one-does-not-fit.patch \
    file://0013-pkg_depends-do-not-turn-down-what-is-installed.patch \
    file://0014-opkg_install-leave-nothing-half-done-if-an-install-fails.patch \
    file://0015-pkg_depends-let-a-package-another-one-needs-be-reinstalled.patch \
    file://0016-opkg_solver_internal-keep-what-another-package-needs.patch \
    file://0017-opkg_solver_internal-forget-the-plan-of-a-failed-install.patch \
    file://0018-opkg_solver_internal-upgrade-together-what-needs-the-same-version.patch \
    file://0019-pkg-take-a-half-installed-package-for-outdated.patch \
    file://0020-opkg_install_internal-do-not-give-up-what-stays-installed.patch \
    file://0021-opkg_install_internal-install-no-package-without-what-it-needs.patch \
    file://0022-opkg_download-do-not-stop-at-a-part-of-a-package.patch \
    file://0023-file_util-keep-the-list-of-a-feed-if-the-new-one-does-not-fit.patch \
    file://0024-opkg_install-leave-room-for-the-status-file.patch \
    file://0025-opkg_solver_internal-remove-an-orphan-only-once.patch \
    file://0026-opkg_action-do-not-remove-a-package-a-second-time.patch \
"

do_install:append () {
        install -m 755 ${WORKDIR}/git/opkg-upgrade.sh ${D}${bindir}
        install -m 755 ${WORKDIR}/git/system-update ${D}${bindir}
        # Called by the package manager of the GUI after a removal.
        install -m 755 ${WORKDIR}/git/opkg-autoremove ${D}${bindir}
        # The images are built without recommended packages. A package
        # installed by hand must not bring them in either.
        echo "option no_install_recommends 1" >> ${D}${sysconfdir}/opkg/opkg.conf
}
