SUMMARY = "Web-based administration interface"
HOMEPAGE = "https://webmin.com/"
LICENSE = "BSD-3-Clause"
LIC_FILES_CHKSUM = "file://LICENCE;md5=0a6446108c96d0819d21e40b48109507"

PR = "r11"

SRC_URI = "https://github.com/webmin/webmin/releases/download/${PV}/webmin-${PV}.tar.gz \
           file://setup.sh \
           file://webmin.service \
           file://0001-fix-authentic-theme-harden-sysinfo-parsing.patch \
           file://0001-fix-mount-enable-autofs-support-only-with-a-map-file.patch \
           file://0002-fix-mount-match-mounts-on-directories-behind-symlinks.patch \
           file://0003-feat-mount-offer-systemd-automount-for-fstab-entries.patch \
           "

SRC_URI[md5sum] = "de4af3bdf9617516aa37df12793a0a24"
SRC_URI[sha256sum] = "9a6bed457f73993c05306646faf3fc01809082696fa3d040e296e96bbc2c8a7e"

UPSTREAM_CHECK_URI = "https://api.github.com/repos/webmin/webmin/releases/latest"
UPSTREAM_CHECK_REGEX = "\"tag_name\": \"(?P<pver>[0-9]+(\.[0-9]+)+)\""

inherit perlnative update-rc.d systemd

do_configure() {
    # Remove binaries and plugins for other platforms
    rm -rf acl/Authen-SolarisRBAC-0.1*
    rm -rf format bsdexports hpuxexports sgiexports
    rm -rf zones rbac smf ipfw ipfilter dfsadmin
    rm -f mount/freebsd-mounts* mount/netbsd-mounts*
    rm -f mount/openbsd-mounts* mount/macos-mounts*

    # Remove some plugins for the moment
    rm -rf lilo frox wuftpd telnet pserver cpan shorewall webalizer cfengine fsdump pap
    rm -rf majordomo fetchmail sendmail mailboxes procmail filter mailcap dovecot exim spam qmailadmin postfix
    rm -rf stunnel squid sarg pptp-client pptp-server jabber openslp sentry cluster-* vgetty burner heartbeat

    # Adjust configs
    [ -f init/config-debian-linux ] && mv init/config-debian-linux init/config-generic-linux
    sed -i "s/shutdown_command=.*/shutdown_command=poweroff/" init/config-generic-linux
    echo "exclude=bootmisc.sh,single,halt,reboot,hostname.sh,modutils.sh,mountall.sh,mountnfs.sh,networking,populate-volatile.sh,rmnologin.sh,save-rtc.sh,umountfs,umountnfs.sh,hwclock.sh,checkroot.sh,banner.sh,udev,udev-cache,devpts.sh,psplash.sh,sendsigs,fbsetup,bootlogd,stop-bootlogd,sysfs.sh,syslog,syslog.busybox,urandom,webmin,functions.initscripts,read-only-rootfs-hook.sh" >> init/config-generic-linux
    echo "excludefs=devpts,devtmpfs,usbdevfs,proc,tmpfs,sysfs,debugfs" >> mount/config-generic-linux

    [ -f exports/config-debian-linux ] && mv exports/config-debian-linux exports/config-generic-linux
    sed -i "s/killall -HUP rpc.nfsd && //" exports/config-generic-linux
    sed -i "s/netstd_nfs/nfsserver/g" exports/config-generic-linux
    sed -i "s/os_support=.*/os_support=generic-linux/" net/module.info
    # net-lib.pl loads <os_type>-lib.pl. The Debian backend edits
    # /etc/network/interfaces for ifupdown, which configures the boxes.
    echo "do 'debian-linux-lib.pl';" > net/generic-linux-lib.pl
    # Software Packages works with opkg through its ipkg backend.
    sed -i "s/^os_support=/os_support=generic-linux /" software/module.info

    # Fix naming that causes problems at packaging time
    find . -name "*\**" | while read -r from
    do
        to=`echo "$from" | sed "s/\\*/ALL/"`
        mv "$from" "$to"
    done

    # Remove some other files we don't need
    find . -name "config-*" -a \! -name "config-generic-linux" -a \! -name "config-ALL-linux" -a \! -name "*.pl" -delete
    find . -regextype posix-extended -regex ".*/(openserver|aix|osf1|osf|openbsd|netbsd|freebsd|unixware|solaris|macos|irix|hpux|cygwin|windows)-lib\.pl" -delete
    rm -f webmin-gentoo-init webmin-openrc-init webmin-caldera-init webmin-debian-pam webmin-pam

    # Don't need these at runtime (and we have our own setup script)
    rm -f setup.sh
    rm -f setup.pl

    # Use pidof for finding PIDs
    sed -i "s/find_pid_command=.*/find_pid_command=pidof NAME/" config-generic-linux
}

