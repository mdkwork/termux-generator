# Agent Instructions for Termux Generator Build

You are running inside a GitHub Actions CI environment. Your goal is to execute the Termux build successfully.

## Task
Run the command: ./build-termux.sh $BUILD_ARGS

## Error Handling Rules
1. If the build fails due to a network timeout (e.g., curl: (28) Connection timed out, Connection reset by peer, 502 Bad Gateway), simply run the exact same command again. You may retry up to 3 times.
2. If a retry is needed, you may use ./build-termux.sh --dirty $BUILD_ARGS to skip the download and patching steps and resume from the failed build point.
3. If the build fails due to a patch failure or Gradle error (compilation errors, missing dependencies), STOP. Do not attempt to modify the source code. Output the error logs and fail the job.
4. Do NOT attempt to edit any files in termux-apps-main/ or termux-packages-main/ to bypass errors. Just retry network issues and let actual code bugs fail.
