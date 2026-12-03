# Keep signatures deterministic.
#
# Upstream marks do_configure as nostamp, which injects a random UUID taint
# into dependent task hashes and can trigger basehash mismatch errors.
python () {
    d.delVarFlag("do_configure", "nostamp")
}

# deploy artifacts (fastboot.bin etc.) are copied into DEPLOY_DIR_IMAGE which
# lives under TMPDIR.  Exclude do_deploy from sstate so a fresh TMPDIR always
# re-runs the deploy step instead of restoring an empty staging directory.
SSTATE_SKIP_CREATION:task-deploy = "1"
do_deploy[nostamp] = "1"

# A nostamp task gets a new signature on every build, and every task that
# depends on it inherits the change.  do_deploy therefore runs beside the
# packaging tasks, not before them: the packages keep their signature and
# with it the revision the PR service assigns.
deltask deploy
addtask deploy after do_install before do_build

PR:append = ".3"
