# Licence packages (LICENSE_CREATE_PACKAGE) that leave ${D} alone.
#
# license.bbclass copies the licence texts of a recipe into ${D} at the start
# of do_package and packages them as ${PN}-lic. do_populate_sysroot copies
# ${D}${datadir} independently of do_package, so whether the texts reach the
# sysroot depends on which of the two tasks runs first. And when the switch is
# turned off later, do_package can run again on the same ${D}: it still finds
# the texts there, but no package takes them.
#
# With the switch on, this class runs perform_packagecopy with the switch off
# and copies the texts into ${PKGD} from a directory of its own. With the
# switch off it adds nothing that a task runs or depends on.

TUXBOX_LICENCE_TEXTS = "${WORKDIR}/licence-texts"

python __anonymous () {
    if d.getVar('CLASSOVERRIDE') != 'class-target':
        return
    if not oe.data.typed_value('LICENSE_CREATE_PACKAGE', d):
        return
    funcs = (d.getVar('PACKAGEBUILDPKGD') or '').split()
    if 'perform_packagecopy' not in funcs:
        return
    # The replacement takes the place of perform_packagecopy: the list runs
    # PACKAGE_PREPROCESS_FUNCS right after it, and this prepend comes first
    # there, before what recipes put there while they are parsed. As
    # operations: a new value would drop the :append, :prepend and :remove
    # operations that others have on the two lists.
    d.setVar('PACKAGEBUILDPKGD:remove', 'perform_packagecopy')
    d.setVar('PACKAGE_PREPROCESS_FUNCS:prepend', 'tuxbox_licence_packagecopy ')
    expected = ['tuxbox_licence_packagecopy' if f == 'perform_packagecopy' else f
                for f in funcs]
    if (d.getVar('PACKAGEBUILDPKGD') or '').split() != expected:
        bb.fatal('PACKAGEBUILDPKGD does not run PACKAGE_PREPROCESS_FUNCS right '
                 'after perform_packagecopy, so tuxbox-licence-packages cannot '
                 'take its place')
}

python tuxbox_licence_packagecopy () {
    import subprocess

    localdata = bb.data.createCopy(d)
    localdata.setVar('LICENSE_CREATE_PACKAGE', '0')
    bb.build.exec_func('perform_packagecopy', localdata)

    # Same layout as in license.bbclass. LICENSE_FILES_DIRECTORY starts with
    # '/', so os.path.join() cannot put it below a directory.
    licdir = os.path.join(d.getVar('LICENSE_FILES_DIRECTORY'), d.getVar('PN'))
    texts = d.getVar('TUXBOX_LICENCE_TEXTS') + licdir
    copy_license_files(find_license_files(d), texts)

    # copy_license_files() hardlinks where it can; the copy gives ${PKGD}
    # files of its own, as the copy from ${D} does. The tar pipe is the one of
    # oe.path.copytree() plus --no-overwrite-dir: a directory for the texts
    # that ${PKGD} has already keeps its owner and mode, as
    # copy_license_files() leaves them in ${D}.
    dest = d.getVar('PKGD') + licdir
    bb.utils.mkdirhier(dest)
    cmd = ("tar --xattrs --xattrs-include='*' -cf - -S -C %s -p . | "
           "tar --xattrs --xattrs-include='*' --no-overwrite-dir -xf - -C %s"
           % (texts, dest))
    subprocess.check_output(cmd, shell=True, stderr=subprocess.STDOUT)
    add_package_and_files(d)
}
tuxbox_licence_packagecopy[cleandirs] = "${TUXBOX_LICENCE_TEXTS}"
