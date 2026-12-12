# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## What this is

A GUI to assist users to create and maintain swig4ada interface (`.i`) files.

It is written in Ada 2022 with GtkAda (decided 2026-12-11). So far it is one window: an editor for the interface file, which colours its syntax, has a menu of directives to insert and a bar to find and replace, a button which runs `swig4ada` on it and one which then compiles the binding it wrote and links it with the library, a pane for the messages, which may show the warnings alone and whose menu offers fixes for them, a view beside the editor of the header (or other file) which a message is about or a line includes, and a button which drafts an interface file from the headers of a library.

## Build / run

```sh
cd applet/launcher
gprbuild -P launcher.gpr                              # -XLace_Build_Mode=debug (the default), fast, profile or small
./launcher [foo.i]
```

## Test

```sh
cd applet/test/suite
gprbuild -P swig4ada_gui_testsuite.gpr
./launch_swig4ada_gui_testsuite                       # The exit status is not zero when a test fails.
./launch_swig4ada_gui_testsuite "History Tests"       # One group, by the name which its 'initialize' sets.
```

The suite uses Ahven and covers the packages which do not use Gtk, so it needs no display. A test package is `swig4ada_GUI_Tests.<package tested>`, and is added to the suite in `launch_swig4ada_gui_testsuite.adb`. The tests never run the real `swig4ada` (a script stands in for it) nor touch the user's remembered options: keep it so. The `Compiler` tests do run the real gcc and gprbuild, on a binding written by hand. The window has no automated tests (see 'GtkAda' below for driving it by hand).

## Layout

