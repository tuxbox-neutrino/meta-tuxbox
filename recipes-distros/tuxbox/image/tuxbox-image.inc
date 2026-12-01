# Tuxbox-OS Image Base Include
#
# Common image configuration for all Tuxbox-OS image variants

require recipes-core/images/core-image-minimal.bb
require recipes-distros/tuxbox/image/tuxbox-image-content.inc

LICENSE = "MIT"

# Optional build-only prebuild for community parity tools.
# Set TUXBOX_PREBUILD_COMMUNITY_PARITY = "1" to build optional recipes for
# feeds without installing them into the image.
TUXBOX_PREBUILD_COMMUNITY_PARITY ?= "0"

# Build-only recipe list for parity tooling (not installed by default).
TUXBOX_COMMUNITY_PARITY_EXTRA_RECIPES = " \
    autofs \
    dvb-apps \
    dvbsnoop \
    evtest \
    f2fs-tools \
    gptfdisk \
    hd-idle \
    iperf3 \
    links \
    mc \
    minicom \
    minidlna \
    minisatip \
    openvpn \
    smartmontools \
    streamripper \
    sysstat \
    udpxy \
    ushare \
    vsftpd \
    xfsprogs \
    xupnpd \
"

# Image features
IMAGE_FEATURES += " \
    package-management \
    ssh-server-openssh \
    allow-empty-password \
    empty-root-password \
"

# The image installs the content list directly unless a recipe hands it
# over to the package tuxbox-image-content.
TUXBOX_IMAGE_INSTALL ?= "${TUXBOX_IMAGE_CONTENT}"
IMAGE_INSTALL:append = " ${TUXBOX_IMAGE_INSTALL}"

# Build optional parity tools for feeds without installing them in the image.
EXTRA_IMAGEDEPENDS += "${@bb.utils.contains('TUXBOX_PREBUILD_COMMUNITY_PARITY', '1', d.getVar('TUXBOX_COMMUNITY_PARITY_EXTRA_RECIPES'), '', d)}"

# Version file generation
inherit tuxbox-version

# Image size calculation
IMAGE_OVERHEAD_FACTOR ?= "1.3"
IMAGE_ROOTFS_SIZE ?= "262144"
IMAGE_ROOTFS_EXTRA_SPACE ?= "10240"

# Image rootfs post-processing
TUXBOX_SSH_PERSISTENT = "${@'0' if bb.utils.contains('IMAGE_FEATURES', 'read-only-rootfs', True, False, d) or bb.utils.contains('IMAGE_FEATURES', 'stateless-rootfs', True, False, d) else '1'}"

ROOTFS_POSTPROCESS_COMMAND += "tuxbox_rootfs_postprocess; tuxbox_fix_ssh_default; "

tuxbox_rootfs_postprocess() {
    # Set default timezone
    if [ -e ${IMAGE_ROOTFS}${sysconfdir}/timezone ]; then
        echo "${DEFAULT_TIMEZONE}" > ${IMAGE_ROOTFS}${sysconfdir}/timezone
    fi
    if [ -e ${IMAGE_ROOTFS}${datadir}/zoneinfo/${DEFAULT_TIMEZONE} ]; then
        ln -snf ${datadir}/zoneinfo/${DEFAULT_TIMEZONE} \
            ${IMAGE_ROOTFS}${sysconfdir}/localtime
    fi
    if [ -d ${IMAGE_ROOTFS}${datadir}/zoneinfo ]; then
        install -d ${IMAGE_ROOTFS}/share
        if [ -L ${IMAGE_ROOTFS}/share/zoneinfo ] || \
           [ ! -e ${IMAGE_ROOTFS}/share/zoneinfo ]; then
            ln -snf /usr/share/zoneinfo ${IMAGE_ROOTFS}/share/zoneinfo
        fi
    fi

    # Create standard directories
    install -d ${IMAGE_ROOTFS}/media
    install -d ${IMAGE_ROOTFS}/media/usb
    install -d ${IMAGE_ROOTFS}/media/hdd
    install -d ${IMAGE_ROOTFS}/mnt
    install -d ${IMAGE_ROOTFS}/mnt/nfs

    # Set permissions
    chmod 755 ${IMAGE_ROOTFS}/media
    chmod 755 ${IMAGE_ROOTFS}/mnt
}

tuxbox_fix_ssh_default() {
    if [ "${TUXBOX_SSH_PERSISTENT}" = "1" ]; then
        install -d ${IMAGE_ROOTFS}${sysconfdir}/default
        cat > ${IMAGE_ROOTFS}${sysconfdir}/default/ssh <<'EOF'
SYSCONFDIR=${SYSCONFDIR:-/etc/ssh}
SSHD_OPTS=
EOF
    fi
}

# Image type
IMAGE_FSTYPES += "tar.bz2"

# Optionally create ext4 image for eMMC devices
IMAGE_FSTYPES += "${@bb.utils.contains('MACHINE_FEATURES', 'emmc', 'ext4', '', d)}"

do_package_index[nostamp] = "1"
do_package_index[depends] += "${PACKAGEINDEXDEPS}"

python do_package_index() {
    from oe.rootfs import generate_index_files
    generate_index_files(d)
}
addtask do_package_index after do_rootfs before do_image_complete
