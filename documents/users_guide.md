# swig4ada GUI user's guide

## What it is

The swig4ada GUI is an editor for swig4ada interface files (`.i`). It drafts them, runs swig4ada on them, checks that the binding builds, and fixes what it can. swig4ada is a fork of SWIG 4.5.1 whose `-ada` module writes Ada bindings to C and C++ libraries; the GUI is its front end, for Ada programmers who bind a library.

A typical session:

1. Draft an interface file from a library's headers, or a pkg-config package.
2. Press **Compile** (F6). The GUI generates the binding, compiles the wrapper and the specs, and links the wrapper with the library.
3. Read the messages. Click one to see the header line it is about, and take a fix from its menu.
4. Press Shift+F6 (**Fix all**) to make every fix which cannot be wrong, round after round, until the binding builds.
5. Use the project file which the GUI writes beside the specs: a program `with`s it to use the binding.

The GUI is written in Ada 2022 with GtkAda (GTK 3) and runs on Linux.

## Getting started

The swig4ada-gui repository is a crate of Alire. In it, build and run the GUI, with an interface file or without:

```sh
alr build
alr run [-- foo.i]
```

`alr install` installs `swig4ada_gui` in `~/.alire/bin`; put that folder on your PATH. Alire builds the GUI with its own GNAT 15 and GtkAda, which it fetches the first time.

Without Alire, build it with gprbuild, the system's GNAT and its GtkAda:

```sh
cd applet/launcher
gprbuild -P launcher.gpr      # add -XLace_Build_Mode=fast for a faster GUI; debug is the default
./swig4ada_gui [foo.i]
```

The GUI runs the `swig4ada` it finds on the PATH, normally `/usr/local/bin/swig4ada`. Upstream SWIG (`/usr/bin/swig`) has no `-ada` and will not do. Drafting also runs gcc and pkg-config, and compiling a binding gcc, g++ and gprbuild.

The GUI is written against swig4ada 1.1.0. It works with swig4ada 1.0.0 too, with two differences:
- It offers no `%warnfilter` of a class, which 1.0.0 does not heed.
- swig4ada 1.0.0 does not heed a `-U` of a macro which it defines itself, as `__SSE2__` of `-compiler-macros`, though the compiler of the wrapper is given it. Give no such `-U` with 1.0.0.

To begin, use the first buttons of the tool bar:

| Button               | Key                  | Does                                                 |
| -------------------- | -------------------- | ---------------------------------------------------- |
| New                  | Ctrl+N               | Starts an empty interface file                       |
| New from headers     | Shift+Ctrl+N         | Drafts one from a library's headers (see Drafting)   |
| Open                 | Ctrl+O               | Opens an interface file                              |
| (arrow beside Open)  | Shift+Ctrl+O         | Opens one of the last ten files opened or saved here |
| Save, Save as        | Ctrl+S, Shift+Ctrl+S | Writes the file                                      |

The first time you compile a binding, the GUI asks for the folder of swig4ada's support packages: the folder `swig4ada_support/source` of its sources, which holds `swig.ads`. You may choose the root of swig4ada's sources instead, or the folder of the crate `swig4ada_support`, and the GUI finds the packages within it. Nothing installs them, and the GUI remembers the answer. Run by `alr exec -- swig4ada_gui` within a crate of Alire which depends on the crate `swig4ada_support`, it asks nothing: it takes that crate's packages, and where your crate depends on the crate `swig4ada` too, Alire puts that crate's `swig4ada` first on the PATH.

## The window

The window has a tool bar, a bar of entries, the editor, a source view beside it, the messages below them, and a status line.

| Part                            | What it is for |
| ------------------------------- | -------------- |
| Tool bar                        | New, New from headers, Open, Save, Undo, Redo, Find, Insert, Generate, Compile, Check names, and the keycap button, which lists the keyboard shortcuts (F1) |
| Options                         | The options given to swig4ada beside `-ada`, as `-c++ -I../include`. A relative path is from the folder of the interface file |
| Thicken, comments, Pretty print | Switches for what swig4ada writes (see Generating) |
| Libraries                       | What Compile links the wrapper with, as `-lxml2 -L/opt/lib` or `xml2` |
| Editor                          | The interface file, with line numbers, colours and its own menu |
| Source                          | A header, the wrapper or a spec, read only. It opens beside the editor when you click a message about that file, or ask for it from a menu; Escape closes it |
| Messages                        | What swig4ada, the compilers and the GUI's own checks said. **Warnings only** hides the lines of progress |
| Status line                     | What the last action did, and notes on the directive at the cursor. Hover it to read it whole |

