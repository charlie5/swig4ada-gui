# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A GUI to assist users to create and maintain swig4ada interface (`.i`) files.

**There is no source code yet** (as of 2026-12-11): no project file, no tests, and no GUI toolkit chosen. `.gitignore` anticipates Ada (`*.o`, `*.ali`). When the first code lands, replace this paragraph with the build, run and single test commands, and the architecture.

## swig4ada, the tool this is a front end for

swig4ada is a fork of SWIG 4.5.1 whose `-ada` module generates Ada bindings to C/C++ libraries. Its repository is the sibling folder `../swig4ada`, which has its own `CLAUDE.md`. Changes to the generator belong there, not here.

```sh
swig4ada -ada [-c++] [-I<dir>] [-outdir <dir>] [-namespace <package>] [-no-check-layout] [-debug-log] foo.i
```

- Use `swig4ada` (installed in `/usr/local/bin`). `/usr/bin/swig` is upstream SWIG, which has no `-ada`.
- Its library is compiled in as `/usr/local/share/swig/4.5.1`; the environment variable `SWIG_LIB` overrides it.
- A run writes `foo_wrap.c` (`.cxx` with `-c++`) and a family of `.ads` specs. Without `-outdir <dir>` and `-o <dir>/foo_wrap.cxx` it writes beside its input, so give both when generating from an interface file in another repository.
- What cannot be bound is left out with a warning, not an error. The warnings of the Ada module are 861 (declaration not bound), 862 (layout may not match), 863 (value could not be worked out) and 864 (construct bound in part). An interface file turns one off with `%warnfilter`, the command line with `-w<number>`.

## Where to read about interface files

| For | Read |
|---|---|
| How each C/C++ construct is bound, the options and the warnings | `../swig4ada/Doc/Manual/Ada.html` |
| SWIG directives in general (`%module`, `%include`, `%import`, `%rename`, `%ignore`, `%template`, ...) | the other chapters of `../swig4ada/Doc/Manual/` |
| The library files which an interface file may `%include` (`std_string.i`, `std_vector.i`, `carrays.i`, ...) | `../swig4ada/Lib/ada/` |
| Small interface files, each with a working tester | `../swig4ada/Examples/ada/<name>/` |
| Interface files for real libraries (gmp, xcb, opencv, tensorflow, ...) | `/eden/forge/component/cBound/tier-*/<library>/generate/*.i` |

## Ada style

Hand written Ada in the sibling projects follows the lace house style: `/eden/forge/applet/tool/ada_formatting_guide/guide/` for layout, `/eden/forge/applet/tool/ada_style_guide/guide/` for the rules of style. Never run `gnatpp` or any other formatter on it, as that destroys the manual column alignment.
