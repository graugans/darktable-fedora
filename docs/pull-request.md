# Update to 5.8.0 and add darktable-mcp subpackage

This updates darktable to 5.8.0 ([release notes](https://github.com/darktable-org/darktable/releases/tag/release-5.8.0)) in two commits.

**1. Update to 5.8.0**

- New build dependencies: `opencv-devel` for HDR bracket alignment, `wayland-client` and `wayland-scanner` for color-managed display on Wayland.
- Both Lua 5.5 patches still apply and are unchanged.

**2. Add darktable-mcp subpackage**

- darktable 5.8 builds an MCP server by default. It gives AI agents access to the raw processing engine over stdio.
- It is a separate package, so only users who want it install it. The main package does not require, recommend or suggest it.
- It links to the private `libdarktable.so`, so it requires the exact version and release of `darktable`.
- If you would rather not ship it, drop this commit. The first one sets `-DUSE_MCP=OFF`.

**Before merging:** I cannot upload to the lookaside cache. Please run `fedpkg new-sources` with the upstream tarball. Its SHA512 is already in `sources`.

**Testing**

With both commits applied, on Fedora 44, 45 and Rawhide (x86_64, mock):

- The build succeeds, with OpenCV, Wayland and the system ONNX Runtime enabled.
- Upgrading the main package from 5.6.2 works and does not install `darktable-mcp`.
- A clean install of all packages works.
- `darktable-mcp` completes an MCP handshake, lists the processing modules, and refuses a write in `--read-only` mode.

Not tested: the GUI, other architectures, and a build of the first commit alone.

New rpmlint warnings:

- `darktable-mcp` has no man page, because upstream does not provide one.
- Four more OpenCL kernel headers are flagged as devel files, like the existing ones. darktable needs them at runtime.

**AI disclosure:** The changes and this description were written with Claude Opus 5.6. Both commits carry an `Assisted-by` trailer.