The editor, the source and the messages each have a right-click menu; Shift+F10 or the Menu key opens it at the cursor. Ctrl++ and Ctrl+- zoom all three (or Ctrl and the wheel), and Ctrl+0 goes back to the theme's size. Drag the dividers to share the room; the GUI keeps their places, and the window's size, for next time.

## Editing an interface file

The editor colours directives, comments, strings and blocks of code as SWIG reads them, in colours that follow your theme. The bracket at the cursor (or a `%{` or `%}`) is marked green with its pair, or red where it has none; Ctrl+] jumps to the pair.

**Putting in directives.** The **Insert** button, Ctrl+I, or the editor's menu lists the directives which swig4ada's manual documents and the files of its Ada library. Hover an item to read what it does. It goes on a line of its own at the cursor, with the name that was there or selected. Its last item, **Headers...**, asks for headers and adds an `%include` of each, and an `#include` in the block of code, each named as swig4ada will find it.

**Completing names.** Ctrl+Space lists the names which the bound and imported headers declare, with their scopes, that may be what you have typed. Keep typing and the list keeps up. Up, Down, Page Up and Page Down move in it; Return or Tab puts the name in; Escape closes it.

**Tooltips.** Hover a directive or a library file to read what it does. Hover a name to see where the headers declare it, or that no directive's name is declared. Hover an `%include` or `%import` line to see what an `%include` of that header binds: its functions, variables and constants. The editor's menu changes the one directive into the other.

**Lines.** Ctrl+/ puts the selected lines in a `//` comment, or takes them out. Alt+Up and Alt+Down move them. Return starts the new line with the indentation of the one before. Undo is Ctrl+Z and redo Shift+Ctrl+Z or Ctrl+Y.

**Finding.** Ctrl+F opens the find bar over the editor, the source or the messages, whichever had the focus last. It finds as you type; F3 and Shift+F3 go to the next and the previous match; **Match case** and **Whole words** narrow it. Replace and Replace all work in the editor only, and Replace all is one undo.

**Going.** Ctrl+L goes to a line, or `line:column`. Ctrl+R lists the outline of the file (each directive and block), with an entry which filters it. Where the cursor rests on a name, each other place of it is marked in faint blue.

**Changes on disk.** If another program changes the file, the GUI reads it again within a second, or asks first where you have edits of your own. One undo takes the change back.

## Drafting an interface file

**New from headers** (Shift+Ctrl+N) writes a first interface file for you, from a library's headers or from a pkg-config package. It opens the draft as a new, unsaved file, named after the library, with the Options and Libraries entries filled in. Look it over, then generate.

In the dialog, **Choose the headers to bind**:

- **Headers.** Pick one or more and press **Draft**.
- **Bind the functions of the chosen headers alone.** Off by default. When on, every other header of the library is only imported: its types are bound, its functions are not.
- **Import modules.** **Add** other interface files whose types these headers use; **Clear** empties the list. The headers which they bind are left out of the draft, and their options are passed on.
- **Or all the headers of the package.** Type a pkg-config package (the entry completes its name) and press **Draft it**. The draft binds the package's headers which none of its others includes.

SWIG does not follow `#include`s, so the draft does it for you. It puts an `%include` of each header of the library after the headers whose types it uses. It gives an `%import` instead to a header you did not choose which defines no named structure or enumeration. Each `%import` has a comment of what an `%include` of it would bind, so you can see which are worth changing.

The draft also works out what swig4ada needs to read the headers as the compiler will:

- the options: `-c++` for C++, the `-I` folders, a `-std` where a header needs a later standard, and `-compiler-macros` or `-platform-macros` where swig4ada knows them;
- the macros a header needs defined ahead of it, with a comment saying why;
- the library files for system and C++ types, as `std_string.i` or `stdint.i`;
- the libraries to link with, by pkg-config or by what the system's libraries export.

Each choice has its reason in a comment, so the draft explains itself. Edit anything you disagree with.

## Generating a binding

**Generate** (F5) saves the interface file and runs swig4ada on it, in the file's folder. The window stays usable while it runs, and its output fills the messages as it comes. swig4ada writes the wrapper (`foo_wrap.c`, or `.cxx` with `-c++`) and a family of `.ads` specs.

The bar under the tool bar sets what it writes. The GUI remembers each setting per interface file.

