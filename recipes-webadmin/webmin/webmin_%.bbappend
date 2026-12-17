WEBMIN_PORT ?= "10000"
WEBMIN_PORT:qemux86-64 = "10001"

PR:append = ".12"

# Theme and modules come with every installation: the boxes install no
# recommended packages (no_install_recommends in opkg.conf).
RDEPENDS:${PN}:append = " packagegroup-tuxbox-webmin-minimal"

# The Neutrino plugin that switches the service through systemctl. It is
# recommended rather than required, so that it can be removed on its own;
# Neutrino's package manager installs a plugin that a package recommends and
# that depends on it together with that package. The plugin's recipe is in
# the neutrino layer.
WEBMIN_NEUTRINO_PLUGIN = "${@bb.utils.contains('DISTRO_FEATURES', 'systemd', bb.utils.contains('BBFILE_COLLECTIONS', 'neutrino', 'webmin-setup', '', d), '', d)}"
RRECOMMENDS:${PN}:append = " ${WEBMIN_NEUTRINO_PLUGIN}"

# Neutrino's package manager offers removal only for packages of the
# sections neutrino-plugin and optional.
SECTION:${PN} = "optional"

# This bbappend also lands on the webmin recipe in meta-openembedded, whose
# FILESPATH does not include our directory.
FILESEXTRAPATHS:prepend := "${THISDIR}/files:"

# N_ICONS_DIR for the boot image the login background links to.
require recipes-neutrino/neutrino/neutrino-common-vars.inc

SRC_URI:append = " file://neutrino-logo.png file://webmin-setup-companion"

do_install:append() {
	if [ -n "${WEBMIN_NEUTRINO_PLUGIN}" ]; then
		install -D -m 0755 ${WORKDIR}/webmin-setup-companion \
			${D}${WEBMIN_COMPANION}
	fi

	if [ -f ${D}${sysconfdir}/webmin/miniserv.conf ]; then
		sed -i -e "s/^port=.*/port=${WEBMIN_PORT}/" \
			${D}${sysconfdir}/webmin/miniserv.conf
	fi

	if [ -f ${D}${sysconfdir}/webmin/config ]; then
		sed -i \
			-e '/^nowebminup=/d' \
			-e '/^noselfwebminup=/d' \
			${D}${sysconfdir}/webmin/config
		echo "nowebminup=1" >> ${D}${sysconfdir}/webmin/config
		echo "noselfwebminup=1" >> ${D}${sysconfdir}/webmin/config
	fi

	if [ -f ${D}${sysconfdir}/webmin/software/config ]; then
		sed -i \
			-e '/^package_system=/d' \
			-e '/^update_system=/d' \
			${D}${sysconfdir}/webmin/software/config
		echo "package_system=ipkg" >> ${D}${sysconfdir}/webmin/software/config
		echo "update_system=ipkg" >> ${D}${sysconfdir}/webmin/software/config
	fi

	# Cronie uses /etc/cron/crontabs in this distro setup.
	if [ -f ${D}${sysconfdir}/webmin/cron/config ]; then
		sed -i -e '/^cron_dir=/d' ${D}${sysconfdir}/webmin/cron/config
		echo "cron_dir=${sysconfdir}/cron/crontabs" >> ${D}${sysconfdir}/webmin/cron/config
	fi

	# Neutrino branding. The Authentic Theme takes these three straight from
	# its config directory and keys them by file name alone: a readable file
	# switches the option on, a missing one switches it off. There is no
	# separate flag to set (settings-logos.cgi, settings-backgrounds.cgi).
	install -d ${D}${sysconfdir}/webmin/authentic-theme
	# 180x90 is the size the theme asks for; it does not scale the file.
	install -m 0644 ${WORKDIR}/neutrino-logo.png \
		${D}${sysconfdir}/webmin/authentic-theme/logo.png
	install -m 0644 ${WORKDIR}/neutrino-logo.png \
		${D}${sysconfdir}/webmin/authentic-theme/logo_welcome.png
	# Login background: follow whatever boot image the neutrino package
	# ships instead of copying it. Without neutrino the link dangles, which
	# only turns the background off - the theme tests the file for -r.
	ln -sf ${N_ICONS_DIR}/start.jpg \
		${D}${sysconfdir}/webmin/authentic-theme/background_content.png
}

