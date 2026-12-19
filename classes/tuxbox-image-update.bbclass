# Update address of the Flash-Manager's online flash: where a box finds the
# update manifest, under which name, and the service key it sends.
#
# /etc/image-version (tuxbox-version.bbclass) and the package-owned
# /etc/tuxbox/image-update.conf (tuxbox-feed-config) both take their values
# from tuxbox_image_update_fields().

TUXBOX_IMAGE_DIR ?= "${@d.getVar('IMAGEDIR') or d.getVar('MACHINE') or ''}"
TUXBOX_IMAGE_CHANNEL ?= "${DISTRO_TYPE}"
TUXBOX_IMAGE_UPDATE_BASE_URL ?= "${@d.getVar('IMAGE_LOCATION_URL') or d.getVar('DISTRO_FEED_URI') or ''}"
TUXBOX_IMAGE_UPDATE_URL ?= ""
# Name of the manifest the build writes into its deploy directory.
TUXBOX_IMAGE_MANIFEST_FILE ?= "manifest.json"
# Name a box asks its update address for. A server that keeps the manifests
# of several machines side by side, such as a release page, serves them
# under another name, e.g. "manifest-${MACHINE}.json".
TUXBOX_IMAGE_UPDATE_MANIFEST_FILE ?= "${TUXBOX_IMAGE_MANIFEST_FILE}"

def tuxbox_image_update_fields(d):
    """(update URL, manifest name, service key) as /etc/image-version has them.

    Without TUXBOX_IMAGE_UPDATE_URL the URL is
    <TUXBOX_IMAGE_UPDATE_BASE_URL>/<channel>/<TUXBOX_IMAGE_DIR>, and empty
    without a base. A manifest name with a path in it falls back to
    manifest.json. The key is TUXBOX_SERVICE_KEY as it is, placeholder
    included.
    """
    def _safe(value, default=""):
        if value is None:
            return default
        value = str(value).strip()
        return value if value else default

    machine = _safe(d.getVar("MACHINE"))
    image_dir = _safe(d.getVar("TUXBOX_IMAGE_DIR"), machine)
    channel = _safe(d.getVar("TUXBOX_IMAGE_CHANNEL"), "nightly")
    if channel not in ("release", "beta", "nightly"):
        channel = "nightly"

    url = _safe(d.getVar("TUXBOX_IMAGE_UPDATE_URL"))
    base_url = _safe(d.getVar("TUXBOX_IMAGE_UPDATE_BASE_URL"))
    if not url and base_url:
        url = "%s/%s/%s" % (base_url.rstrip("/"), channel.strip("/"), image_dir.strip("/"))

    manifest = _safe(d.getVar("TUXBOX_IMAGE_UPDATE_MANIFEST_FILE"),
                     _safe(d.getVar("TUXBOX_IMAGE_MANIFEST_FILE"), "manifest.json"))
    if "/" in manifest or ".." in manifest:
        bb.warn("tuxbox-image-update: invalid TUXBOX_IMAGE_UPDATE_MANIFEST_FILE '%s', using manifest.json" % manifest)
        manifest = "manifest.json"

    return url, manifest, _safe(d.getVar("TUXBOX_SERVICE_KEY"))

def tuxbox_is_placeholder_service_key(key):
    """True for an empty key and for X-only keys of 8 or more characters,
    the values that never authenticate (same rule as Neutrino)."""
    key = (key or "").strip()
    return not key or (len(key) >= 8 and set(key.lower()) == set("x"))