- `library/swig4ada_gui.gpr` is the GUI proper, with its sources in `library/source`.
- `applet/launcher/launcher.gpr` is the executable, a thin main over the library.
- `library/swig4ada_gui_shared.gpr` is abstract and holds the build modes and all compiler, binder and linker options; the other projects rename its packages. Change an option there, not in a project. Each mode keeps its objects in its own `build/<mode>`.
- `swig4ada_GUI.main_Window` holds the window's widgets and the file being edited as state of its body, as the author's `realm_editor` does; the launcher opens it and runs the Gtk main loop. The other packages (`Compiler`, how to compile and link a binding which `swig4ada` wrote, and its errors; `Declaration`, the types and functions which a header declares, and the types which they use; `Directive`, those of the insert menu; `Draft`, a first interface file from headers; `Filenames`, names of files and lists of them; `Fix`, what may be added to an interface file to deal with a message; `Generator`, the `swig4ada` process, or a compiler's; `Header`, what a C or C++ header includes and uses; `History`, the edits for undo and redo; `Message`, the `file:line` which a message begins with (and a compiler's column), and the lines which only tell of progress; `Module`, what an existing interface file binds and the options it needs, and where a file which one includes is found; `saved_Options`; `Search`, the matches of the find bar; `Syntax`, the parts of an interface file which the editor colours; `Template`, the instance of a template which a type is; `text_File`) do not use Gtk: keep it so.
- Undo is the GUI's own, as GTK 3 has none: the handlers of the text buffer's `insert-text` and `delete-range` add each edit to `the_History`, by character offset. Code which changes `the_Text` in a way the user is not to undo must set `Recording` to False meanwhile and then clear the history, or the offsets recorded before no longer fit the text.
- `Draft` follows the includes of the chosen headers, as SWIG does not, and puts in those of the same library. It only looks the headers over (`Header`), so its rules are rules of thumb, each with its reason in a comment and a test. A header is given by `%import` only when it was not chosen and defines no structure: `swig4ada` writes the record of a structure with no members when its header is imported without a module, and any record which holds one by value is then of the wrong size. After changing a rule, try it on real libraries (zlib, expat, png, curl, json, leveldb, FLAC++, libxml2): generate, compile the wrapper file and compile the specs.
- A draft may also import modules, chosen as interface files in the header chooser. The headers which a module binds are left out. Its `%import` must come ahead of the library files (`%include <std_string.i>`), or `swig4ada` loses the layout of the module's classes, and the draft must have another name than the module. The options remembered for the module are used to read it, and those which matter to its reading (`-I`, `-D`, `-namespace`) are given to the draft too.
- `Fix` reads the messages of `swig4ada` by their wording, so a change of wording there (`../swig4ada/Source/Modules/ada/*.adb`) can silently end a fix. It reads those of the linker which Compile runs too. Each rule has its reason in a comment and a test:
  - A type which is not known is declared ahead of the headers, in the header's own words, with the types which it uses. It is not offered when that could be wrong: an enumeration, a typedef which uses a macro or which differs by condition, or a type which an imported module has (to declare it again hides the module's).
  - A function of a class is silenced by `%warnfilter`, not left out by `%ignore`, so that it is bound once what it lacks is made. Also, `swig4ada` before 2026-12-12 took a class which ignores an override of a pure virtual function for abstract, and the message does not always tell that it is virtual.
  - A warning 863 is of a value which is not known, not of a type, though it says "not known". The underlying type of an enumeration which is not known (warning 862) is declared as any other type is.
  - An instance of a template is given a name by `%template`, with the library file which it needs. What decides where the line goes, and whether it is offered:
    - It follows the header which declares the last of its types, but comes ahead of the header of a class which is derived from it.
    - A container of the standard library is not offered when its element is only declared, or can not be copied: `%template` makes every function of the container, and the wrapper then does not compile. A template of the library's own is offered in any case, as it may hold but a pointer to its element, so this fault can still come of one (`TagLib::List<TagLib::VariantMap>`, whose `sort` needs an `operator<`).
    - A type whose name has no namespace in a header can have one which a macro begins (xerces). It is learnt from the messages, and to leave it out of the line is an error to SWIG.
    - A library's own string type whose allocator may be that of `std::string` (jsoncpp) is declared as a typedef of `std::string`.
  - A function or variable which the libraries do not have (the linker's "undefined reference") is left out by `%ignore`, even of a class, as to silence it leaves the binding unable to link. The name is the linker's, demangled, less its parameters, qualifiers and ABI tags, and less the type which an instance of a template returns. So every overload of it goes: a signature from the linker does not always match SWIG's (it spells `std::string` as `std::__cxx11::basic_string<...>`). A symbol which the compiler makes for a class (`vtable for`, `typeinfo for`) and one of the wrapper (`Ada_`, `ada_`, which only a fault of `swig4ada` leaves out) are offered nothing.
  - After changing a rule, try it on real libraries as for `Draft`: apply the fixes, generate again, and check that no subprogram is lost and that the wrapper and the specs still compile (libxml2, mpfr and festival gain the most; jsoncpp has the virtual functions, and libxslt with a libxml2 module the imported types; for the templates jsoncpp, pugixml, tesseract, xerces, qpdf and exiv2). The author changes `swig4ada` meanwhile, so compare runs of one copy of it: the binary, its library (`SWIG_LIB`) and the `swig*.ads` of its root folder.
- The insert menu (`Directive`, on the tool bar, Ctrl+I, in the editor's own menu, and, of those which take a name, in the source's) offers the directives which `../swig4ada/Doc/Manual/Ada.html` documents and the files of `../swig4ada/Lib/ada`, each with its explanation as a tooltip and in the status. One goes on a line of its own at the cursor, or where the menu was asked for, with the name which is there or is selected. The tests check what each puts in and selects, not that `swig4ada` takes it: after changing the list, put every item into an interface file and generate.
- The editor's colours are tags of the text, put on the spans which `Syntax` finds. After a change the whole text is coloured again at an idle priority above that at which Gtk draws, so no change is seen uncoloured and an undo of many edits colours once. Tags are not edits, so neither the history nor the modified flag sees them. The code of a `%{ ... %}` block is read as SWIG reads it, up to the first `%}`, even within a comment or a string. The colours follow the theme: a lighter set where its text is light.
- The find bar (Ctrl+F; F3 and Shift+F3 wherever the focus is, by the window's own key handler; Escape closes it) searches as the user types, from a place of its own: the match it is at, or what the user selected or moved to in the editor (`found_First`, `found_Last`). It never reads the selection to search on, and does not select a match while it is shown. Gtk's text buffer and an entry take X's primary selection from each other, and each drops its own selection when it loses it. So to select a match in the editor would leave the find entry's text unselected, so that typing would add to it, and the entry, as it takes the focus, drops the editor's selection to the cursor. The match it is at is marked by a stronger colour than the others, and is selected as the bar is closed. Only the `insert` and `selection_bound` marks tell of the user's moves: Gtk sets marks of its own, as when it scrolls. `Search` counts places in characters, as Gtk does, so a letter of UTF-8 or a byte-order mark does not shift them. "Replace all" is one user action, so one undo. Marking every match of one letter in a file of 19,000 lines (49,000 matches) takes about 0.15 s, on each key and each edit while the bar is shown.
- A click on a message about another file than the interface file (a header, the wrapper, a spec) shows that file beside the editor, read only, at the line, which is marked; while it is shown, F8 takes it to each warning in turn. The editor's own menu shows the file which its line includes (`%include`, `%import`, `#include`), found as `swig4ada` finds it (`Module.included_File`): beside the interface file, in the `-I` folders, in its library (`swig4ada -swiglib`, asked once), and then in the system's folders, which it does not look in. The source shares the editor's tag table, so it is coloured alike, but for an Ada file, whose comments and attributes `Syntax` would take for C. It is scrolled to the line once idle: until Gtk has laid out the whole text it does not know its height, and the scroll stops near the top. That takes 0.3 s for a header of 14,500 lines (sqlite3.h), 4.7 s for one of 259,000 (simdjson.h). The source's own menu offers the directives which take a name, for the name under the pointer, to go into the interface file at the editor's cursor. A name which the declaration on that line declares is given its scopes (`Declaration.qualified`, by `Uses`: `scale` of class `Circle` in namespace `geo` is `geo::Circle::scale`); a parameter, or a type which is used there, is as the header has it, and a keyword is no name. The declarations are read at the first menu in a file: 0.02 s for sqlite3.h, 1.6 s for simdjson.h. The find bar is over the editor and the source, as it is too wide for half of the window. A click on a message is told from a selection by where the button went down, as Compile and F8 select a message, and a click on that is seen before Gtk takes the selection away.
- "Warnings only" hides the lines which `swig4ada`'s `log` writes (`Message.is_Progress`), by a tag of the messages which is made invisible, and F8 goes to each other line in turn. A line of a kind not known there is shown, so that an error is never hidden: a new kind of progress shows, at worst.
- The options given to `swig4ada` are remembered for each interface file in `$XDG_CONFIG_HOME/swig4ada_gui/options` (else `~/.config/...`), a line of `<full name><tab><options>` each, and the libraries which Compile links with in `.../libraries`, alike. They are written when a file is generated or left, and never into the interface file or its folder. The folder of swig4ada's support packages (`swig.ads` and the others, at the root of its sources; nothing installs them) is asked for once, when the binding is first compiled, and kept in `.../swig4ada_gui/support`.
- "Compile" (F6) generates, then checks that the binding builds, by the plan of `Compiler`: the wrapper by gcc or g++ (with `-fno-access-control`, as the manual says), given the `-I` and `-D` of the options; then the specs by one run of gprbuild with `-gnatc`, on a project made in `$TMPDIR/swig4ada_gui-<pid>` and removed after. The wrapper has a run of its own, as gprbuild takes the first of two files of one name on its path. The specs are those of the packages which the run's messages tell of creating, and their children, written since it began, as an earlier run may have left others. Those of a module imported by its interface file (`%import "foo.i"`) are found by the options remembered for it. A compiler tells an error in a spec again for each spec which uses it, so the errors are shown once each, and the first is selected.
- When the libraries are given (the entry beside the options: `-lxml2 -L/opt/lib`, or `xml2` alone; a relative path is from the folder of the interface file), Compile also links the wrapper with them as a shared library with `-Wl,--no-undefined`, so that the linker tells of each symbol which they lack: a header may declare what a library does not export (festival's `get_c_unitdatabase`, FLAC++'s `local::construct_block`, libxslt's `xsltSetCtxtLocaleHandlers`). With it goes `imports.c`, which refers to each symbol that the specs import (`pragma Import`, `pragma cpp_Constructor`), as some are not of the wrapper but of the library: a variable, or the destructor of a class which has virtual functions. A library which depends on another is not enough: the other must be given too, or its functions are told of as missing. The wrapper is not linked when it does not compile.
- The run of `swig4ada` does not block the window: `Generator.start` spawns it, and a Gtk timeout (`on_Tick`) calls `Generator.gather` for its output until it ends. It is run in the folder of the interface file, so relative options, the binding written and the file names in messages are of that folder. Where the interface file is a link, that is the folder of the link: name the file by `Filenames.absolute`, not by `ada.Directories.full_Name`, which follows links.
- Every mode checks the style (`-gnaty...`, as warnings). The debug mode adds validity checks and `Initialize_Scalars` (`library/debug.pra`).

## GtkAda

- GtkAda binds GTK 3, so GTK 4 documentation does not apply. It is installed system wide: a project file needs only `with "gtkada";`, which links with the options of `swig4ada_gui_shared.gpr` as they are.
- The specs in `/usr/include/gtkada` are the reference for what is bound; examples are in `/usr/share/examples/gtkada`.
- The author's standalone GtkAda applications to follow are `architect` and `realm_editor`, in `/eden/forge/applet/game/arcana/applet/`. Both make their widgets in Ada code, with no Glade files.
- An exception which leaves a Gtk handler is only printed by GtkAda, so a handler must show the user what went wrong (`show_Error`).
- Test the GUI under `xvfb-run`, never on the desktop, with `XDG_CONFIG_HOME` and `XDG_DATA_HOME` set to scratch folders, or the test alters the user's remembered options and recent files. `/eden/forge/applet/game/arcana/documents/gui` has programs to click and type with, and a README on their use. Its `typestr` cannot type punctuation whose X key name is a word, such as `+` and `"`.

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