# The theme settings replace the two logos with an uploaded file.
CONFFILES:${PN} += "${sysconfdir}/webmin/authentic-theme/logo.png \
	${sysconfdir}/webmin/authentic-theme/logo_welcome.png \
"

# opkg installs no recommended package, so a plain "opkg install webmin"
# leaves the plugin out, and "opkg remove --force-depends webmin", which opkg
# suggests while the plugin depends on webmin, leaves the plugin behind.
# webmin-setup-companion follows up in a runtime systemd unit once the opkg
# run has ended: it installs the plugin after a fresh installation (preinst
# "install", not "upgrade") and removes it after a removal (postrm "remove").
# Upgrades leave a removed plugin removed. When Neutrino's package manager has
# already handled the plugin, the unit finds nothing to do. These parts come
# first in each script, so their "#!/bin/sh" line is its shebang.
WEBMIN_COMPANION = "${libexecdir}/webmin-setup-companion"

pkg_preinst:${PN}:append() {
#!/bin/sh
	if [ -z "$D" ] && [ "$1" = install ] && [ -d /run/systemd/system ]; then
		touch /run/webmin-setup-install.pending || true
	fi
	if [ -z "$D" ] && [ "$1" = install ]; then
		rm -f /run/webmin-upgrade.state
	fi
}

pkg_postinst:${PN}:append() {
#!/bin/sh
	if [ -z "$D" ] && [ -e /run/webmin-setup-install.pending ]; then
		rm -f /run/webmin-setup-install.pending
		if [ -x ${WEBMIN_COMPANION} ]; then
			${WEBMIN_COMPANION} queue install || true
		fi
	fi
}

# prerm runs while opkg holds its lock, so stopping the units here never cuts
# into an opkg run of theirs. opkg deletes the package's files before postrm:
# prerm keeps a copy in /run.
pkg_prerm:${PN}:append() {
#!/bin/sh
	if [ -z "$D" ] && [ "$1" = remove ] && [ -d /run/systemd/system ]; then
		systemctl stop webmin-setup-install.service \
			webmin-setup-remove.service >/dev/null 2>&1 || true
		if [ -x ${WEBMIN_COMPANION} ]; then
			cp ${WEBMIN_COMPANION} /run/webmin-setup-companion.new &&
				mv -f /run/webmin-setup-companion.new \
					/run/webmin-setup-companion || true
		fi
	fi
	if [ -z "$D" ] && [ "$1" = upgrade ] && [ -d /run/systemd/system ]; then
		state=
		systemctl -q is-active webmin.service && state="$state active"
		systemctl -q is-enabled webmin.service && state="$state enabled"
		echo "$state" > /run/webmin-upgrade.state || true
	fi
}

# On an upgrade the systemd.bbclass part of prerm stops and disables
# webmin.service, and that of postinst presets it to disabled
# (SYSTEMD_AUTO_ENABLE). prerm notes above whether the service ran and was
# enabled, and this part, put after the systemd one, restores both. preinst
# drops a note that an aborted upgrade left behind before a fresh install.
# opkg runs the prerm of the package being replaced, so an upgrade from a
# version without this note still leaves the service stopped and disabled.
webmin_restore_state() {
	if [ -z "$D" ] && [ -e /run/webmin-upgrade.state ]; then
		state=$(cat /run/webmin-upgrade.state)
		rm -f /run/webmin-upgrade.state
		case "$state" in
		*enabled*) systemctl enable webmin.service || true ;;
		esac
		case "$state" in
		*active*) systemctl --no-block restart webmin.service || true ;;
		esac
	fi
}

python webmin_add_restore_state() {
    var = 'pkg_postinst:%s' % d.getVar('PN')
    postinst = d.getVar(var) or '#!/bin/sh\n'
    d.setVar(var, postinst + d.getVar('webmin_restore_state'))
}
PACKAGESPLITFUNCS:append = " webmin_add_restore_state"

pkg_postrm:${PN}:append() {
#!/bin/sh
	if [ -z "$D" ] && [ "$1" = remove ] && [ -x /run/webmin-setup-companion ]; then
		/run/webmin-setup-companion queue remove || true
	fi
}
