# This Makefile is independent of CPython's main build.
TESTS = config-sub-apple.test configure-header-policy.test \
        arm64e-configure.test optional-probes.test \
        freeze-module-stable.test configure-macros.test makesetup-wiring.test \
        build-metadata-stable.test
check_SCRIPTS = $(TESTS)
TEST_LOG_COMPILER = $(SHELL)
AM_TESTS_ENVIRONMENT = \
  CPYTHON_SOURCE_ROOT='$(abs_srcdir)/../../..'; export CPYTHON_SOURCE_ROOT; \
  AUTOCONF='$(AUTOCONF)'; export AUTOCONF;

$(check_SCRIPTS): $(srcdir)/run-test.sh
	$(AM_V_GEN)cp "$(srcdir)/run-test.sh" "$@"

CLEANFILES = $(check_SCRIPTS)
EXTRA_DIST = run-test.sh README.md
