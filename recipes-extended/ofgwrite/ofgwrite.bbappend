# Use the tuxbox-neutrino maintained fork to keep flash behavior branding-free
# and aligned with active-slot flashing requirements.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# lib/lvgl is a git submodule holding LVGL, and a git:// fetch leaves it
# empty. LVGL is fetched instead as the source archive of the commit that
# the submodule names, checked by its sha256; gitsm:// would mirror the
# complete LVGL repository into each download directory.
# SRC_URI names the archive of LVGL_SRCREV, so LVGL_SRCREV and
# SRC_URI[lvgl.sha256sum] change together. The archive is unpacked into
# ${WORKDIR}/${LVGL_SUBDIR}; the comment above ofgwrite_place_lvgl says
# where it goes from there.
# 80ca777e37a2 is LVGL v9.6.0.
LVGL_SRCREV = "80ca777e37a2b176770726a02e07a6fb79ef0b39"
LVGL_SUBDIR = "lvgl-src"

SRC_URI = "git://github.com/tuxbox-neutrino/ofgwrite.git;protocol=https;branch=master"
SRC_URI += " \
	https://github.com/lvgl/lvgl/archive/${LVGL_SRCREV}.tar.gz;name=lvgl;downloadfilename=lvgl-${LVGL_SRCREV}.tar.gz;subdir=${LVGL_SUBDIR};striplevel=1 \
	file://flash-backend-ofgwrite.sh \
	file://flash-ofgwrite-preflight.sh \
	file://tuxbox-flash-restore.sh \
	file://tuxbox-flash-restore.service \
	file://flash-online-check.sh \
"
SRC_URI[lvgl.sha256sum] = "1c10f77b8e5e7776366d56de5645958f3312b3926b71a2a811d819fc0ad0cbaa"
# GitHub generates such archives on request and may change their bytes
# (QA check src-uri-bad); a changed archive fails the sha256 check
# instead of entering the build. Cloning LVGL with git, as the check
# suggests, would fetch its whole history. INSANE_SKIP drops the whole
# check src-uri-bad, also its test for ${PN} in SRC_URI.
INSANE_SKIP += "src-uri-bad"
# SRCREV inherited from base recipe (${AUTOREV}) — always picks latest
# master of the tuxbox-neutrino fork. Version is derived via gitpkgv
# from the nearest version tag, so no manual pinning is required.

# Epoch bump: transition from legacy "4.x+git1000+..." versioning to
# tag-derived PKGV via gitpkgv.  PE=1 ensures the new version sorts
# higher than any previous "4.x+git1000+..." package in the feed.
# PV uses a fixed base (parse-time safe); PKGV is derived at package
# time from git describe against the nearest version tag.
PE = "1"
GITPKGV_PREFIX = "."
GITPKGVTAG_STYLE = "count-short"
PV = "5.0.4+git${SRCPV}"
PKGV = "${GITPKGVTAG}"

# LVGL in lib/lvgl is MIT. Its font Montserrat 14 with Font Awesome
# symbols, which ofgwrite sets as LV_FONT_DEFAULT, is OFL-1.1.
# fonts/ofg_font.c is a subset of the DejaVu Sans font, under the
# Bitstream Vera and the Arev terms; files/custom-licenses holds the
# Arev text.
LICENSE = "GPL-2.0-or-later & MIT & BitstreamVera & LicenseRef-Arev & OFL-1.1"
# Licence files of the parts above, as their sources ship them; a
# changed file stops the build. The LVGL files come from the archive
# in SRC_URI and change only together with LVGL_SRCREV. A source tree
# without lib/lvgl or tools/fonts fails in do_populate_lic.
LIC_FILES_CHKSUM += " \
	file://lib/lvgl/LICENCE.txt;md5=4570b6241b4fced1d1d18eb691a0e083 \
	file://lib/lvgl/scripts/generators/built_in_font/font_license/Montserrat/OFL.txt;md5=b5170b54aff412cfd0bed5aa23205738 \
	file://lib/lvgl/scripts/generators/built_in_font/font_license/FontAwesome5/LICENSE.txt;md5=57f9201afe70f877988912a7b233de47 \
	file://tools/fonts/DejaVuSans-LICENSE.txt;md5=40be31bab1e825a1db5398a112e1dc0e \
"

