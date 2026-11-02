# QuickShell package for Session Stack

This package builds unmodified upstream QuickShell 0.3.2 with the official Arch
recipe's CMake options. That release supports Qt 6.12 and Hyprland's workspace
address format. It includes the session-lock output teardown repair from
upstream commit `897fcda`, so no separate patch is needed.

The package provides this versioned capability:

```text
quickshell-session-lock-output-teardown=1
```

Session Stack checks this capability and the executable's Qt compatibility before
selecting QuickShell as the primary lock. The included policy permits this package.
Without the capability, or if compatibility fails or times out, the launcher
selects Hyprlock instead. Run `./session-stack check`
from the project directory to see which backend it selects.

QuickShell uses private Qt APIs and must be rebuilt against every Qt release.
This private package has no automatic rebuild mechanism. Rebuild it after Qt
updates before relying on the next lock or greeter launch. Arch's stock
`quickshell` receives distribution rebuilds but does not provide the capability
required by this launcher.

From the project directory, build and inspect the package. Use a clean Arch
build environment when possible.

```sh
cd packaging/quickshell-session-stack
makepkg --cleanbuild --syncdeps
pacman -Qip quickshell-session-stack-*.pkg.tar.zst
pacman -Qlp quickshell-session-stack-*.pkg.tar.zst
```

Install the inspected package with `sudo pacman -U` followed by its file path.

Before enabling automatic locking, complete the
[attended lock and recovery checks](../../docs/lockscreen.md#before-enabling-automatic-locking),
including display sleep, suspend/resume and monitor reconnection with TTY
recovery available.
