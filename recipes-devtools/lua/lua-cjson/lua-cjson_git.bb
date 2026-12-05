DESCRIPTION = "Fast JSON encoding and parsing module for Lua"
LICENSE = "MIT"
LIC_FILES_CHKSUM = "file://LICENSE;md5=b1fee3afe4f4a4b26c13016123b2d08a"
HOMEPAGE = "https://github.com/openresty/lua-cjson"
DEPENDS += "virtual/lua"
RDEPENDS:${PN} += "virtual/lua"

include ../lua.inc

SRC_URI = "git://github.com/openresty/lua-cjson.git;protocol=https;branch=master"

# tag 2.1.0.20
SRCREV = "5f53e878d0441e1555f53060178c61d161079e06"
PV = "2.1.0.20"

S = "${WORKDIR}/git"

# The module builds with its own Makefile. The Lua headers come from the
# provider in use, and the module goes where that provider looks for C
# modules.
EXTRA_OEMAKE = " \
	CC='${CC}' \
	CFLAGS='${CFLAGS} -DNDEBUG' \
	LDFLAGS='${LDFLAGS}' \
	LUA_INCLUDE_DIR='${TUXBOX_LUA_INCLUDE_DIR}' \
	LUA_CMODULE_DIR='${libdir}/lua/${LUA_VER}' \
"

do_install () {
	oe_runmake install DESTDIR='${D}'
}

FILES:${PN} += "${libdir}/lua/${LUA_VER}/cjson.so"
FILES:${PN}-dbg += "${libdir}/lua/${LUA_VER}/.debug/cjson.so"