# ofgwrite_place_lvgl does nothing with EXTERNALSRC (devtool), where the
# archive is not fetched: a source tree that uses LVGL has to bring its
# own lib/lvgl. If that holds plain files and no submodule checkout,
# edits below lib/lvgl do not trigger a rebuild.
# Otherwise S has to be the top of a git checkout, and the function
# reads the entry lib/lvgl in its HEAD. Without such an entry the
# archive stays in ${WORKDIR}/${LVGL_SUBDIR} and S is left as it is.
# With an entry, it has to be a gitlink to LVGL_SRCREV, and lib/lvgl has
# to be absent or an empty directory that is no symlink; the archive
# then takes its place. Where a condition does not hold, the function
# stops the build.
python ofgwrite_place_lvgl() {
    if d.getVar('EXTERNALSRC'):
        return
    s = d.getVar('S')
    src = os.path.join(d.getVar('WORKDIR'), d.getVar('LVGL_SUBDIR'))
    want = d.getVar('LVGL_SRCREV')
    try:
        top, _ = bb.process.run(['git', 'rev-parse', '--show-toplevel'], cwd=s)
        out, _ = bb.process.run(['git', 'ls-tree', 'HEAD', 'lib/lvgl'], cwd=s)
    except bb.process.ExecutionError as e:
        bb.fatal("ofgwrite: cannot read lib/lvgl in %s: %s" % (s, e))
    if os.path.realpath(top.strip()) != os.path.realpath(s):
        bb.fatal("ofgwrite: %s is not the top of a git checkout" % s)
    fields = out.split()
    if not fields:
        return
    if len(fields) < 3 or fields[1] != 'commit':
        bb.fatal("ofgwrite: lib/lvgl is no submodule (%s); the LVGL "
                 "archive in SRC_URI does not apply" % out.strip())
    if fields[2] != want:
        bb.fatal("ofgwrite: lib/lvgl names LVGL commit %s, but SRC_URI "
                 "fetches %s; change LVGL_SRCREV and SRC_URI[lvgl.sha256sum] "
                 "together" % (fields[2], want))
    dest = os.path.join(s, 'lib', 'lvgl')
    if os.path.islink(dest) or (os.path.lexists(dest) and
                                (not os.path.isdir(dest) or os.listdir(dest))):
        bb.fatal("ofgwrite: %s is not an empty directory" % dest)
    if not os.path.isdir(src):
        bb.fatal("ofgwrite: the LVGL archive is missing in %s" % src)
    if os.path.lexists(dest):
        os.rmdir(dest)
    bb.utils.mkdirhier(os.path.dirname(dest))
    os.rename(src, dest)
}
do_unpack[cleandirs] += "${WORKDIR}/${LVGL_SUBDIR}"
do_unpack[postfuncs] += "ofgwrite_place_lvgl"

DEPENDS:append = " openssl"
RDEPENDS:${PN}:append = " unzip"
CFLAGS:append = " -Wno-error=format-security"
PACKAGE_ARCH = "${MACHINE_ARCH}"

inherit systemd