| Setting                                     | Effect |
| ------------------------------------------- | ------ |
| Options                                     | Passed to swig4ada after `-ada`: `-c++`, `-I<dir>`, `-D<macro>`, `-std=...`, `-outdir <dir>`, `-namespace <package>` and the like |
| Thicken                                     | Adds `-thicken`: each subprogram which takes or returns a C or C++ string also gets a form with an Ada string, and packages get bodies |
| No comments, Doxygen comments, All comments | Whether the specs carry the headers' comments: none, Doxygen's alone (`-doxygen`), or plain ones too (`-comments`) |
| Pretty print                                | Lays out what swig4ada wrote: specs and bodies by `gnatpp` (else `gnatformat`), the wrapper by `clang-format` (else `astyle`, else GNU `indent`) |

The check boxes and the comments choice edit the Options entry for you, and follow it if you type the switches yourself. Pretty print is greyed out where the system has none of those printers; its tooltip names the ones it found. On a very large binding it adds some seconds a run, so turn it off there.

To write the binding in another folder, give both `-outdir <dir>` and `-o <dir>/foo_wrap.cxx`.

## Reading the messages

Each message which names a place is a link. Click one about the interface file and the editor goes to the line. Click one about a header, the wrapper or a spec and the source opens beside the editor at that line, marked. A line such as `Creating package 'geo_c.Circle'` opens the spec which the run wrote. F8 and Shift+F8, or **Next warning** and **Previous warning** below the editor, go to the next and the previous warning; **Warnings only** hides the lines which only tell how far swig4ada has got.

swig4ada leaves out what it cannot bind, with a warning rather than an error:

| Warning | Means                                                     |
| ------- | --------------------------------------------------------- |
| 861     | A declaration is not bound                                |
| 862     | A layout may not match C's or C++'s                       |
| 863     | A value could not be worked out                           |
| 864     | C++ may pass over a virtual function which Ada overrides, or a `ret` typemap is not written |
| 865     | A type which nothing shows the tool is taken for a handle |

After each run which succeeds, the GUI adds what it learnt by comparing it with the run before on the same file (it keeps the last run between sessions):

- **New warnings** are in bold. The status tells how many are new and how many are gone.
- **Subprograms lost and gained** are listed after the messages, by name, with their number of overloads. Fewer warnings need not mean more is bound, as an `%ignore` silences a warning by leaving its function out.
- **What the binding lacks.** Each function, variable or constant which the bound headers declare and the binding does not have is listed at its declaration, with why: the run's message about it, a part of the header which swig4ada may not see (as `#ifdef Z_LARGE64`), or that nothing tells. What your own directives leave out is counted, not listed.
- **Names of directives** which no header declares (see Checking directive names).

Right-click a listed subprogram, or a lacking one, to show its declaration, go to the directives which act on it, and reach the run's messages about it with their fixes.

## Compiling and linking

**Compile** (F6) generates, then checks that the binding builds, in three steps:

1. **The wrapper**, by gcc or g++, with the `-I`, `-D`, `-U` and `-std` of your options, the `-D` and `-U` in their order, as gcc, like swig4ada, takes the later of two for one macro.
2. **The specs**, by gprbuild with `-gnatc`, in a scratch project which is removed after.
3. **The link**, where the Libraries entry is not empty. The wrapper is linked as a shared library with `-Wl,--no-undefined`, so the linker names every symbol the libraries lack. Variables and destructors which the specs import from the library are checked too.

The messages show each error once, and the first is selected. If the wrapper does not compile, nothing is linked.

**Libraries.** Give them as the linker takes them (`-lxml2 -L/opt/lib`) or by name alone (`xml2`). A relative path is from the folder of the interface file. A library which needs another needs that one given too. A draft fills the entry for you.

**The project it writes.** Once the binding compiles, Compile writes a project beside the specs, named after the module in lower case (`fann_c.gpr`). It builds the wrapper and the specs as a library, and passes the libraries on as linker options, so a program only `with`s it:

```ada
with "fann_c.gpr";

project My_Program is
   for Main use ("main.adb");
end My_Program;
```

It `with`s the projects of the modules which the interface file imports, and `swig4ada_gui_support.gpr` (with `swig4ada_gui_strings.gpr` where the specs use `std::string`). Those two are written once, in `~/.local/share/swig4ada_gui`. The libraries are static unless `LIBRARY_TYPE` is `relocatable` or `static-pic`. The GUI never writes over a project of the same name which it did not write itself.

**Under Alire.** Run by `alr exec -- swig4ada_gui` within your program's crate, where that depends on the crate `swig4ada_support` (`alr with swig4ada_support`), the GUI writes a project which `with`s that crate's project by name, rather than its own support projects, so that your program finds it, and has the packages once even where another binding, as `cbound_gmp`, brings them. Where the binding was made with `-cpp-exceptions`, set the crate's `Swig4ada_Support_Cpp_Exceptions` to `"yes"`. The library is then always static, as the crate's project is no library, which a shared library may not `with`.

