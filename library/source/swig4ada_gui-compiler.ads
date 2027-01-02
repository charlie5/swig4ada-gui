with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,

     ada.Calendar,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Compiler
--
-- Plans how to check that a binding which swig4ada has written builds: its wrapper file is
-- compiled by gcc or g++, and linked with the libraries which it binds, if they are given;
-- its specs are compiled with '-gnatc' by gprbuild, on a project which is made for them in a
-- folder of its own. The commands are for 'Generator.run'.
--
-- The wrapper is linked as a shared library which may leave nothing undefined, so that the
-- linker tells of each function which it calls but the libraries do not have. A header may
-- declare such a function (one which is internal, or of another platform), and swig4ada binds
-- what is declared. A file of C which refers to each symbol which the specs import is linked
-- with it, as some are not of the wrapper but of the libraries (a variable, or the destructor
-- of a class which has virtual functions).
--
-- Once the binding builds, a project is written beside its specs which builds it as a library,
-- for the project of a program to 'with', with those of swig4ada's support packages, which it
-- withs.
--
-- swig4ada writes the body of a package where it gives a subprogram a form which takes and
-- returns a string of Ada ('-thicken'), and removes no file, so that the body of an earlier
-- run may be left beside a spec which allows none, which GNAT finds by its name.
--
is
   package unit_Vectors is new ada.Containers.Vectors (Positive, Filenames.Vector, Filenames.Vectors."=");
   subtype check_Units  is     unit_Vectors.Vector;     -- The simple names of the specs which each check unit withs.


   type Plan is
      record
         Wrapper      : ada.Strings.unbounded.unbounded_String;     -- The full name of the wrapper file.
         Switches     : Filenames.Vector;                           -- Those which its compiler is given, of the options of swig4ada.
         is_CPP       : Boolean := False;
         Libraries    : Filenames.Vector;                           -- Those which it is linked with, as the linker is given them, or none.
         Imports      : Filenames.Vector;                           -- The symbols which the specs import, but swig4ada's 'unbound'.

         Specs        : Filenames.Vector;                           -- The simple names of the specs which the run wrote,
         Bodies       : Filenames.Vector;                           -- and of the bodies ('-thicken'),
         left_Bodies  : Filenames.Vector;                           -- and of those beside the specs which it did not write, as an earlier run may have.
         Folders      : Filenames.Vector;                           -- Where they, the specs of the imported modules and the support packages are, in that order.
         Name         : ada.Strings.unbounded.unbounded_String;     -- That of the module, as its '%module' gives it, or empty where it has none.
         Support      : ada.Strings.unbounded.unbounded_String;     -- The folder of the support packages.
         Crate        : Boolean := False;                           -- Whether it is that of the crate 'swig4ada_support' (crate_Support).
         Projects     : Filenames.Vector;                           -- Those which build the modules which it imports, as binding_Project names them.
         uses_Strings : Boolean := False;                           -- Whether a spec withs 'swig.std_Strings'.
         Checks       : check_Units;                                -- The Specs of each check unit, as check_Units_of gives them.
      end record;


   function to_Plan (Filename  : in String;
                     Options   : in String;
                     Messages  : in String;
                     Since     : in ada.Calendar.Time;
                     Support   : in String;
                     Libraries : in String) return Plan;
   --
   -- For the binding which swig4ada wrote of the interface file, given the Options, when run
   -- at the time Since, and whose Messages these are. The Support is the folder of the support
   -- packages, which may be the crate_Support. The Libraries are written as for the linker
   -- ('-lxml2 -L/opt/lib'), but a bare name ('xml2') is taken for that of a library, and a
   -- relative path is taken from the folder of the interface file.
   --
   -- The specs are those of the packages which the Messages tell of creating, and of their
   -- children, which have been written since the run began, as others may be left in the
   -- folder from an earlier one. The bodies are those which they tell of creating ('Creating
   -- package body 'geo_c.Circle''), so written. A body of the name of a spec which they do not
   -- tell of is left from an earlier run, as with '-thicken' where the run was without it.
   --
   -- The modules are those which the interface file imports by their interface files
   -- ('%import "foo.i"'). Their specs, and so their projects, are found by the options
   -- remembered for each.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when the interface file can not be read.


   function is_CPP       (Options : in String) return Boolean;
   --
   -- Whether the Options are those of a module of C++ ('-c++').

   function wrapper_Name (Filename : in String;   Options : in String) return String;
   --
   -- The full name of the wrapper file which swig4ada writes for the interface file, as the
   -- Options give it ('-o'), else beside the interface file, even where they give a folder
   -- for the specs.

   function specs_Folder (Filename : in String;   Options : in String) return String;
   --
   -- Where swig4ada writes the specs, as the Options give it ('-outdir'), else the folder of
   -- the interface file.

   function created_Spec (Message : in String) return String;
   --
   -- The simple name of the spec of the package which the Message tells of creating, as
   -- swig4ada names it ('Creating package 'geo_c.Circle'' is of 'geo_c-circle.ads'), or of the
   -- body ('Creating package body 'geo_c.Circle'' of 'geo_c-circle.adb'), else "".

   function written_Specs (Filename : in String;   Options  : in String;
                                                   Messages : in String;
                                                   Since    : in ada.Calendar.Time) return Filenames.Vector;
   --
   -- The full names of the specs which swig4ada wrote of the interface file, given the
   -- Options, when run at the time Since, and whose Messages these are: those of a plan.

   function written_Bodies (Filename : in String;   Options  : in String;
                                                    Messages : in String;
                                                    Since    : in ada.Calendar.Time) return Filenames.Vector;
   --
   -- Those of the bodies, alike ('-thicken').


   function project_Text (the_Plan : in Plan) return String;
   --
   -- That of the project which compiles the specs, by the check units, which are to be written
   -- beside it.


   check_Unit : constant String := "swig4ada_gui_check";
   --
   -- The name of the units which check the specs, less the number of each ('_1').

   check_Size : constant := 750;
   --
   -- The closure of withs, in specs, to which a check unit may grow, where no spec's own is
   -- larger.

   function check_Units_of (Folder : in String;
                            Specs  : in Filenames.Vector;
                            Least  : in Positive := check_Size) return check_Units;
   --
   -- The Specs, of the Folder, in check units, each spec in one. GNAT analyses each spec which a
   -- unit withs, and each which those with, and so on (its closure: of 'with' and 'private
   -- with', and the parents of each, but not 'limited with', which analyses nothing), so a spec
   -- in the closure of a unit is checked there, whether the unit withs it or not. So each spec,
   -- the largest closure first, joins the unit whose closure it adds the fewest specs to, of
   -- those whose closure that leaves no larger than the largest closure of a spec, or than the
   -- Least where that is larger; else it begins a unit of its own. A spec which can not be read
   -- is taken to with nothing.
   --
   -- The time of a unit is set by its closure, not by the specs which it withs, and the largest
   -- closure is that of the package of the functions of no class ('Binding'), which withs all
   -- that they use: 1,702 of the 5,334 specs of a draft of xla's device_executable_persistor.h,
   -- which alone take 100 s. In slices of the Specs in their order, 750 a unit, that was in the
   -- first, among the classes whose names it is beside, whose closure was 2,256 specs, and took
   -- 131 s, where the 7 others took 14 s to 81 s: each spec was analysed 2.3 times, by as many
   -- units, as their closures overlap, 12,523 specs in all. Packed so, its 5 units take 101 s,
   -- and 224 s of CPU rather than 486, as their closures come to 7,150 specs.

   function check_Count (the_Plan : in Plan) return Natural;
   --
   -- How many check units there are, of its Checks.

   function check_File (Unit : in Positive) return String;
   --
   -- The simple name of the file of the check unit.

   function check_Text (the_Plan : in Plan;   Unit : in Positive) return String;
   --
   -- That of the check unit, a procedure which withs the package of each of its Checks, in
   -- the order of the Specs, so that one run of the compiler checks them all, each once. To
   -- check each spec by itself checks again each spec which it withs, which took 190 s of CPU
   -- for the 1,312 of a draft of xla, where one unit takes 8 s. But GNAT keeps each entity which
   -- it analyses on the chain of those of its name, and the specs declare 'Item', 'Pointer' and
   -- the like in thousands of packages, so that the time of one unit grows with the square of
   -- the specs: 121 s for the 2,893 of another draft of xla, which four units, compiled at once,
   -- check in 40 s, for 6% more CPU.


   function imports_Text (the_Plan : in Plan) return String;
   --
   -- That of 'imports.c', which refers to each of the Imports, to be written beside the project.


   function support_Within (Folder : in String) return String;
   --
   -- The folder of swig4ada's support packages which Folder is or holds: Folder itself, where
   -- it has 'swig.ads'; else its 'swig4ada_support/source', as of the root of swig4ada's
   -- sources, which has them there since 2026-12-28, and there alone since its a903b84a; else
   -- its 'source', as of the folder of the crate 'swig4ada_support'; else "".


   function crate_Support return String;
   --
   -- The folder of the support packages of the crate 'swig4ada_support', where Alire provides
   -- it, as under 'alr run' and 'alr exec' ('SWIG4ADA_SUPPORT_ALIRE_PREFIX'): the folder
   -- 'source' of the crate, where that has 'swig.ads' and the crate its project; else "".


   function binding_Project      (the_Plan : in Plan) return String;
   --
   -- The full name of the project which builds the binding, in the folder of its specs, and
   -- named after its module in lower case ('fann_c.gpr'), or "" where it has no '%module'.

   function binding_Project_Text (the_Plan : in Plan;   Folder : in String) return String;
   --
   -- That of the binding_Project, which builds the binding as a library, for the project of a
   -- program to 'with': its wrapper, by the compiler which compiles it here and its switches,
   -- and the specs which the run wrote, with the projects of the support packages, which are
   -- in the Folder, and those which build the modules which it imports. A program which withs
   -- it is linked with its libraries. The library is static, but where LIBRARY_TYPE is
   -- 'relocatable' or 'static-pic'. Where the support packages are those of the crate
   -- (the_Plan.Crate), it withs the crate's project by name, in place of those of the Folder,
   -- as a program which has the crate too must have the packages once; and it is static, as
   -- that project is no library, which the project of a shared library may not with.

   function support_Sources      (Folder   : in String) return Filenames.Vector;
   --
   -- The simple names of the files of the support packages in the Folder ('swig.ads', and the
   -- specs and bodies of its children), sorted.

   function support_Project_Text (Folder   : in String;   Sources : in Filenames.Vector) return String;
   --
   -- That of 'swig4ada_gui_support.gpr', which builds the support packages, but
   -- 'swig.std_Strings', as a library: one for all the bindings, as a program which uses two
   -- must have them once. They are the Sources of the Folder, as support_Sources gives them.
   -- It is named apart from the crate's project, 'swig4ada_support', which has the same
   -- packages, but is no library.

   function strings_Project_Text (Folder   : in String;   Sources : in Filenames.Vector) return String;
   --
   -- That of 'swig4ada_gui_strings.gpr', which builds 'swig.std_Strings' as a library of its
   -- own, as it calls functions which only the wrapper of a binding of C++ which uses
   -- 'std::string' has, so that a program which has none may be linked with a shared library
   -- of the others.

   function is_Written           (Project  : in String) return Boolean;
   --
   -- Whether the text of the Project is of one which these write, so that it may be written
   -- again, as one which the user wrote must not be.

   function write_Projects       (the_Plan : in Plan;   Folder : in String) return Boolean;
   --
   -- Writes the binding_Project and the projects of the support packages, the latter into the
   -- Folder, but where they are those of the crate (the_Plan.Crate), and tells whether it did:
   -- not where the binding has no '%module', nor where a file of the name of the
   -- binding_Project is there already which is not one of these.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when a file can not be written.


   type Step is (compile_Wrapper,
                 compile_Imports,
                 link_Wrapper,        -- Which is to be left out when the wrapper did not compile.
                 compile_Specs);

   function Command (the_Plan : in Plan;   the_Step : in Step;
                                           Project  : in String) return String;
   --
   -- That of the step, to be run in the folder of the Project, which compiles the specs. It is
   -- "" when the step has nothing to do. Each is run with 'LC_ALL=C', as its messages are read.
   --
   -- The specs are compiled by the check units, but where the compiler tells of an error in one
   -- of those, as where a spec withs a unit which is not found, which it tells at the check
   -- unit's 'with' of the spec, or a name of the Specs is not that of a unit: each spec is then
   -- compiled by itself, as that tells the error at the line of the spec. The Bodies, and the
   -- left_Bodies, are compiled beside them, as no unit withs a body, and a body left from an
   -- earlier run then tells that its spec allows none, as the project of the binding would.


   function Errors_in      (Output : in String;   Folder : in String) return String;
   --
   -- The messages of the compilers and the linker in the Output of the commands, each once,
   -- though an error in a spec is told again of every spec which uses it. The names of files
   -- in the Folder are made relative to it, and the lines which only tell which files or which
   -- program failed are left out.

   function error_Count    (Errors : in String) return Natural;
   --
   -- Of the lines of Errors which tell of an error of the compilers.

   function missing_Symbol (Line   : in String) return String;
   --
   -- That which the Line, of the linker, tells that the libraries do not have, as it names it
   -- (C++ names are demangled), or "" when it tells of none.

   function referring_Function (Line : in String) return String;
   --
   -- That which the Line, of the linker, tells the references to what the libraries do not have
   -- that it tells of after it are in, as it names it ('wrapper.o: in function `upb_gmalloc':'
   -- gives 'upb_gmalloc'; C++ names are demangled, 'gmic_exception::gmic_exception(char const*,
   -- char const*)'), or "" when it tells of none.

   function undeclared_Name (Line : in String;   in_Header : in Boolean := False) return String;
   --
   -- That which the Line, of the compiler of the wrapper, tells that the wrapper uses though it
   -- is not declared there, with its scopes, as the compiler does not see its declaration, or
   -- "" when it tells of none, or of one in a header, unless in_Header, or in namespace 'std'.

   function expanded_Macro  (Line : in String) return String;
   --
   -- The macro which the Line, a note of the compiler at a line of the wrapper, tells that the
   -- wrapper expands there ('zendlex' of "d_wrap.c:18512:17: note: in expansion of macro
   -- 'zendlex'"), as the compiler tells of an error in the body of a macro of a header at the
   -- header's line, and then where the wrapper expands it. Else "".

   function undeclared_Scope (Line : in String) return String;
   --
   -- The scope which the Line, of g++, tells is not declared where the wrapper uses what a
   -- header declares within it, with its outer scopes ('boost::tt_align_ns' of
   -- "'boost::tt_align_ns' has not been declared"), as the compiler does not see the part of the
   -- header which opens it, or "" when it tells of none, or of one in a header, or in namespace
   -- 'std'. Not '::k', which undeclared_Name takes.

   function unknown_Name    (Line : in String) return String;
   --
   -- The name which the Line, of g++ at a line of a header, not the wrapper, tells is not
   -- declared there, as the header uses it without including the header which declares it:
   -- 'db_container' of "'db_container' does not name a type", 'socket_base' of "'socket_base'
   -- has not been declared" and 'reference_wrapper' of "'reference_wrapper' was not declared
   -- in this scope", as the header has it; and with the scope which the Line tells, where it
   -- tells one, 'boost::remove_cv' of "'remove_cv' in namespace 'boost' does not name a
   -- template type", 'boost::asio::socket_base' of "'socket_base' is not a member of
   -- 'boost::asio'". Else "", as of one in namespace 'std', whose header standard_Header tells.

   function incomplete_Type (Line : in String) return String;
   --
   -- The class which the Line, of g++, tells that the wrapper uses whole, though it is
   -- incomplete, as the headers but declare it, with its scopes and less the arguments of a
   -- template: 'mlir::StringAttr' of "return type 'class mlir::StringAttr' is incomplete", of
   -- "invalid use of incomplete type 'class mlir::StringAttr'" and of "aggregate
   -- 'mlir::StringAttr arg2' has incomplete type and cannot be defined"; 'mlir::Region' of
   -- "invalid application of 'sizeof' to incomplete type 'mlir::Region'"; 'boost::shared_ptr'
   -- of 'class boost::shared_ptr<boost::exception_detail::error_info_base>'. Else "".

   function declared_Class  (Line : in String) return String;
   --
   -- The class which the Line, a note of g++, tells the declaration of, as incomplete_Type gives
   -- it: 'mlir::StringAttr' of "Attributes.h:17:7: note: forward declaration of 'class
   -- mlir::StringAttr'". Else "".

   function handle_Type     (Line : in String) return String;
   --
   -- The type which the Line, of the compiler of the wrapper, tells that a check of swig4ada
   -- finds is no handle of the size of an address, though the binding passes or reads it as one,
   -- as the interface file alone declares it, as the check names it: 'u_int32_t' of "static
   -- assertion failed: swig4ada: 'u_int32_t' is read as an address in 'db_c.a_a_db.pgsize', and
   -- is no handle of that size: show the tool the definition of the type." (swig4ada 245f89a3),
   -- where gcc writes each apostrophe with a backslash in a wrapper of C. Else "".

   function handle_Use      (Line : in String) return String;
   --
   -- The variable or member of a class, as the binding names it, which the Line, of such a check
   -- as handle_Type reads, tells is read as an address: 'db_c.a_a_db.pgsize' of the above. Else
   -- "", as of a pointer to a function which passes the type as an address.

   function standard_Header (Line : in String) return String;
   --
   -- The header of the C or C++ library, with its '<>', which the Line, a note of gcc, tells
   -- declares a name which is used without including it: '<map>' of "note: 'std::map' is
   -- defined in header '<map>'; this is probably fixable by adding '#include <map>'". Else "".

   function standard_Name   (Line : in String) return String;
   --
   -- The name which such a note is of, as 'std::map', else "".

   function missing_Header (Lines : in String) return String;
   --
   -- The header which gcc tells, in the Lines, that it stops at, as it does not find it
   -- ('farmhash.h' of "fingerprint.h:31:10: fatal error: farmhash.h: No such file or
   -- directory"), else "".

   function left_Body      (Message : in String) return String;
   --
   -- The file of the body which GNAT tells, in the Message, that its spec allows none, as it
   -- names it ('out/geo_c-circle.adb' of "out/geo_c-circle.adb:4:01: error: spec of this
   -- package does not allow a body"), else "": one which an earlier run of swig4ada wrote
   -- with '-thicken', beside a spec which a run without it wrote.

   function missing_Count  (Errors : in String) return Natural;
   --
   -- Of the symbols which the Errors tell are missing, each once.

   function is_Error       (Line   : in String) return Boolean;
   --
   -- Whether the Line, one of the Errors, tells of an error, of a missing symbol, or of a
   -- library which the linker can not find.

   function check_Folder return String;
   --
   -- A folder for the project and what the compilers write, of this process alone.

   function platform_Macros return Header.Definition_Map;
   --
   -- Those which gcc, which compiles the wrapper, defines of the platform, each to its
   -- definition ('__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__'): of its data, as the order of its
   -- bytes, the size of a type ('__SIZEOF_POINTER__') or the largest of one ('__INT_MAX__'), of
   -- its system ('__linux__') and of its processor ('__x86_64__'). Not those of the compiler
   -- ('__GNUC__'), of the language ('__cplusplus', '__cpp_exceptions') or of its options
   -- ('__OPTIMIZE__'), which turn on syntax that swig4ada may not parse, nor one which does not
   -- begin with '_' ('linux'), which would take the place of any word so spelled. gcc is asked
   -- once, as they are the same in C and C++; there are none where it can not be run.

   function layout_Macros return Header.Definition_Map;
   --
   -- Those of the platform_Macros which tell of its data, as a header may lay out its types by
   -- them: the order of its bytes ('__BYTE_ORDER__'), the size of a type ('__SIZEOF_LONG__',
   -- '__LP64__'), or the largest or least of an integer type ('__INT_MAX__'). Not the size of
   -- a type which swig4ada does not parse ('__SIZEOF_INT128__', of '__int128'), as a header
   -- tests it to use the type, nor the limits of a floating type, whose values have suffixes
   -- which it does not parse ('3.40282346638528859811704183484516925e+38F32').

   function swig_platform_Macros (is_CPP : in Boolean := False;   Standard : in String := "") return Header.Definition_Map;
   --
   -- Those which swig4ada defines where it is given '-platform-macros', in a module of C++
   -- where is_CPP, under the Standard ('c++20', as '-std=c++20' names it, else none), each to
   -- its definition ('__SIZEOF_LONG__ 8'): of the data, the system and the processor of the
   -- platform on which it was built, and the limits of <limits.h> and <stdint.h> ('INT_MAX'),
   -- and their constants ('UINT64_C'). It is asked of each which gcc defines with those two
   -- included, under the Standard, by what its preprocessor makes of the name ('-E', which
   -- leaves one that it does not define as it is), once for each language and standard, and
   -- swig4ada of the PATH and time of it; there are none where it can not be run.

   function swig_compiler_Macros (is_CPP     : in Boolean;
                                  Standard   : in String  := "";
                                  Exceptions : in Boolean := False) return Header.Definition_Map;
   --
   -- Those which swig4ada defines where it is given '-compiler-macros', in a module of C++
   -- where is_CPP, under the Standard, each to its definition, asked alike: those of
   -- swig_platform_Macros, and those by which gcc tells what it is ('__GNUC__ 14',
   -- '__VERSION__', and in C++ '__GNUG__', '_GNU_SOURCE', '__cpp_rtti' and the like), as
   -- swig4ada then sees what a header has for gcc alone. Some differ by the standard, as gcc's
   -- do: '__cpp_if_constexpr' is defined from C++17, which boost's config/compiler/gcc.hpp
   -- tests. In C++, those of the C++ library which swig4ada defines ahead of the interface
   -- file (since a8b67151), as the wrapper includes <new>, <utility> and the like ahead of its
   -- code ('__cpp_lib_launder'), which g++ defines with <version> included, are asked too,
   -- and with Exceptions, as '-cpp-exceptions' gives them, so that its wrapper includes
   -- <stdexcept> and four more, those of these too ('__cpp_lib_string_view' of C++17: 31
   -- macros of the library rather than 21). There are none where it knows it not, as an older
   -- swig4ada, which stops at it.

   function class_Filters return Header.Name_Set;
   --
   -- The numbers of the warnings of a class which swig4ada turns off by a '%warnfilter' of the
   -- class which they name, as it does since 352cecb8 (its release 1.1.0): "864", of a virtual
   -- function which C++ may call still by the table of a base which no type of Ada replaces,
   -- and "861", of the constructors which a pure such function loses ("Unable to bind the
   -- constructors of class ..."). Before, it kept them with the filter of the member which it
   -- had bound last, so that none did, though its release 1.0.0 gives that 861 in the same
   -- words. It is asked by a run on a probe of a class of each, with its filter, once for
   -- swig4ada of the PATH and time of it; there are none where the run fails.

   function library_Macros (Names       : in Header.Name_Set;
                            CPP_Version : in Positive;
                            Folders     : in Header.Name_Set) return Header.Library_Map;
   --
   -- Those of the Names which are headers of the compiler's C++ library, each to the macros which
   -- swig4ada, given '-compiler-macros', defines at an '#include' of it (since a8b67151), under
   -- the standard of the CPP_Version (201703 of C++17), which are those that g++ has once it
   -- has read the header alone ('__cpp_lib_chrono 201907L' of <chrono>, under C++20), and,
   -- since 47c0f533, those of the library's own which it does not define from the start
   -- ('_GLIBCXX_CHRONO 1', its guard), as Header.Library_Function gives them; but none where one
   -- of the Folders, of '-I', has a file of its name, which swig4ada then finds in its place.
   -- swig4ada is asked by its preprocessor ('-E') of each name not yet asked, at once, once for
   -- each standard, and again where its program changes: of the macros which g++ defines with
   -- <version> included, under the standard, and, where swig4ada defines '__GLIBCXX__' from the
   -- start, of those of the library's own which the files of the headers asked define in their
   -- own text, less those which it defines from the start; none are of the library where it
   -- knows it not, as an older swig4ada. Only a name of a file of the folders of the library in
   -- which g++ looks is asked, as swig4ada's table is of those files.

   function query_Answers (Questions : in Header.Name_Set;
                           is_CPP    : in Boolean;
                           Version   : in Natural) return Header.Answer_Map;
   --
   -- What swig4ada answers of the Questions which a header asks by its operators, as
   -- Header.Query_Function gives them ('__has_cpp_attribute (nodiscard)' and 'defined
   -- (__has_include)'), in C++ where is_CPP, else in C, under the standard of the Version:
   -- swig4ada is asked by its preprocessor ('-E'), with '-compiler-macros', so that it defines
   -- gcc's own, of each question not yet asked under the standard, at once, and again where its
   -- program changes, as the value of each digit of its answer, as it answers them only within a
   -- condition. None where it stops, nor one whose answer is beyond 999,999 or less than 0.

   function compiler_Options (is_CPP : in Boolean) return String;
   --
   -- The options which give swig4ada the macros of the compiler of the wrapper, in a module of
   -- C++ where is_CPP: '-compiler-macros', with a '-D' of each of the macros of the version of
   -- the gcc which compiles it ('__GNUC__', '__GNUC_MINOR__', '__GNUC_PATCHLEVEL__') which
   -- swig4ada defines otherwise, as it defines those of the gcc which built it:
   -- '-compiler-macros -D__GNUC__=16 -D__GNUC_MINOR__=2 -D__GNUC_PATCHLEVEL__=1'. "" where
   -- swig4ada knows it not (swig_compiler_Macros). gcc is asked once.

   function platform_Definitions (Output : in String) return Header.Definition_Map;
   --
   -- Those which the Output of swig4ada's preprocessor tells, as swig_platform_Macros asks it:
   -- of each line '@@ "NAME" @ EXPANSION' whose expansion is not the name, 'NAME EXPANSION'.

   function search_Folders (is_CPP : in Boolean) return Filenames.Vector;
   --
   -- Those in which gcc, or g++ where is_CPP, looks for a header ('#include <...>'), as it tells
   -- them ('-v'), each as an absolute name. It is asked once of each; there are none where it
   -- can not be run.

   function Words_of (Options : in String) return Filenames.Vector;
   --
   -- The arguments of the Options, as swig4ada, or the linker, is given them.

   function library_Folders return Filenames.Vector;
   --
   -- Those in which gcc looks for a library, as it tells them ('-print-search-dirs'), with those
   -- of LIBRARY_PATH; asked once of each such path.

   function library_File (Name : in String;   Folders : in Filenames.Vector) return String;
   --
   -- The shared library which the linker takes for '-l' and the Name, as libxml2.so of '-lxml2':
   -- in the Folders ('-L'), else in those in which gcc looks, as it tells them
   -- ('-print-search-dirs'), with those of LIBRARY_PATH, once of each such path; else "".

   function own_Names (is_CPP : in Boolean) return Header.Name_Set;
   --
   -- The names of the macros which gcc, or g++ where is_CPP, defines of itself, with no header
   -- included: of the compiler ('__GNUC__'), the language ('__cplusplus'), its options
   -- ('__OPTIMIZE__') and the platform ('__x86_64__'). gcc is asked once of each language;
   -- there are none where it can not be run.

   function own_Version (is_CPP : in Boolean) return Natural;
   --
   -- The version of the standard of the language which gcc, or g++ where is_CPP, compiles with
   -- where it is given none, as it defines it of itself ('__STDC_VERSION__' or '__cplusplus':
   -- 202311 and 202002 of gcc 16), asked as own_Names is; 0 where it defines none.

   function library_Names (is_CPP : in Boolean) return Header.Name_Set;
   --
   -- The names of the macros which gcc, or g++ where is_CPP, defines after the headers of the
   -- C library, and of the C++ library where is_CPP, which most use, as '<stddef.h>' and
   -- '<string>' ('NULL', 'EOF', 'INT_MAX'), with its own. gcc is asked once of each language;
   -- there are none where it can not be run.

   function limit_Names return Header.Name_Set;
   --
   -- The names of the macros which C's <stdint.h> and <limits.h>, and POSIX's <unistd.h>,
   -- define, as gcc and the C library define them under a standard of C and of POSIX, as
   -- 'PATH_MAX' (not GNU's, as 'LONG_LONG_MAX'), but not those which their bodies name
   -- ('__INT64_C'): the largest and least values of the types ('UINT32_MAX', 'CHAR_BIT'), the
   -- macros of their constants ('UINT32_C'), the limits of the system ('PATH_MAX', 'NAME_MAX'),
   -- and the options of POSIX ('_POSIX_THREADS', '_POSIX_TIMERS', not its features, as
   -- '_POSIX_C_SOURCE'); and those of <float.h> which are whole numbers ('FLT_RADIX',
   -- 'DBL_MANT_DIG'), not the values of a floating type ('FLT_MAX'), which no '#if' can test,
   -- and whose suffixes swig4ada may not parse. gcc is asked once, as they are the same in C
   -- and C++; there are none where it can not be run.

   function included_Macros (Includes : in Filenames.Vector;
                             is_CPP   : in Boolean;
                             Options  : in String;
                             as_GNU   : in Boolean          := True;
                             Undoing  : in Filenames.Vector := []) return Header.Definition_Map;
   --
   -- Those which gcc, or g++ where is_CPP, defines after the Includes, each of a header which
   -- an '#include' names between '<' and '>' ('stdint.h'), which it looks for in the '-I'
   -- folders of the Options, with their '-D' and '-U' macros, and then in its own, each to
   -- its definition. One which it does not find is passed over; there are none where it can
   -- not be run. One which one of them includes and it does not find (TensorFlow's
   -- tsl/platform/fingerprint.h includes '<farmhash.h>') is read as an empty file, as gcc would
   -- else stop there, as it does for one which is absolute or goes up a folder, and then they
   -- are those which it has defined by then.
   -- Where not as_GNU, it is asked as a compiler which is not GNU C, as swig4ada is without
   -- '-compiler-macros': without its own macros ('__GNUC__', '__GNUG__'), nor the '-D' of the
   -- Options which define them, and with none of its attributes and builtins, as
   -- '__has_attribute' and '__has_builtin' tell. GLib then defines its cleanups as nothing
   -- ('G_DEFINE_AUTOPTR_CLEANUP_FUNC'), rather than as functions which free by an attribute,
   -- as spa does its own. Each of the Undoing, the names of includes which but undefine macros
   -- ('upb/port/undef.inc'), is read as an empty file, which gcc finds ahead of the other, as
   -- a draft does not follow it, and each header of upb's which gcc reads includes it after its
   -- declarations, which use the macros of port/def.inc ('UPB_INLINE'); but not one which is
   -- absolute or goes up a folder.

   function wrapper_Macros  (Filename : in String;   Options : in String) return Header.Definition_Map;
   --
   -- Those which gcc, or g++, defines at the end of the wrapper which swig4ada wrote for the
   -- interface file, given the Options as Compile gives them, each to its definition, by its
   -- name, but those which it defines so after the usual headers of the C library alone, given
   -- the same: glibc's features.h defines _DEFAULT_SOURCE, and _LARGEFILE64_SOURCE where
   -- _GNU_SOURCE is given. None where it can not be run.

   function unknown_Names (Headers  : in     Filenames.Vector;
                           Options  : in     String;
                           Stops    :    out Header.Name_Set;
                           Standard :    out Header.Definition_Map) return Header.Name_Set;
   --
   -- Those which gcc tells that it does not know, as it compiles in C the Headers, each by its
   -- absolute name, in turn, with the '-I' folders and the '-D' and '-U' macros of the
   -- Options: of a type ("unknown type name 'CARD8'"), or of a value in a declaration ("'N'
   -- undeclared here"), as a header may use what another declares without including it; and a
   -- macro which it does not know at the start of a declaration, which it reads as one: the name alone on its line ahead
   -- of what gcc expects a ';' before (Xfuncproto.h's _XFUNCPROTOBEGIN, which Xaw3d's XawInit.h
   -- uses, or fann.h's FANN_EXTERNAL, ahead of 'void'), and one with its arguments, which it
   -- reads as a function without a type ("type defaults to 'int' in declaration of
   -- 'DEFINE_TYPE'", of z3_macros.h, which z3_api.h uses), or, where the name of a function is,
   -- as a function which returns one ("'F77_GLOBAL' declared as function returning a function",
   -- of cblas_mangling.h, which cblas_f77.h uses). The Stops are its fatal errors
   -- ("php.h: No such file or directory"), after which it tells of nothing. Of each name which
   -- gcc tells that a header of the C library declares ("'uint64_t' is defined in header
   -- '<stdint.h>'"), of those and of the 'NULL' of the body of a function too, the Standard has
   -- that header, by the name ('stdint.h'). There are none of any where it can not be run.

   function unknown_Names (Headers : in     Filenames.Vector;
                           Options : in     String;
                           Stops   :    out Header.Name_Set) return Header.Name_Set;
   --
   -- As above, without the Standard.

   function syntax_Errors (Headers : in     Filenames.Vector;
                           Options : in     String;
                           Stops   :    out Header.Name_Set) return Natural;
   --
   -- How many errors g++ tells of, as it compiles in C++ the Headers, each by its absolute name,
   -- in turn, with the '-I' folders, the '-D' and '-U' macros and the standard of the Options,
   -- but that of GNU, as the wrapper is compiled. The Stops are its fatal errors, as of
   -- unknown_Names. None where it can not be run.


end swig4ada_GUI.Compiler;
