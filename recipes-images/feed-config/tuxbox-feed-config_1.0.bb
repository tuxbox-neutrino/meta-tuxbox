DESCRIPTION = "Tuxbox image feed configuration"
# derived from poky-feed-config
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://${COREBASE}/meta/COPYING.MIT;md5=3da9cfbcb788c80a0384361b4de20420"
PR = "r5"
PACKAGE_ARCH = "${MACHINE_ARCH}"
INHIBIT_DEFAULT_DEPS = "1"

DEPENDS = "opkg"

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

do_install () {
	install -d ${D}${sysconfdir}/opkg
	install -m 0644  ${S}/${sysconfdir}/opkg/* ${D}${sysconfdir}/opkg/
}

FILES:${PN} = "${sysconfdir}/opkg/"

CONFFILES:${PN} += "${sysconfdir}/opkg/base-feeds.conf"