## Fixing problems

Right-click a message to see the fixes for it. The source's menu offers the same on a line which a message is about (those lines are tinted red). Each fix is one edit of the interface file, so Undo takes it back. Many messages also offer one edit which fixes every message of their kind.

**Fix all** (Shift+F6, or the last item of any message's menu) makes every fix of the latest run which cannot be wrong, as one edit, and compiles again. It goes on round after round, at most 10, until the binding builds or nothing more is sure. Each round is one undo. A round which only changes the options, the libraries or files on disk cannot be undone by Undo, and the status says so. Starting another run, or opening another file, stops it.

| Problem | Fix offered | Made by Fix all |
| ------- | ----------- | --------------- |
| The libraries lack a symbol | Link with a library of the system which defines it, else `%ignore` it | Yes |
| The wrapper uses a name the compiler does not see | `%ignore` it | Yes |
| An `#error` stops swig4ada | `#undef SWIG`, a later `-std`, `-platform-macros`, or a macro of the platform | Yes |
| The compiler does not find a header | Its folder of the library's tree, in the options | Yes |
| A header calls a C library function undeclared | The feature macro it needs, as `-D_GNU_SOURCE=1` | Yes |
| The wrapper needs a class which the headers only declare | `#include` of the header which defines it | Yes |
| A header uses a name of its own library, or of the C or C++ library, without including its header | `#include` of that header | Yes |
| A macro turns the wrapper's call into another function | `#undef` of the macro | Yes |
| A body left by an earlier `-thicken` run | Remove it | Yes |
| A type was taken for a handle (a wrapper check, or warning 865) | The headers' declarations of the type | Yes |
| A type is not known | Declare it ahead of the headers, in their words | No |
| An instance of a template has no name | `%template` with the library file it needs | No |
| Ada cannot tell an overload from another (861) | `%rename` to a name of its own, as `ToProto_2` | No |
| An override's result may need adjusting (862) | `%import` of the header which defines its class | No |
| A function of a class cannot be bound yet | `%warnfilter`, so it is bound once what it lacks is there | No |
| C++ may pass over a virtual function which Ada overrides (864), or a class cannot be made for that (861) | `%warnfilter` of the class, where Ada is not to override it, or make one (that of the 861 may hide an 861 of a member too) | No |

The fixes marked No may be wrong, so look at each before taking it.

## Checking directive names

SWIG says nothing of a directive which matches nothing, so a misspelt `%ignore` silently does nothing. **Check names** (F7) looks up the name of each `%ignore`, `%rename`, `%warnfilter`, `%feature` and `%newobject` in the headers, and lists as messages:

- the names which no header declares;
- the names which a header declares only where swig4ada does not see it, as within `#ifdef _WIN32`;
- the names which a macro renames, where swig4ada reaches the macro only after the directive;
- each `%include` or `%import` whose file swig4ada would not find.

The check also runs after every run which succeeds. Right-click one of its messages to change the name to a near one which the headers declare, or to the one swig4ada sees, or to remove the directive. Where several names have one near name each, one item changes them all.

**What a directive acts on.** Rest the cursor on the name of a directive and the status says what it acts on, as `%ignore of geo::Circle::scale: 2 declarations, nav.hpp lines 24, 25`. F12 and Shift+F12 show each of those places in turn beside the editor. While a bound header is shown, the names your directives act on are marked in it: struck through for `%ignore`, underlined for the others, in derived classes too. The source's menu on such a name goes to its directive.

## Looking at headers

The source view shows a header, the wrapper or a spec beside the editor, read only, with line numbers and colours (a spec is coloured as Ada). It opens from a message, or from the editor's menu:

- on an `%include`, `%import` or `#include` line, it shows the file which the line includes, found as swig4ada finds it;
- on a name, it shows the name's declaration in the headers which the file binds, then those it imports. Where a macro renames the name (ICU's `u_errorName` to `u_errorName_78`), it goes to the declaration of the renamed one and says so.

What the source shows:

- **Dimmed lines** are parts of the header which swig4ada does not see, as it reads the header where the interface file first comes to it. Hover one to see the `#if` it is within.
- **Red-tinted lines** are those which a message of the latest run is about. Their menu begins with those messages and their fixes.
- **Marked names** are those which your directives act on (see Checking directive names).

