PACKAGECONFIG ??= "curl"

DESCRIPTION += "Additional upgrade script. opkg-upgrade"

LICENSE = "GPL-2.0-or-later & AGPL-3.0-only"

LIC_FILES_CHKSUM += " \
		file://${COMMON_LICENSE_DIR}/AGPL-3.0-only;md5=73f1eb20517c55bf9493b7dd6e480788 \
"

SRCREV_opkg-upgrade = "${AUTOREV}"

PR:append = ".4"

SRC_URI += "git://github.com/dbt1/opkg-upgrade.git;protocol=https;name=opkg-upgrade;branch=master"

do_install:append () {
        install -m 755 ${WORKDIR}/git/opkg-upgrade.sh ${D}${bindir}
        install -m 755 ${WORKDIR}/git/system-update ${D}${bindir}
        # The images are built without recommended packages. A package
        # installed by hand must not bring them in either.
        echo "option no_install_recommends 1" >> ${D}${sysconfdir}/opkg/opkg.conf
}
