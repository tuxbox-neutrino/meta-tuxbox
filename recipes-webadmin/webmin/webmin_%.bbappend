WEBMIN_PORT ?= "10000"
WEBMIN_PORT:qemux86-64 = "10001"

PR:append = ".14"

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

SRC_URI:append = " file://neutrino-logo.png file://webmin-setup-companion \
	file://webmin-tmpfiles.conf"

# Webmin's temporary files, among them uploads and backups on their way to
# the browser, go to /tmp/.webmin by default. /tmp is a RAM disk on the
# boxes, and their RAM is short, so the files go to the flash instead.
# The path has the form that Webmin's Advanced Options page stores, a
# base directory plus the default temp directory name .webmin, so that
# saving the page keeps it while that name is not changed. The page
# also requires every parent to be searchable by group and others, which
# rules out Webmin's own 0700 directory /var/webmin. Webmin's periodic
# sweep of stale temp files is a scheduled job that the package does not
# set up, so a systemd-tmpfiles rule empties the directory at boot and
# removes files older than seven days. Without systemd the files stay in
# /tmp, which is emptied at boot.
WEBMIN_TEMPDIR = "${@bb.utils.contains('DISTRO_FEATURES', 'systemd', '${localstatedir}/lib/webmin/.webmin', '', d)}"
WEBMIN_TEMPDIR_MARK = "${localstatedir}/webmin/tempdir.set"
FILES:${PN} += "${nonarch_libdir}/tmpfiles.d/webmin.conf"

do_install:append() {
	if [ -n "${WEBMIN_NEUTRINO_PLUGIN}" ]; then
		install -D -m 0755 ${WORKDIR}/webmin-setup-companion \
			${D}${WEBMIN_COMPANION}
	fi

	if [ -n "${WEBMIN_TEMPDIR}" ]; then
		install -d -m 0755 ${D}$(dirname ${WEBMIN_TEMPDIR})
		install -D -m 0644 ${WORKDIR}/webmin-tmpfiles.conf \
			${D}${nonarch_libdir}/tmpfiles.d/webmin.conf
		sed -i -e 's,@WEBMIN_TEMPDIR@,${WEBMIN_TEMPDIR},g' \
			${D}${nonarch_libdir}/tmpfiles.d/webmin.conf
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
		if [ -n "${WEBMIN_TEMPDIR}" ]; then
			sed -i \
				-e '/^tempdir=/d' \
				-e '/^tempdirdelete=/d' \
				${D}${sysconfdir}/webmin/config
			echo "tempdir=${WEBMIN_TEMPDIR}" >> ${D}${sysconfdir}/webmin/config
			echo "tempdirdelete=1" >> ${D}${sysconfdir}/webmin/config
		fi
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
	# opkg keeps a changed config on an update, so it may lack the temp
	# directory setting. The setting is added once, when the config has
	# no non-empty tempdir= and the mark is absent; the mark keeps a later
	# return to the default in Webmin from being undone by the next update.
	# The new config is written to a copy that replaces the original in
	# one rename. The steps run as the condition of an if, so that a
	# failure leaves config and mark as they were and does not end the
	# script under "set -e" before the parts that follow, which restore
	# the service after an upgrade.
	cfg=$D${sysconfdir}/webmin/config
	new=$cfg.tempdir-new
	mark=$D${WEBMIN_TEMPDIR_MARK}
	if [ -n "${WEBMIN_TEMPDIR}" ] && [ -f "$cfg" ] && [ ! -e "$mark" ]; then
		if grep -q '^tempdir=.' "$cfg" || {
			last=$(tail -c 1 "$cfg") &&
			cp -p "$cfg" "$new" &&
			{ sed -e '/^tempdir=/d' -e '/^tempdirdelete=/d' "$cfg" &&
			  { [ -z "$last" ] || echo; } &&
			  printf 'tempdir=%s\ntempdirdelete=1\n' \
				"${WEBMIN_TEMPDIR}"; } > "$new" &&
			mv -f "$new" "$cfg"; }; then
			touch "$mark" || true
		fi
		rm -f "$new" || true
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

# Webmin writes run-time state into two of its conffiles: the routes of
# the websockets it opens into miniserv.conf (websockets_/<module>/ws-*),
# which stay behind when their clean-up does not run, and the cached
# end-of-life data of the OS and an empty web prefix into config. A file
# that holds them never matches the packaged one, so opkg would keep it on
# every update and put the new one next to it. Webmin recreates all of it.
# opkg runs the prerm of the installed package before it compares the
# files, and the opkg of the boxes runs the new package's preinst only
# after that, so this part, put after the one that stops the server, drops
# the state on an upgrade. It acts from the next update on: opkg runs the
# prerm of the package being replaced. A file then matches the packaged
# one again when the user changed nothing and Webmin wrote it back with
# the keys in their order; the packaged files consist of key=value lines
# only, without comments or blank lines, which Webmin would drop. Settings
# of the user, and older packaged values in a file that opkg kept before,
# still keep a file from being replaced.
webmin_drop_run_time_state() {
	if [ -z "$D" ] && [ "$1" = upgrade ]; then
		if [ -f ${sysconfdir}/webmin/miniserv.conf ]; then
			sed -i -e '\,^websockets_/[^/=]*/ws-[^/=]*=,d' \
				${sysconfdir}/webmin/miniserv.conf || true
		fi
		if [ -f ${sysconfdir}/webmin/config ]; then
			sed -i \
				-e '/^os_eol_db=/d' \
				-e '/^os_eol_about=/d' \
				-e '/^os_eol_expired=/d' \
				-e '/^os_eol_expiring=/d' \
				-e '/^os_eol=/d' \
				-e '/^os_eol_in=/d' \
				-e '/^os_ext_eol=/d' \
				-e '/^os_ext_eol_in=/d' \
				-e '/^webprefix=$/d' \
				${sysconfdir}/webmin/config || true
		fi
	fi
}

python webmin_add_drop_run_time_state() {
    var = 'pkg_prerm:%s' % d.getVar('PN')
    prerm = d.getVar(var) or '#!/bin/sh\n'
    d.setVar(var, prerm + d.getVar('webmin_drop_run_time_state'))
}
PACKAGESPLITFUNCS:append = " webmin_add_drop_run_time_state"

pkg_postrm:${PN}:append() {
#!/bin/sh
	if [ -z "$D" ] && [ "$1" = remove ] && [ -x /run/webmin-setup-companion ]; then
		/run/webmin-setup-companion queue remove || true
	fi
}
