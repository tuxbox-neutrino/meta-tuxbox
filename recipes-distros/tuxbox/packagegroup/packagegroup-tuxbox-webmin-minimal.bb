# Packagegroup: Tuxbox Webmin Minimal
#
# Theme and curated module subset for STB use-cases. webmin depends on this
# group, not the other way round: an installed package that depends on
# webmin keeps opkg from removing webmin.

DESCRIPTION = "Tuxbox-OS minimal Webmin theme and module set for STB devices"
LICENSE = "MIT"
PR = "r3"

inherit packagegroup

RDEPENDS:${PN} = " \
    webmin-theme-authentic-theme \
    webmin-module-webmin \
    webmin-module-system-status \
    webmin-module-software \
    webmin-module-logviewer \
    webmin-module-filemin \
    webmin-module-mount \
    webmin-module-net \
    webmin-module-updown \
    webmin-module-time \
    webmin-module-passwd \
    webmin-module-useradmin \
    webmin-module-sshd \
    webmin-module-cron \
"

RRECOMMENDS:${PN} = " \
    webmin-module-init \
    webmin-module-status \
    webmin-module-package-updates \
"