do_install:append() {
	install -m 0755 ${S}/ofgwrite_caller ${D}${bindir}/ofgwrite_caller
	install -d ${D}${libexecdir}/tuxbox
	install -m 0755 ${S}/ofgwrite_handoff ${D}${libexecdir}/tuxbox/ofgwrite-handoff
	install -m 0755 ${WORKDIR}/flash-backend-ofgwrite.sh ${D}${libexecdir}/tuxbox/flash-backend-ofgwrite.sh
	install -m 0755 ${WORKDIR}/tuxbox-flash-restore.sh ${D}${libexecdir}/tuxbox/tuxbox-flash-restore.sh
	install -m 0755 ${WORKDIR}/flash-ofgwrite-preflight.sh ${D}${bindir}/flash-backend-preflight
	install -m 0755 ${WORKDIR}/flash-online-check.sh ${D}${bindir}/flash-online-check
	install -d ${D}${systemd_system_unitdir}
	install -m 0644 ${WORKDIR}/tuxbox-flash-restore.service ${D}${systemd_system_unitdir}/tuxbox-flash-restore.service
	install -d ${D}${sysconfdir}/tuxbox
	cat > ${D}${sysconfdir}/tuxbox/flash-machine-profile.conf <<EOF
FLASH_MACHINE="${MACHINE}"
FLASH_MACHINEBUILD="${MACHINEBUILD}"
FLASH_MACHINE_DRIVER="${MACHINE_DRIVER}"
FLASH_IMAGE_DIR="${IMAGEDIR}"
FLASH_MTD_KERNEL="${MTD_KERNEL}"
FLASH_MTD_ROOTFS="${MTD_ROOTFS}"
FLASH_KERNEL_FILE="${KERNEL_FILE}"
FLASH_ROOTFS_FILE="${ROOTFS_FILE}"
FLASH_IMAGE_FSTYPES="${IMAGE_FSTYPES}"
FLASH_MACHINE_CAP_OFGWRITE="${TUXBOX_FLASH_MACHINE_CAP_OFGWRITE}"
FLASH_SLOT_COUNT="${TUXBOX_FLASH_SLOT_COUNT}"
FLASH_ROOTFS_SUBDIR_PREFIX="${TUXBOX_FLASH_ROOTFS_SUBDIR_PREFIX}"
FLASH_SLOT_KERNEL_LABEL_PREFIX="${TUXBOX_FLASH_SLOT_KERNEL_LABEL_PREFIX}"
FLASH_SLOT_ROOTFS_LABEL_PREFIX="${TUXBOX_FLASH_SLOT_ROOTFS_LABEL_PREFIX}"
FLASH_SLOT_ROOTFS_SHARED_LABEL="${TUXBOX_FLASH_SLOT_ROOTFS_SHARED_LABEL}"
FLASH_ACTIVE_SLOT_SOURCE="${TUXBOX_FLASH_ACTIVE_SLOT_SOURCE}"
FLASH_ARCHIVE_NAME_PREFIXES="${TUXBOX_FLASH_ARCHIVE_NAME_PREFIXES}"
FLASH_SCRIPT_MODE="${TUXBOX_FLASH_SCRIPT_MODE}"
FLASH_BACKUP_BEFORE_ANY_FLASH_DEFAULT="${TUXBOX_FLASH_BACKUP_BEFORE_ANY_FLASH}"
FLASH_OFGWRITE_ALLOW_ACTIVE_SLOT_DEFAULT="${TUXBOX_FLASH_OFGWRITE_ALLOW_ACTIVE_SLOT}"
FLASH_OFGWRITE_ACTIVE_SLOT_REQUIRE_BACKUP_DEFAULT="${TUXBOX_FLASH_OFGWRITE_ACTIVE_SLOT_REQUIRE_BACKUP}"
FLASH_OFGWRITE_ACTIVE_SLOT_BACKUP_DIR_DEFAULT="${TUXBOX_FLASH_OFGWRITE_ACTIVE_SLOT_BACKUP_DIR}"
EOF
}

FILES:${PN}:append = " \
	${sysconfdir}/tuxbox/flash-machine-profile.conf \
	${bindir}/flash-backend-preflight \
	${bindir}/flash-online-check \
	${libexecdir}/tuxbox/ofgwrite-handoff \
	${libexecdir}/tuxbox/flash-backend-ofgwrite.sh \
	${libexecdir}/tuxbox/tuxbox-flash-restore.sh \
	${systemd_system_unitdir}/tuxbox-flash-restore.service \
"

SYSTEMD_SERVICE:${PN} = "tuxbox-flash-restore.service"
SYSTEMD_AUTO_ENABLE:${PN} = "enable"

PR:append = ".19"