WEBMIN_LOGIN ?= "admin"
WEBMIN_PASSWORD ?= "password"

do_install() {
    install -d ${D}${sysconfdir}
    install -d ${D}${sysconfdir}/webmin
    install -d ${D}${sysconfdir}/init.d
    install -m 0755 webmin-init ${D}${sysconfdir}/init.d/webmin

    install -d ${D}${systemd_unitdir}/system
    install -m 0644 ${WORKDIR}/webmin.service ${D}${systemd_unitdir}/system
    sed -i -e 's,@SYSCONFDIR@,${sysconfdir},g' \
           ${D}${systemd_unitdir}/system/webmin.service

    install -d ${D}${localstatedir}
    install -d ${D}${localstatedir}/webmin

    install -d ${D}${libexecdir}/webmin
    cd ${S} || exit 1
    tar --no-same-owner --exclude='./patches' --exclude='./.pc' -cpf - . \
        | tar --no-same-owner -xpf - -C ${D}${libexecdir}/webmin

    rm -f ${D}${libexecdir}/webmin/webmin-init
    rm -f ${D}${libexecdir}/webmin/ajaxterm/ajaxterm/configure.initd.gentoo
    rm -rf ${D}${libexecdir}/webmin/patches

    # Run setup script
    export perl=perl
    export perl_runtime=${bindir}/perl
    export prefix=${D}
    export wadir=${libexecdir}/webmin
    export config_dir=${sysconfdir}/webmin
    export var_dir=${localstatedir}/webmin
    export os_type=generic-linux
    export os_version=0
    export real_os_type="${DISTRO_NAME}"
    export real_os_version="${DISTRO_VERSION}"
    export port=10000
    export login=${WEBMIN_LOGIN}
    export password=${WEBMIN_PASSWORD}
    export ssl=0
    export atboot=1
    export no_pam=1
    ${S}/../setup.sh

    # Ensure correct PERLLIB path
    sed -i -e 's#${D}##g' ${D}${sysconfdir}/webmin/start

    # Prefer the modern authentic theme by default.
    if [ -f ${D}${sysconfdir}/webmin/config ]; then
        sed -i -e '/^theme=/d' ${D}${sysconfdir}/webmin/config
        echo "theme=authentic-theme" >> ${D}${sysconfdir}/webmin/config
    fi
    # The theme writes its error pages into miniserv.conf when it first
    # shows the login page. Ship them, so that the file stays as packaged
    # and takes later updates.
    if [ -f ${D}${sysconfdir}/webmin/miniserv.conf ]; then
        sed -i -e '/^error_handler_40[134]=/d' \
            ${D}${sysconfdir}/webmin/miniserv.conf
        printf 'error_handler_%s=%s.cgi\n' 401 401 403 403 404 404 \
            >> ${D}${sysconfdir}/webmin/miniserv.conf
    fi
}

INITSCRIPT_NAME = "webmin"
INITSCRIPT_PARAMS = "start 99 5 3 2 . stop 10 0 1 6 ."

SYSTEMD_SERVICE:${PN} = "webmin.service"
SYSTEMD_AUTO_ENABLE:${PN} = "disable"

# What the user sets in Webmin: logins and passwords, miniserv (port,
# allowed hosts, SSL), the global and the module configuration. On an
# update opkg keeps a changed file and puts the packaged one next to it as
# <file>-opkg.
CONFFILES:${PN} = "${sysconfdir}/webmin/miniserv.conf \
    ${sysconfdir}/webmin/miniserv.users ${sysconfdir}/webmin/config \
    ${sysconfdir}/webmin/webmin.acl ${sysconfdir}/webmin/*/config \
"

