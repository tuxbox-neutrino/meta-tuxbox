# Keep signatures deterministic.
#
# Upstream marks do_configure as nostamp, which injects a random UUID taint
# into dependent task hashes and can trigger basehash mismatch errors.
python () {
    d.delVarFlag("do_configure", "nostamp")
}

# Deploy artifacts live under TMPDIR.  Force re-deploy after tmp cleanup
# instead of restoring an empty sstate staging directory.
SSTATE_SKIP_CREATION:task-deploy = "1"
do_deploy[nostamp] = "1"

# A nostamp task gets a new signature on every build, and every task that
# depends on it inherits the change.  do_deploy therefore runs beside the
# packaging tasks, not before them: the packages keep their signature and
# with it the revision the PR service assigns.
deltask deploy
addtask deploy after do_install before do_build

PR:append = ".3"