The source's own menu puts a directive for the name under the pointer into the interface file, at the editor's cursor, with its scopes (`geo::Circle::scale`). It also goes to the name's declaration; asked again, it goes to the definition, then to the next overload. Alt+Left, or its **Back** item, comes back. Once a run rewrites the file shown, the source reads it again and keeps its line.

Headers over 2 MB are left out of the include tooltips and of what the binding lacks, as reading them would hold up the window.

## Keyboard shortcuts

F1, or the keycap button at the end of the tool bar, opens this list in a window you can keep open while you work.

| Key                              | Does |
| -------------------------------- | ---- |
| **Files**                        |      |
| Ctrl+N                           | Start an interface file |
| Shift+Ctrl+N                     | Draft one from the headers of a library |
| Ctrl+O, Shift+Ctrl+O             | Open one; open a recent one |
| Ctrl+S, Shift+Ctrl+S             | Save; save under another name |
| **Editor**                       |      |
| Ctrl+Z; Shift+Ctrl+Z or Ctrl+Y   | Undo; redo |
| Ctrl+I                           | Insert a directive at the cursor, with the name it is on |
| Ctrl+Space                       | List the names which may complete what has been typed |
| Ctrl+/                           | Put the lines in a comment, or out of one |
| Alt+Up, Alt+Down                 | Move the lines up or down |
| Shift+F10, Menu                  | Open the menu of the editor, the source or the messages at the cursor |
| **Finding**                      |      |
| Ctrl+F                           | Find, and replace, where the focus was last |
| F3, Shift+F3                     | Next match; previous match |
| Escape                           | Close the find bar, or the source where it has the focus |
| **Going**                        |      |
| Ctrl+L                           | Go to a line, or `line:column` |
| Ctrl+R                           | Go to a heading of the outline |
| Ctrl+]                           | Go to the bracket which pairs with the one at the cursor |
| F8, Shift+F8                     | Next warning; previous warning |
| F12, Shift+F12                   | Show the next, or previous, place which the directive at the cursor acts on |
| Alt+Left                         | Back from a declaration gone to in the source |
| **Running**                      |      |
| F5                               | Save and generate |
| F6                               | Compile: generate, compile and link |
| Shift+F6                         | Fix all which is sure, and compile again until the binding builds |
| F7                               | Check names |
| **View**                         |      |
| Ctrl++ or Ctrl+=, Ctrl+-, Ctrl+0 | Zoom in; zoom out; back to the theme's size |

## What the GUI remembers

The GUI keeps its settings in your home folder, never in the interface file or beside it. Each folder below follows its XDG variable where that is set.

| File                                 | Holds |
| ------------------------------------ | ----- |
| `~/.config/swig4ada_gui/options`     | The options of each interface file |
| `~/.config/swig4ada_gui/libraries`   | The libraries of each interface file |
| `~/.config/swig4ada_gui/places`      | Where the cursor was in each file, as `line:column` |
| `~/.config/swig4ada_gui/recent`      | The last ten files opened or saved |
| `~/.config/swig4ada_gui/zoom`        | The zoom, as a percent of the theme's text |
| `~/.config/swig4ada_gui/drafts`      | Whether drafts bind the functions of the chosen headers alone |
| `~/.config/swig4ada_gui/printing`    | Whether Pretty print is off |
| `~/.config/swig4ada_gui/layout`      | The window's size, whether it is maximized, and where its dividers are |
| `~/.config/swig4ada_gui/support`     | The folder of swig4ada's support packages, but where a crate gives them |
| `~/.cache/swig4ada_gui/runs`         | The warnings and subprograms of the latest run on each file, to compare the next run with |
| `~/.local/share/swig4ada_gui`        | The support projects which the bindings' projects `with` |

The options and libraries are written when a file is generated or left. Deleting a file here resets what it holds.

## Tips and limits

- **A draft is a start, not a finished binding.** Its rules are rules of thumb. Read its comments, and where swig4ada stops at what it cannot parse, leave that part out by hand.
- **Fix all cannot mend swig4ada.** Where a message is a fault of the tool itself, no fix is offered, or the one offered does not help.
- **Look at a fix which Fix all does not make** (renames, templates, declared types) before you take it.
- **Undo covers the interface file only.** Changes to the options, the libraries or files on disk stay.
- **Large bindings take time.** A binding of thousands of specs takes minutes to check. Turn Pretty print off to save some seconds a run.
- **Only UTF-8 text can be edited.** A file in another encoding is not opened.
- **A linked interface file** runs in the folder of the link, not of its target.
- **For the directives themselves,** read swig4ada's manual, `Doc/Manual/Ada.html` in its repository, and its examples in `Examples/ada/`.
