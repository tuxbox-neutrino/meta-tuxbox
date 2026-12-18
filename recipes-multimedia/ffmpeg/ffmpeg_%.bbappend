# Neutrino's pic2m2v (libstb-hal) converts the boot/standby icons to .m2v
# (MPEG-2 elementary video). The oe-alliance ffmpeg config does
# "--disable-encoders" and re-enables only the mpeg1video encoder; mpeg2video
# is enabled there as a *muxer* only, not as an *encoder*. As a result pic2m2v
# fails with "Default encoder for format mpeg2video (codec mpeg2video) is
# probably disabled" and the animations are never generated. Re-enable the
# mpeg2video encoder. EXTRA_FFCONF is the oe-alliance variable consumed by
# EXTRA_OECONF; ":append" applies regardless of bbappend parse order.
EXTRA_FFCONF:append = " --enable-encoder=mpeg2video"

# FFmpeg 4.4.8 instead of the release/4.4 snapshot oe-alliance pins
# (n4.4.1-49-g3e539d11e4): the same branch with 960 more commits; 635 of
# them carry a Fixes: line, 375 refer to reports from OSS-Fuzz. The distro
# override wins over the plain assignments in oe-alliance's
# ffmpeg_4.%.bbappend whatever the parse order.
PV:tuxbox = "4.4.8"
SRCREV:tuxbox = "209fceb8783e7996d04f35503d62fae0c42f2575"

# COPYING.LGPLv2.1 lost its form feeds in 4.4.8 (upstream 778999474f, linter
# fixes); the license text is unchanged.
LIC_FILES_CHKSUM:tuxbox = "file://COPYING.GPLv2;md5=b234ee4d69f5fce4486a80fdaf4a4263 \
                           file://COPYING.GPLv3;md5=d32239bcb673463ab874e80d47fae504 \
                           file://COPYING.LGPLv2.1;md5=eed22b3456132611e3d4aa7a7ec64dac \
                           file://COPYING.LGPLv3;md5=e6a600fd5e1d9cbde2d983680233ad02"

FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

# 0001 replaces oe-alliance's key-URI patch, which no longer applies to the
# 4.4.8 context, and fails cleanly when the rewritten URI cannot be
# allocated. 0002 rejects a tenc box with an IV size other than 0, 8 or 16
# before it is stored (heap overflow when such a file is played, no key
# needed). 0003 keeps the HLS demuxer from reading a connection kept from
# the previous segment after the next segment failed to open (crash on HLS
# streams with SAMPLE-AES in MPEG-TS after a clear first segment). 4.4.8
# checks that an HLS segment's extension fits the detected format: 0004 lets
# the E-AC-3 demuxer claim .ec3 (packed E-AC-3 audio), 0005 lets the MP4
# demuxer claim .m4v (fMP4 segments), both refused without it. 0006 opens
# the subdemuxer of an fMP4 playlist (EXT-X-MAP) afresh, with the init
# section in front, when its byte stream starts again at a later segment:
# after a seek, or when an audio rendition is selected again. The MP4
# demuxer cannot follow such a jump; playback ended after a seek, and a
# selected audio track stayed silent. 0007 lets a playlist that is needed
# again, such as an audio rendition selected again, go on at the segment at
# the current position; before, it read the segment it had requested before
# it stopped in its place, and the sound started up to a segment late.
#
# oe-alliance's 0008 lets the HLS demuxer check only for the first packet
# whether a rendition became wanted. A rendition that was not wanted then,
# such as an audio track the player switches to during playback, gets no
# further segment after the probe at the start, and the switched track
# stays silent; one that is no longer wanted is still dropped at its next
# segment. Without 0008 the demuxer starts receiving a newly wanted
# rendition at the next packet and catches up to the current position, as
# in upstream FFmpeg.
SRC_URI:remove:tuxbox = " \
	file://0004-hls-replace-key-uri.patch \
	file://0008-recheck-discard-flags.patch \
"
SRC_URI:append:tuxbox = " \
	file://ffmpeg-4.4.8/0001-hls-allow-replacing-part-of-the-AES-key-URI.patch \
	file://ffmpeg-4.4.8/0002-avformat-mov-validate-the-per-sample-IV-size-before-.patch \
	file://ffmpeg-4.4.8/0003-avformat-hls-reset-input_read_done-only-after-a-segm.patch \
	file://ffmpeg-4.4.8/0004-avformat-allow-.ec3-as-extension-for-raw-E-AC-3-stre.patch \
	file://ffmpeg-4.4.8/0005-avformat-mov-add-m4v-to-allowed-extensions.patch \
	file://ffmpeg-4.4.8/0006-avformat-hls-restart-the-fMP4-subdemuxer-when-its-st.patch \
	file://ffmpeg-4.4.8/0007-avformat-hls-start-a-playlist-that-is-needed-again-a.patch \
"

# .2: libbluray moved its soname from .so.3 to .so.4. libavformat58 is the
# only consumer in our images, and it was rebuilt against the new soname
# without a version change - so opkg saw "same version, already installed",
# kept the stale file and left every box with a Neutrino that cannot start
# after the next reboot. Bumping PR is what actually ships the rebuilt
# libraries. Do the same whenever a dependency changes its soname.
# .3: FFmpeg 4.4.8 with the patches above.
# .4: without oe-alliance's 0008.
# .5: with 0006.
# .6: with 0007.
PR:append = ".6"
