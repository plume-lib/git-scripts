.PHONY: all clean test test-scripts

test: test-scripts
	${MAKE} -C git-clone-related-test test
	${MAKE} -C resolve-adjacent-conflicts-test
	${MAKE} -C resolve-import-conflicts-test

test-scripts:
	./git-find-fork-test/test-git-find-fork.sh
	./merge-keep-both-additions-test/test-merge-keep-both-additions.sh
	./pr-number-test/test-pr-number.sh

clean:
	${MAKE} -C git-clone-related-test clean
	${MAKE} -C resolve-adjacent-conflicts-test clean
	${MAKE} -C resolve-import-conflicts-test clean
