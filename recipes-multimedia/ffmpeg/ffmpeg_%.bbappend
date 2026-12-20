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
# 0008 to 0034 take over FFmpeg's later handling of encrypted media, with
# the upstream fixes made to it since. The MP4 demuxer takes keys by key
# ID (decryption_keys) and decrypts the cens, cbc1 and cbcs schemes
# besides cenc; 4.4.8 knows only cenc with a single key. The DASH demuxer
# passes the keys it is given (cenc_decryption_key, cenc_decryption_keys)
# on to its segment demuxers. The HLS demuxer reads the key of SAMPLE-AES
# segments in fragmented MP4 from the key URI of the playlist, as it does
# for AES-128, and passes format options on to its segment demuxers
# (seg_format_options). 0002 is one of these fixes, and two more are part
# of 4.4.8 itself; 0029 adds the libavutil function that 0030 uses.
#
# 0035 to 0040 complete this for HLS. 0035 checks the SAMPLE-AES media
# segments the probe of a playlist opened, not one segment of a list the
# probe may have reloaded: only fragmented MP4 is decrypted, other formats
# are refused. An init section, which SAMPLE-AES leaves clear, is neither
# counted nor refused, and needs no key (0037). 0036 opens the subdemuxer
# when such a reload left the playlist empty. Since 0028 a key that cannot
# be read fails the segment; 0037 lets SAMPLE-AES segments go on with the
# keys the caller passes in seg_format_options. The subdemuxer gets the
# key of the first SAMPLE-AES segment it reads data of, if that key was
# read, also when clear segments come first (0037). 0038 fails the HLS
# header when the options of a subdemuxer cannot be copied, and 0040 fails
# avformat_open_input() when it cannot copy them. 0039 gives the
# subdemuxer that 0006 opens afresh the same options and key; without it,
# keys no longer applied after a seek or a track switch. As in FFmpeg, a
# key that changes during playback is not followed.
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
	file://ffmpeg-4.4.8/0008-avformat-hls-relay-format-options-to-segment-demuxer.patch \
	file://ffmpeg-4.4.8/0009-libavformat-mov-add-support-for-cens-cbc1-and-cbcs-e.patch \
	file://ffmpeg-4.4.8/0010-libavformat-hls-add-support-for-decryption-of-HLS-me.patch \
	file://ffmpeg-4.4.8/0011-avformat-dashdec-accept-and-relay-CENC-decryption-ke.patch \
	file://ffmpeg-4.4.8/0012-avformat-hls-dashdec-Don-t-use-AV_OPT-flags-in-av_di.patch \
	file://ffmpeg-4.4.8/0013-avformat-mov-fix-possible-crash-in-cenc_scheme_decry.patch \
	file://ffmpeg-4.4.8/0014-avformat-mov-fix-frag_index.current-out-of-sync.patch \
	file://ffmpeg-4.4.8/0015-avformat-mov-fix-encryption-index-in-the-case-of-mul.patch \
	file://ffmpeg-4.4.8/0016-avformat-mov-get-the-correct-fragment-stsd_id-when-d.patch \
	file://ffmpeg-4.4.8/0017-avformat-mov-fix-overallocation-when-reading-pssh-sa.patch \
	file://ffmpeg-4.4.8/0018-avformat-mov-Avoid-cloning-encryption-info-if-its-un.patch \
	file://ffmpeg-4.4.8/0019-avformat-mov-Fix-MSAN-issue-with-stsd_id.patch \
	file://ffmpeg-4.4.8/0020-avformat-mov-Check-sample_count-and-auxiliary_info_d.patch \
	file://ffmpeg-4.4.8/0021-avformat-mov-Fix-nullptr-dereference-with-invalid-en.patch \
	file://ffmpeg-4.4.8/0022-avformat-hls-Fix-get-key-file-error.patch \
	file://ffmpeg-4.4.8/0023-avformat-mov-add-support-for-multiple-decryption-key.patch \
	file://ffmpeg-4.4.8/0024-avformat-mov-use-64bit-in-CENC-subsample-bounds-chec.patch \
	file://ffmpeg-4.4.8/0025-avformat-hls-advance-the-init-section-read-pointer.patch \
	file://ffmpeg-4.4.8/0026-avformat-mov-keep-frag_index.current-on-its-fragment.patch \
	file://ffmpeg-4.4.8/0027-avformat-mov-Fix-memory-leak.patch \
	file://ffmpeg-4.4.8/0028-avformat-hls-Return-error-code-when-read-key-file-fa.patch \
	file://ffmpeg-4.4.8/0029-avutil-encryption_info-add-av_encryption_init_info_a.patch \
	file://ffmpeg-4.4.8/0030-avformat-mov-append-pssh-init-info-in-place-instead-.patch \
	file://ffmpeg-4.4.8/0031-avformat-mov-use-a-local-variable-for-the-default-te.patch \
	file://ffmpeg-4.4.8/0032-avformat-mov-fix-tenc-parsing-for-ISO-IEC-23001-7-la.patch \
	file://ffmpeg-4.4.8/0033-avformat-mov-fix-cbcs-decryption-for-whole-and-subsa.patch \
	file://ffmpeg-4.4.8/0034-avformat-hls-keep-the-cached-AES-key-intact-on-a-sho.patch \
	file://ffmpeg-4.4.8/0035-avformat-hls-check-the-SAMPLE-AES-segments-the-heade.patch \
	file://ffmpeg-4.4.8/0036-avformat-hls-open-the-first-subdemuxer-when-the-prob.patch \
	file://ffmpeg-4.4.8/0037-avformat-hls-go-on-with-the-caller-s-keys-when-a-SAM.patch \
	file://ffmpeg-4.4.8/0038-avformat-hls-fail-the-header-when-the-subdemuxer-opt.patch \
	file://ffmpeg-4.4.8/0039-avformat-hls-open-a-restarted-subdemuxer-with-the-he.patch \
	file://ffmpeg-4.4.8/0040-avformat-utils-fail-avformat_open_input-when-its-opt.patch \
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
# .7: with 0008 to 0040.
PR:append = ".7"
