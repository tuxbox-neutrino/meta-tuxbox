PR:append = ".3"

# satip-client 4ae8dd5 carries the oe-alliance ioctl patch upstream now, so it
# no longer applies to current AUTOREV heads and do_patch fails on every arm
# machine. Dropping it changes no numbering here: configure.ac lists h7, hd51
# and hd60 in its VMSG_TYPE2 boxtype test, and _IOC_NONE is 0 on arm, so the
# upstream header picks the same ioctls 11..17 by either route.
#
# oe-alliance-core removed it from the recipe on 5.6 and 6.0; we track 5.1,
# which has not moved since 2023. Drop this once the submodule follows a
# maintained branch.
SRC_URI:remove = "file://0001-auto-detect-and-avoid-ioctl-conflicts.patch"

# The recipe follows the head of the branch. Neutrino relies on how this
# revision behaves and the patch below changes a file that upstream often
# works on, so raise the revision by hand and test both together.
SRCREV = "f54c2d08084151b9ddd119ea540e42779df7dc88"

# With systemd a unit starts the client, before Neutrino and only on a box that
# has /etc/vtuner.conf. Images with SysVinit keep the script of the recipe.
FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

SRC_URI:append = " \
    file://0001-vtuner-give-every-session-a-device-of-its-own.patch \
    file://satipclient.service \
    file://satipclient-prepare.sh \
    file://satipclient-wait.sh \
"

inherit systemd

SYSTEMD_SERVICE:${PN} = "satipclient.service"

# With systemd an update and a removal leave the running client alone. Its
# tuners go when it ends, and Neutrino has them open: until it closes them the
# driver holds up both. What changed takes effect at the next start of the box.
systemd_postinst() {
if systemctl >/dev/null 2>/dev/null; then
	if [ -n "$D" ]; then
		systemctl --root="$D" enable ${SYSTEMD_SERVICE_ESCAPED}
	else
		systemctl daemon-reload
		systemctl enable ${SYSTEMD_SERVICE_ESCAPED}
	fi
fi
}

systemd_prerm() {
if [ "$1" != "upgrade" ] && [ -z "$D" ] && systemctl >/dev/null 2>/dev/null; then
	systemctl disable ${SYSTEMD_SERVICE_ESCAPED}
fi
}

do_install:append() {
    if ${@bb.utils.contains('DISTRO_FEATURES', 'systemd', 'true', 'false', d)}; then
        install -d ${D}${libexecdir} ${D}${systemd_system_unitdir}
        install -m 0755 ${WORKDIR}/satipclient-prepare.sh ${D}${libexecdir}/satipclient-prepare
        install -m 0755 ${WORKDIR}/satipclient-wait.sh ${D}${libexecdir}/satipclient-wait
        install -m 0644 ${WORKDIR}/satipclient.service ${D}${systemd_system_unitdir}/satipclient.service
        sed -i -e 's,@LIBEXECDIR@,${libexecdir},g' ${D}${systemd_system_unitdir}/satipclient.service
    fi
}
