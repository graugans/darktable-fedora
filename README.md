# darktable 5.8 for Fedora

Patches that update the Fedora darktable package to 5.8.0 and add a
`darktable-mcp` subpackage, plus scripts to build and test them on Fedora 44,
45 and Rawhide. The goal is to merge the patches into the
[official Fedora package](https://src.fedoraproject.org/rpms/darktable).

## Build

Open the repository in the devcontainer. It has `SYS_ADMIN`, which mock needs to
set up its build environments.

```sh
./bump.sh prep          # clone the Fedora package into darktable/ and apply patches/
./bump.sh build 44      # or 45, rawhide; RPMs end up in logs/<release>/
```

## Test

```sh
tests/bump_test.sh          # argument handling
tests/prep_guard_test.sh    # local work in darktable/ is not discarded
tests/install_test.sh 44    # upgrade from Fedora's version, then run darktable-mcp
```

`install_test.sh` needs the RPMs from `./bump.sh build` for the same release.

## Change the package

Commit your changes in `darktable/`, then run `./bump.sh export` to write them
back to `patches/`. `patches/BASE` is the Fedora commit the patches apply to.

## New darktable releases

Renovate opens a pull request here when darktable publishes a new release. It
only changes `VERSION` in `bump.sh`. Before merging, update `SHA256` there and
the version and `sources` in the patches, then build and test again.

## License

The scripts are covered by [LICENSE](LICENSE). The patches in `patches/` are
offered to Fedora under the MIT license, Fedora's default for spec files.
