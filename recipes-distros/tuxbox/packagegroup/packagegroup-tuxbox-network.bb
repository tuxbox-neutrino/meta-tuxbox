# Packagegroup: Tuxbox Network
#
# Network services and tools

DESCRIPTION = "Tuxbox-OS network packages"
LICENSE = "MIT"
PR = "r4"

inherit packagegroup

RDEPENDS:${PN} = " \
    busybox-udhcpc \
    ifupdown \
    openssh \
    openssh-sftp-server \
    satipclient \
    samba \
    nfs-utils \
    nfs-utils-client \
    nfs-utils-mount \
    avahi-daemon \
    avahi-utils \
    ethtool \
    iputils-ping \
    iproute2 \
    iptables \
    tcpdump \
"
#    samba \  # Temporarily disabled due to postinst bash syntax issues

RRECOMMENDS:${PN} = " \
    wget \
    curl \
    rsync \
"
