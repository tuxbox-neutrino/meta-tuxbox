FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

SRC_URI:append = " file://interfaces \
		   file://networking.service \
		   file://networking \
		   file://ifupdown-pre.service \
		   file://99-link-up \
"

PR:append = ".7"

do_install:append() {
	install -d ${D}${systemd_unitdir}/system/multi-user.target.wants/ ${D}${sysconfdir}/network ${D}${sysconfdir}/default
	install -d ${D}${sysconfdir}/network/if-pre-up.d
	install -d ${D}${sysconfdir}/systemd/system/multi-user.target.wants
	install -d ${D}${sysconfdir}/systemd/system/sockets.target.wants
	install -d ${D}${sysconfdir}/systemd/system/network-online.target.wants
	install -m0644 ${WORKDIR}/interfaces ${D}${sysconfdir}/network/interfaces
	install -m0644 ${WORKDIR}/networking.service ${D}${systemd_unitdir}/system/networking.service
	install -m0644 ${WORKDIR}/ifupdown-pre.service ${D}${systemd_unitdir}/system/ifupdown-pre.service
	install -m0644 ${WORKDIR}/networking ${D}${sysconfdir}/default/networking
	install -m0755 ${WORKDIR}/99-link-up ${D}${sysconfdir}/network/if-pre-up.d/99-link-up
	ln -sf ${systemd_unitdir}/system/networking.service ${D}${systemd_unitdir}/system/multi-user.target.wants/networking.service 
}

# The package leaves the systemd network services as the image has them.
# Name resolution depends on systemd-resolved: the DHCP client hands its
# name servers to it (udhcpc calls resolvconf), and /etc/resolv.conf points
# at the file it writes. systemd-networkd has no .network file for the
# wired link and leaves it to ifupdown.

FILES:${PN}:append = " lib/systemd"
CONFFILES:${PN} += " \
	${sysconfdir}/network/interfaces \
	${sysconfdir}/default/networking \
"
