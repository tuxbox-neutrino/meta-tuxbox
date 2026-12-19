DESCRIPTION = "Tuxbox image feed configuration"
# derived from poky-feed-config
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COREBASE}/meta/COPYING.MIT;md5=3da9cfbcb788c80a0384361b4de20420"
PR = "r6"
PACKAGE_ARCH = "${MACHINE_ARCH}"
INHIBIT_DEFAULT_DEPS = "1"

DEPENDS = "opkg"

inherit tuxbox-image-update

IPK_FEED_SERVER ?= ""
FEED_DEPLOYDIR_BASE_URI ?= ""

# The architecture directories of the feed, one opkg source each: the
# architecture independent packages, the ones for the CPU tuning and the
# ones built for this machine.
TUXBOX_FEED_ARCHS ?= "all ${TUNE_PKGARCH} ${MACHINE_ARCH}"

do_compile () {
	# Create a new directory with the path ${S}/${sysconfdir}/opkg/, if not exists.
	mkdir -p ${S}/${sysconfdir}/opkg/

	# Set variable basefeedconf to the path ${S}/${sysconfdir}/opkg/base-feeds.conf.
	basefeedconf=${S}/${sysconfdir}/opkg/base-feeds.conf

	# Remove the file at path $basefeedconf if it exists, and then create an empty file at the same path.
	: > "$basefeedconf"

	feed_uri="${IPK_FEED_SERVER}"
	if [ -z "$feed_uri" ] && [ -n "${FEED_DEPLOYDIR_BASE_URI}" ]; then
		feed_uri="${FEED_DEPLOYDIR_BASE_URI}"
	fi

	# If IPK_FEED_SERVER or FEED_DEPLOYDIR_BASE_URI is set, append a few lines of
	# comments to $basefeedconf. Otherwise add a hint on how to configure feeds.
	if [ -n "$feed_uri" ]; then
		echo "# URI prefix '${feed_uri}'" >> $basefeedconf
		echo "# is set by IPK_FEED_SERVER or FEED_DEPLOYDIR_BASE_URI." >> $basefeedconf
		echo "# One source per architecture directory of the feed." >> $basefeedconf
	else
		echo "# set the IPK_FEED_SERVER or FEED_DEPLOYDIR_BASE_URI variable during build to" >> $basefeedconf
		echo "# configure real feeds here." >> $basefeedconf
	fi
	echo "#" >> "$basefeedconf"

	# For each architecture directory of the feed, append a line with the
	# format src/gz FNAME URI.
	seen=""
	for arch in ${TUXBOX_FEED_ARCHS}; do
# 		if [[ $arch == "any" || $arch == "noarch" ]]; then
# 			continue
# 		fi
		# opkg refuses a source name that is declared twice.
		case " $seen " in
			*" $arch "*) continue ;;
		esac
		seen="$seen $arch"
		FNAME="$arch"
		if [ -n "$feed_uri" ]; then
			URI="${feed_uri}/$arch"
			printf "src/gz\t$FNAME\t$URI\n" >> "$basefeedconf"
		fi
	done

	# Set the variable H to the current hostname, and set BUILD_DIR to the base name of the directory ${TOPDIR}.
	# Use the sed command to replace instances of @hostname@ and @build-dirname@ in the file at path $basefeedconf with the values of H and BUILD_DIR, respectively. 
	# NOTE: If the user has provided a custom URL or IP address using
	# IPK_FEED_SERVER or FEED_DEPLOYDIR_BASE_URI, the placeholders have no effect.
	H=$(hostname)
	BUILD_DIR=$(basename ${TOPDIR})
	sed -i -e "s|@hostname@|${H}|g" "$basefeedconf"
	sed -i -e "s|@build-dirname@|${BUILD_DIR}|g" "$basefeedconf"
}

# The Flash-Manager reads its update address from here before
# /etc/image-version: a package update replaces this file, the image's own
# file only changes with a new image. Not a conffile, so an update always
# brings the address of the current release line.
python tuxbox_write_image_update_conf () {
    import os

    url, manifest, key = tuxbox_image_update_fields(d)
    path = os.path.join(d.getVar("S"), d.getVar("sysconfdir").lstrip("/"),
                        "tuxbox", "image-update.conf")
    bb.utils.mkdirhier(os.path.dirname(path))
    lines = [
        "# Online flash update address, from the package %s." % d.getVar("PN"),
        "# Read before /etc/image-version; replaced by package updates.",
    ]
    if url:
        lines.append("image_update_url=%s" % url)
        lines.append("image_manifest_file=%s" % manifest)
        if not tuxbox_is_placeholder_service_key(key):
            lines.append("image_service_key=%s" % key)
    else:
        lines.append("# This build configures no update address.")
    with open(path, "w") as conf:
        conf.write("\n".join(lines) + "\n")
}
do_compile[postfuncs] += "tuxbox_write_image_update_conf"
do_compile[vardeps] += "TUXBOX_IMAGE_DIR TUXBOX_IMAGE_CHANNEL \
    TUXBOX_IMAGE_UPDATE_BASE_URL TUXBOX_IMAGE_UPDATE_URL \
    TUXBOX_IMAGE_MANIFEST_FILE TUXBOX_IMAGE_UPDATE_MANIFEST_FILE \
    TUXBOX_SERVICE_KEY"

do_install () {
	install -d ${D}${sysconfdir}/opkg
	install -m 0644  ${S}/${sysconfdir}/opkg/* ${D}${sysconfdir}/opkg/
	install -d ${D}${sysconfdir}/tuxbox
	install -m 0644 ${S}/${sysconfdir}/tuxbox/image-update.conf ${D}${sysconfdir}/tuxbox/
}

FILES:${PN} = "${sysconfdir}/opkg/ ${sysconfdir}/tuxbox/image-update.conf"

CONFFILES:${PN} += "${sysconfdir}/opkg/base-feeds.conf"