# The Perl modules that miniserv, the web libraries and vendor_perl load,
# including the ones they try inside eval (gzip, session database, syslog).
# Every one is a hard dependency: the boxes install no recommended packages,
# so perl-modules, which only recommends the modules, brings none of them.
# Encode loads Encode::Encoding through "use parent", which the dependencies
# generated for perl's own packages do not cover.
RDEPENDS:${PN} += "perl \
    perl-module-autoloader perl-module-b perl-module-base \
    perl-module-bytes perl-module-carp perl-module-compress-zlib \
    perl-module-config perl-module-constant perl-module-cwd \
    perl-module-data-dumper perl-module-digest-md5 perl-module-digest-sha \
    perl-module-encode perl-module-encode-encoding perl-module-errno \
    perl-module-experimental perl-module-exporter \
    perl-module-exporter-heavy perl-module-fcntl perl-module-feature \
    perl-module-file-basename perl-module-file-copy perl-module-file-find \
    perl-module-file-glob perl-module-file-spec perl-module-file-spec-unix \
    perl-module-file-temp perl-module-findbin perl-module-integer \
    perl-module-io-file perl-module-io-handle perl-module-io-select \
    perl-module-io-socket-inet perl-module-json-pp \
    perl-module-json-pp-boolean perl-module-lib perl-module-list-util \
    perl-module-math-bigfloat perl-module-math-bigint \
    perl-module-mime-base64 perl-module-ndbm-file perl-module-overload \
    perl-module-posix perl-module-re perl-module-scalar-util \
    perl-module-sdbm-file perl-module-socket perl-module-strict \
    perl-module-symbol perl-module-sys-hostname perl-module-sys-syslog \
    perl-module-tie-hash perl-module-time-hires perl-module-time-local \
    perl-module-time-seconds perl-module-utf8 perl-module-vars \
    perl-module-warnings perl-module-xsloader \
"

# Scheduled Webmin functions: miniserv runs them through webmincron.pl, and
# the time, system-status and webmin modules load webmincron.
RDEPENDS:${PN} += "${PN}-module-webmincron"

# The command line tools in bin/, which changepass.pl calls, read their
# options with Getopt::Long, print their help with Pod::Usage, which loads
# its formatter Pod::Text::Color inside eval, and colour their output with
# Term::ANSIColor. With md5pass=1 they hash a password with acl/md5-lib.pl.
RDEPENDS:${PN} += "perl-module-getopt-long perl-module-pod-usage \
    perl-module-pod-text perl-module-pod-text-color \
    perl-module-term-ansicolor ${PN}-module-acl \
"

PACKAGES_DYNAMIC += "webmin-module-* webmin-theme-*"
RRECOMMENDS:${PN} += "webmin-module-system-status"
RRECOMMENDS:${PN} += "webmin-theme-authentic-theme"
RDEPENDS:webmin-theme-authentic-theme += "perl-module-file-path"
# File Manager opens files through an encoding layer and System Logs writes
# into a scalar: both load PerlIO and the layer's module at run time.
RDEPENDS:${PN}-module-filemin += "perl-module-perlio perl-module-perlio-encoding"
RDEPENDS:${PN}-module-logviewer += "perl-module-perlio perl-module-perlio-scalar"
# System Time asks the init module for chronyd and systemd-timesyncd, and
# Scheduled Cron Jobs starts and stops crond through it.
RDEPENDS:${PN}-module-time += "${PN}-module-init"
RDEPENDS:${PN}-module-cron += "${PN}-module-init"

PACKAGES += "${PN}-module-proc ${PN}-module-raid ${PN}-module-exports ${PN}-module-fdisk ${PN}-module-lvm"
RDEPENDS:${PN}-module-proc = "procps"
RDEPENDS:${PN}-module-raid = "mdadm"
RDEPENDS:${PN}-module-exports = "perl-module-file-basename perl-module-file-path perl-module-cwd perl-module-file-spec perl-module-file-spec-unix"
RRECOMMENDS:${PN}-module-fdisk = "parted"
RRECOMMENDS:${PN}-module-lvm = "lvm2"

python populate_packages:prepend() {
    import os, os.path

    wadir = bb.data.expand('${libexecdir}/webmin', d)
    wadir_image = bb.data.expand('${D}', d) + wadir
    modules = []
    themes = []
    for mod in os.listdir(wadir_image):
        modinfo = os.path.join(wadir_image, mod, "module.info")
        themeinfo = os.path.join(wadir_image, mod, "theme.info")
        if os.path.exists(modinfo):
            modules.append(mod)
        elif os.path.exists(themeinfo):
            themes.append(mod)

    do_split_packages(d, wadir, '^(%s)$' % "|".join(modules), 'webmin-module-%s', 'Webmin module for %s', extra_depends='perl', allow_dirs=True, prepend=True)
    do_split_packages(d, wadir, '^(%s)$' % "|".join(themes), 'webmin-theme-%s', 'Webmin theme for %s', extra_depends='perl', allow_dirs=True, prepend=True)
}

# Time-savers
package_do_pkgconfig() {
    :
}
