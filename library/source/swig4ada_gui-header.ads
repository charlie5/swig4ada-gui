with
     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.indefinite_ordered_Sets,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Header
--
-- Finds what must be known of a C or C++ header, to write an interface file for it. The
-- header is only looked over, not compiled, so these are but the likeliest answers.
--
is
   package Name_Sets is new ada.Containers.indefinite_ordered_Sets (String);
   subtype Name_Set  is     Name_Sets.Set;

   -- Of the name of a macro to its definition, the rest of its '#define': 'LZMA_H_INTERNAL 1'.
   --
   package Definition_Maps is new ada.Containers.indefinite_ordered_Maps (String, String);
   subtype Definition_Map  is     Definition_Maps.Map;

   -- Of a name to others, each after a blank, as the macros whose bodies name it: 'G_TYPE_CHECK_INSTANCE_CAST' to ' CLUTTER_ACTOR'.
   --
   package Names_Maps is new ada.Containers.indefinite_ordered_Maps (String, ada.Strings.unbounded.unbounded_String,
                                                                      "=" => ada.Strings.unbounded."=");
   subtype Names_Map  is     Names_Maps.Map;

   -- Of the number of a line to names, as those which the conditions around it test.
   --
   package line_Name_Maps is new ada.Containers.indefinite_ordered_Maps (Positive, Name_Set, "=" => Name_Sets."=");
   subtype line_Name_Map  is     line_Name_Maps.Map;

   -- Of the name of a macro to the number of an include.
   --
   package Place_Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);


   type Include is
      record
         Name        : ada.Strings.unbounded.unbounded_String;     -- "" where it is computed and what it names is not yet known (Macro).
         is_Quoted   : Boolean;     -- As "foo.h", rather than <foo.h>.
         is_Doubtful : Boolean;     -- It is made only on some condition, which is likely to be False: not where it is but that a macro
                                    -- is defined, which the header has defined by then; and so is one within a part for C++ alone.
         is_Late     : Boolean;     -- Most of the declarations of the header come before it.

         in_Declaration : Boolean;     -- It is within the braces of a declaration, so is a part of it, as LLVM's Attributes.inc is of 'enum AttrKind',
                                       -- not those of 'extern "C"' nor of a namespace.

         Scope : ada.Strings.unbounded.unbounded_String;     -- The namespaces which it is within, as 'clang::diag', so that what it declares is
                                                             -- of them, as clang's Attrs.inc, which Attr.h includes within 'namespace clang {';
                                                             -- else "", as where one of them has no name.

         hiding_Macros : ada.Strings.unbounded.unbounded_String;     -- Those whose definition hides it, as of '#ifndef FOO', or the '#else'
                                                                     -- of '#ifdef FOO', each after a blank, and a blank after the last (hides).

         needed_Macro : ada.Strings.unbounded.unbounded_String;     -- Where it is doubtful but for whether a macro is defined, as within '#ifdef FOO',
                                                                     -- or after the '#else' of '#ifndef FOO', that macro, else "", or several, any of
                                                                     -- which will do, each after a blank but the first ('A B', of '#if defined (A) ||
                                                                     -- defined (B)'), as needed_Names gives them.

         value_Condition : ada.Strings.unbounded.unbounded_String;     -- Where it is doubtful for parts of which more than whether a macro is
                                                                        -- defined decides one, or for parts for a language, the conditions of
                                                                        -- those parts ('(LIMIT == 256)'), with those of the parts ahead of an
                                                                        -- '#elif' or '#else' negated ('!(LIMIT == 256) && (LIMIT == 512)'),
                                                                        -- between '&&', else "" (is_Likely).

         prior_Condition : ada.Strings.unbounded.unbounded_String;     -- Where it is within a part which is taken for one that swig4ada sees,
                                                                        -- after other parts of its '#if' (an '#elif' or '#else'), the condition
                                                                        -- under which it is that part ('!((X))' of the '#else' of '#if X'), with
                                                                        -- that of each such part which it is within, between '&&', else ""
                                                                        -- (is_Unseen).

         Line : Natural := 0;     -- The number of its line in the header.

         Macro : ada.Strings.unbounded.unbounded_String;     -- Where it is computed, as boost/config.hpp's '#include BOOST_PLATFORM_CONFIG', the macro
      end record;                                             -- which names the header, else "".

   package Include_Vectors is new ada.Containers.Vectors (Positive, Include);
   subtype Include_Vector  is     Include_Vectors.Vector;

   function hides (Macro : in String;   the_Include : in Include) return Boolean;
   --
   -- Whether a definition of the Macro hides the Include (hiding_Macros).

   function needed_Names (the_Include : in Include) return Name_Set;
   --
   -- The macros of its needed_Macro, any of which makes the Include likely.

   function hiding_Names (the_Include : in Include) return Name_Set;
   --
   -- The macros of its hiding_Macros, any of whose definition hides the Include.


   -- A definition of a macro which a header has ahead of some of its includes (given_Macros).
   --
   type given_Definition is
      record
         Text  : ada.Strings.unbounded.unbounded_String;     -- The rest of its '#define'.
         First : Positive;                                   -- The first of the includes, by their numbers,
         Last  : Positive;                                   -- and the last.
      end record;

   package given_Definition_Vectors is new ada.Containers.Vectors (Positive, given_Definition);
   package given_Definition_Maps    is new ada.Containers.indefinite_ordered_Maps (String, given_Definition_Vectors.Vector,
                                                                                    "=" => given_Definition_Vectors."=");


   type Item is
      record
         Includes        : Include_Vector;       -- In the order of the header.

         Names           : Name_Set;             -- The identifiers of the code and of the bodies of macros,
         body_Names      : Name_Set;             -- those of them which are only in such bodies, of macros which its code does not expand,
         inner_Names     : Name_Set;             -- and those which are only within the bodies of functions, which swig4ada passes over,
         expanded_Names  : Name_Set;             -- and those which are only in the bodies of macros which its code expands, or their bodies, and so on,
         body_Users      : Names_Map;            -- and of each of the body_Names, the macros whose bodies name it.
         tested_Names    : Name_Set;             -- and those of the conditions, such as that of an '#if'.
         standard_Names  : Name_Set;             -- 'string' where the code has 'std::string'.
         Macros          : Name_Set;
         undone_Macros   : Name_Set;             -- Those which are undefined, in any part, as X11's randrproto.h does its Atom at its end.
         function_Macros : Name_Set;             -- Those which are defined with parameters, in any part, as tcl.h's 'Tcl_DumpActiveMemory(x)',
         calling_Macros  : Name_Set;             -- and of them, those whose body names it, as a call of the function which it hides, as HDF5's H5Gcreate_async, or is empty,
         called_Heads    : Names_Map;            -- and of each, the names of the calls which its bodies begin with, as _CCCL_PRAGMA of thrust's THRUST_COMP_DEPR_IMPL.
         empty_Macros    : Name_Set;             -- Those which are defined as nothing, but not as something outside any doubtful part (boost's BOOST_RETHROW),
         sure_Macros     : Name_Set;             -- and those which are defined, and not undefined after, outside any doubtful part or one for C alone,
         outright_Macros : Name_Set;             -- and those which are so defined, though they may be undefined after, as the helpers of X-macros.
         sure_Hiding     : Definition_Map;       -- Of each defined in a part which a macro hides (not its guard), those, and a '?' for more (hiding_Names, is_Plain).
         sure_Values     : Definition_Map;       -- Of the sure_Macros without parameters, each to its latest definition outside any doubtful part ('LIMIT 256').
         handed_Macros   : Place_Maps.Map;       -- Of the sure_Macros whose latest such definition is ahead of an include, each to the first include after it.
         borrowed_Names  : Name_Set;             -- Those which its code reaches, by its macros' bodies too, ahead of its first '#undef' of them where swig4ada sees that (tk.h's TCL_STORAGE_CLASS).

         deciding_Names    : Name_Set;                      -- Those of the tested_Names which decide whether more than includes are seen.
         given_Definitions : given_Definition_Maps.Map;     -- Of each macro which is defined ahead of an include, its definitions (given_Macros).

         is_CPP          : Boolean := False;     -- A C header may have parts for C++ alone, which do not count.
         is_Bare         : Boolean := False;     -- It declares nothing, so is there for what it includes.
         has_Structures   : Boolean := False;     -- It defines a structure, union or class,
         has_Enumerations : Boolean := False;     -- or an enumeration with a name, by its tag or a typedef.
         has_Errors       : Boolean := False;     -- It has an '#error', in any part,
         erring_Names     : Name_Set;             -- and of each, the macros which the parts that it is within need defined not to see it,
         erring_Tests     : line_Name_Map;        -- and of each, by its line, every name which the conditions of those parts test ('#if GLIB_SIZEOF_VOID_P == 8').
         layout_Tests     : Name_Set;             -- Every name but 'defined' which the conditions of the parts within the braces of a structure, a union or a class test,
         layout_Pairs     : Name_Set;             -- and of those, each two which such a condition compares with each other, a blank between ('__BYTE_ORDER __BIG_ENDIAN').
         call_Tests       : Names_Map;            -- Of each name which the condition of an '#if' or '#elif' calls with arguments, but 'defined' and gcc's operators, every name which those conditions test ('KERNEL_VERSION LINUX_VERSION_CODE ').
         is_Undoing       : Boolean := False;     -- It but undefines macros, as upb's port/undef.inc does those of port/def.inc.
         --
         -- Each of the next three keeps each name, or group, with the macros of where it is (may_See): those whose definition hides it,
         -- each after a blank, as of '#ifndef FOO' (hidden_By), and, of each doubtful part which it is within, after a '|', those any
         -- of whose definition it needs (" FOO | A B"); or none, where it is in several places which differ.
         --
         odd_Names        : Definition_Map;       -- Those where only a macro may be, as glib's 'G_GNUC_PURE' after the ')' of parameters,
         odd_Groups       : Definition_Map;       -- and two or three in a row, as "UPB_INLINE size_t f", one of which is one,
         called_Names     : Definition_Map;       -- and those whose arguments begin a declaration outside a class, as 'G_DEFINE_AUTOPTR_CLEANUP_FUNC (T, f)', or an enumerator, or end one ('f (x) G_GNUC_PRINTF (1, 2);'),
         attribute_Names  : Definition_Map;       -- and those between the name of an alias and its '=', where only an attribute may be, with "(...)" of arguments.
      end record;

   function to_Header (Text : in String) return Item;

   function hiding_Names (the_Header : in Item;   Macro : in String) return Name_Set;
   --
   -- The macros whose definition hides that of the Macro, one of the sure_Macros of the header,
   -- as 'A' does that of 'B' in '#if !defined (A)' / '#define B' / '#endif' (sure_Hiding).

   function is_Plain (the_Header : in Item;   Macro : in String) return Boolean;
   --
   -- Whether nothing but whether macros are defined decides the definition of the Macro, one of
   -- the sure_Macros of the header: not where a part which it is within is taken as likely for
   -- a condition which begins with a '!', as '#if !defined (A) && B'.


   function Names_of (Text : in String) return Name_Set;
   --
   -- The words of the Text, as of 'A B C'.

   function is_Keyword (Word : in String) return Boolean;
   --
   -- Whether the Word is a keyword of C, C++ or gcc ('sizeof', '__attribute__').

   procedure add_Odd (Name : in String;   Where : in String;   To : in out Definition_Map);
   --
   -- Adds the odd Name (Item.odd_Names), or group, with the macros of Where it is, but none where
   -- To has it with others, as it may then be seen where the one or the other is.

   function may_See (Where : in String;   Ahead : in Name_Set;   Defined : in Name_Set) return Boolean;
   --
   -- Whether swig4ada may see an odd name (Item.odd_Names), or group, Where it is, as its macros
   -- have it, where the Ahead macros may be defined ahead of its header, and the Defined in the
   -- headers: not where one of the Ahead hides it, as upb's 'Error, UINTPTR_MAX is undefined'
   -- within '#ifndef UINTPTR_MAX', nor where it needs some of which none is either, as LLVM's
   -- '__int64' within '#ifdef _MSC_VER'.


   function given_Macros (the_Header : in Item;   Include : in Positive;
                                                   Names   : in Name_Set) return Definition_Map;
   --
   -- Those of the Names which the header has defined ahead of its Include, by its number, and
   -- not undefined, in the parts which that is within, each to its definition, as libxml2's
   -- parser.h defines XML_TREE_INTERNALS just ahead of its include of tree.h. A definition in a
   -- part which has ended, or in one before an '#elif' or '#else', is not, as it may not have
   -- been made; but for that of the macro which but whether it is not defined decides the part
   -- of, as of '#ifndef A', or the '#else' of '#ifdef A', which is defined after it either way:
   -- cogl.h defines __COGL_H_INSIDE__ within '#ifndef __COGL_H_INSIDE__', ahead of its includes;
   -- and for that of a macro which each part of an '#if' with an '#else' defines, which is then
   -- defined after its '#endif' either way, as the part which is taken for seen defines it: boost
   -- fusion's vector.hpp defines BOOST_FUSION_VECTOR_CTOR_HELPER in both parts of '#if
   -- BOOST_WORKAROUND (BOOST_MSVC, <= 1600)', ahead of its include of the file which uses it.

   function given_Macros (the_Header : in Item;   Include : in Positive) return Definition_Map;
   --
   -- All which the header has defined ahead of its Include, as above.


   ------------
   --- As seen
   --

   -- Of the name of a header of the compiler's C++ library, as an '#include' gives it ('chrono'),
   -- to the macros which swig4ada defines where it comes to an '#include' of it, each to its
   -- definition ('__cpp_lib_chrono 201907L'), none where a folder of '-I' has a file of its name.
   --
   package Library_Maps is new ada.Containers.indefinite_ordered_Maps (String, Definition_Map, "=" => Definition_Maps."=");
   subtype Library_Map  is     Library_Maps.Map;

   -- Those of the Names which are headers of the library, as Library_Map has them, under the
   -- standard of the CPP_Version (201703 of C++17), where the Folders are those of '-I'.
   --
   type Library_Function is access function (Names       : in Name_Set;
                                             CPP_Version : in Positive;
                                             Folders     : in Name_Set) return Library_Map;

   -- Of each question which a header asks by an operator which swig4ada answers, as the compiler
   -- of the wrapper does (since 54040ba4), as '__has_cpp_attribute (nodiscard)' and
   -- '__has_builtin (__builtin_expect)': the operator's name, a blank, and its brackets with what
   -- they hold without blanks; and 'defined (__has_include)', of whether swig4ada knows them at
   -- all. Each to what swig4ada answers.
   --
   package Answer_Maps is new ada.Containers.indefinite_ordered_Maps (String, Long_Long_Integer);
   subtype Answer_Map  is     Answer_Maps.Map;

   -- What swig4ada answers of the Questions, in a module of C++ where is_CPP, else of C, under the
   -- standard of the Version (of '__cplusplus', or of '__STDC_VERSION__', which is 0 for C90),
   -- as the compiler which it was built with answers them: none of one which it was not asked.
   --
   type Query_Function is access function (Questions : in Name_Set;
                                           is_CPP    : in Boolean;
                                           Version   : in Natural) return Answer_Map;

   type Known_Macros is
      record
         Names       : Name_Set;                -- Those which may be defined ahead of a header, as swig4ada reads it,
         is_Whole    : Boolean  := False;       -- and whether they are all of them, so that no other is.
         CPP_Version : Positive := 199711;      -- The value of '__cplusplus' in a module of C++, which '-std=c++11' and the like change,
         C_Version   : Natural  := 0;           -- and that of '__STDC_VERSION__' in one of C, which '-std=c99' and the like define, else 0.
         Predefined  : Definition_Map;          -- Those which swig4ada defines of itself where '-platform-macros' has it, each to its definition, which are among the Names too.
         Undefined   : Name_Set;                -- Those of its own which are undefined ahead of the header, as 'SWIG' by a draft, which are then not defined.
         Library     : Library_Function;        -- Where swig4ada defines the macros of the compiler's C++ library ('-compiler-macros', in C++), those of its headers (Compiler.library_Macros),
         Taken_away  : Name_Set;                -- less those which a '-U' takes away, as it then does not define them (since fb7e21e0), though g++ does,
         Folders     : Name_Set;                -- and the folders of '-I', where a file of the name of one of them is read in its place.
         Queries     : Query_Function;          -- What swig4ada answers of the questions which a header asks by its operators (Compiler.query_Answers).
         Home        : ada.Strings.unbounded.unbounded_String;     -- The folder of the header, where swig4ada looks for the file which '__has_include' asks of, ahead of the Folders, else "".
      end record;

   function at_Home (Ahead : in Known_Macros;   Filename : in String) return Known_Macros;
   --
   -- The Ahead of the header of the Filename, whose folder is their Home.

   function asks_Home (Of_It : in Item;   Ahead : in Known_Macros) return Boolean;
   --
   -- Whether the reading of the header may turn on its Home (at_Home): where it asks
   -- '__has_include' or '__has_include_next', or includes a file by a quoted name and swig4ada
   -- defines the macros of the compiler's C++ library, as the Ahead have it. Else a reading
   -- need not be given it, as to copy the Ahead for each header read made boost geometry's
   -- drafts take 20% longer.

   function is_Likely (the_Include : in Include;   Values   : in Definition_Map;
                                                   is_CPP   : in Boolean;
                                                   Asking   : in Known_Macros;
                                                   Includer : in String) return Boolean;
   --
   -- Whether swig4ada is sure to take the value_Condition of the Include for true, where the
   -- macros of the Values are defined so, as as_Seen works it out: boost's auto_rec.hpp
   -- includes limits/auto_rec_256.hpp within '#if BOOST_PP_LIMIT_MAG == 256', which its
   -- config/limits.hpp defines as 256. A name which the Values have not may be defined, so
   -- a condition which turns on one is not. Where the condition asks by an operator, as
   -- '__has_include ("x.h")', it is answered as as_Seen answers it, by the Queries, the
   -- Library, the Folders and the standards of the Asking, with '__GNUC__' where their
   -- Predefined have it, as for gcc's own operators, and the folder of the header of the
   -- Includer for their Home.

   function is_Unseen (the_Include : in Include;   Values   : in Definition_Map;
                                                   is_CPP   : in Boolean;
                                                   Asking   : in Known_Macros;
                                                   Includer : in String) return Boolean;
   --
   -- Whether swig4ada is sure to take the prior_Condition of the Include for false, where the
   -- macros of the Values are defined so, whatever the others, so that no reader sees it: boost
   -- parser's tuple.hpp includes boost/hana.hpp in the '#else' of '#if BOOST_PARSER_USE_STD_TUPLE',
   -- which its config.hpp defines as 1, but where BOOST_PARSER_USE_HANA_TUPLE is defined, which
   -- only its part for Doxygen does. An operator is answered as for is_Likely.

   function as_Seen (Text : in String;   is_CPP : in Boolean;
                                         Ahead  : in Known_Macros) return String;
   --
   -- The Text of a header less its comments (without_Comments), and less each line which
   -- swig4ada does not see as it reads the header, in a module of C++ where is_CPP: that of a
   -- part whose condition is false, as of '#ifdef _WIN32', or of an '#elif' or '#else' after a
   -- part which is seen, which is made blank, so that the lines keep their places.
   --
   -- A macro is defined where swig4ada defines it ('SWIG', '__STDC__', '__cplusplus' and
   -- '__STDC_VERSION__', each of its value, and the Predefined, as '__SIZEOF_LONG__ 8' of
   -- '-platform-macros'), or the header does ahead of the condition, and is not where the
   -- header has undefined it, or where the Ahead are whole and have it not, as swig4ada takes a
   -- name which it does not know for 0. Else it may be, and its value is not known, so a part
   -- which turns on that is kept, as is one whose condition is not read. One without
   -- parameters which the header defines where swig4ada is sure to see it has the value of its
   -- body, as gtest's '#define GTEST_INTERNAL_CPLUSPLUS_LANG __cplusplus'. A condition is
   -- worked out as swig4ada works it out, which is as gcc does, with the conditional and comma
   -- operators, and the value which gcc gives a character constant, but for a number which is
   -- too large (beyond 2 ** 61). One which swig4ada can not work out is false, as it is to
   -- swig4ada (its warning 202): one with a string, or a macro of parameters which is not
   -- defined. A name of swig4ada's own ('SWIG...') may be defined in any case, as its library
   -- files, which are not read, define many.
   --
   -- Where the Ahead have the Queries, and swig4ada answers them, the operators by which a
   -- header asks the compiler what it has are defined, as swig4ada defines them since 54040ba4:
   -- '__has_include', '__has_include_next', '__has_cpp_attribute' and '__has_c_attribute'
   -- always, and gcc's own, '__has_attribute', '__has_builtin', '__has_feature' and
   -- '__has_extension', where '__GNUC__' is ('-compiler-macros'), but where the header defines
   -- or undefines a macro of the name, which takes its place; and in a condition each gives what
   -- swig4ada answers. Of '__has_include (<x.h>)', whether a file of the name is beside the
   -- header (in the Home) or in the Folders, as swig4ada looks there, else 0 of a name in angle
   -- brackets, though swig4ada looks in the folder of the interface file too, which is not
   -- known here, and of one in quotes, which may be of a file there, a value which is not known;
   -- of '__has_include_next', one which is not known where a folder has the file. The others
   -- give what the Queries tell, of the language and the standard of the Ahead.
   --
   -- Where the Ahead have the Library, and '__GNUC__' is defined, as '-compiler-macros' defines
   -- it, in C++, an '#include <x>' which is seen, of a header of the compiler's C++ library,
   -- defines the macros which swig4ada defines there, which g++ has once it has read that header
   -- ('__cpp_lib_chrono' of <chrono>, of the standard), but those which are defined already, as
   -- swig4ada does since a8b67151, as it reads no header of the library; also by a macro whose
   -- body, where it is sure, is but such a name ('#include HEADER'). And '__has_include (<x>)'
   -- of such a header is true, found or not. So too of a quoted name ('#include "chrono"'),
   -- where neither the Home nor the Folders have a file of it, which swig4ada would read in its
   -- place.

   type Unseen_Line is
      record
         Part   : Natural := 0;     -- The line of the directive which begins the part that swig4ada does not see, which a line is within, else 0,
         Opened : Natural := 0;     -- and that of the '#if' of the part, which is another where the part is of an '#elif' or '#else'.
      end record;

   type Unseen_Lines is array (Positive range <>) of Unseen_Line;

   function unseen_Parts (Text : in String;   is_CPP : in Boolean;
                                              Ahead  : in Known_Macros) return Unseen_Lines;
   --
   -- Of each line of the Text, by its number, the part which swig4ada does not see, as as_Seen
   -- has it, that the line is within: the outermost, where such parts are within each other,
   -- but not one which it may see, as one which turns on a value which is not known. A
   -- directive which begins or ends a part ('#if', '#elif', '#else', '#endif' and the like) is
   -- within the parts around that, and a line which goes on from one which ends in a backslash
   -- is within those which that one is.

   function doubtful_Parts (Text : in String;   is_CPP : in Boolean;
                                                Ahead  : in Known_Macros) return Unseen_Lines;
   --
   -- As unseen_Parts, but of the parts which swig4ada may not see too, as one which turns on
   -- a macro which may or may not be defined Ahead: the outermost which it is not sure to see.

   type Reading (Lines : Natural) is
      record
         Unseen   : Unseen_Lines (1 .. Lines);     -- As unseen_Parts has them,
         Doubtful : Unseen_Lines (1 .. Lines);     -- and doubtful_Parts.
         Values   : Definition_Map;                -- Of each macro which swig4ada is sure of at the end of the text, but those of the Ahead which it leaves as they were, its definition ('X 1'), or "" where it is undefined,
         Unsure   : Name_Set;                      -- and those which it may or may not have defined there, as by a part which it may not see, or has defined with parameters, as it keeps no body of those.
      end record;

   function Reading_of (Text : in String;   is_CPP       : in Boolean;
                                            Ahead        : in Known_Macros;
                                            Doubtful_Too : in Boolean := True) return Reading;
   --
   -- The parts of the Text which swig4ada does not see, or may not, and the macros which it is
   -- sure to have defined, or undefined, at its end, as as_Seen reads it, but those of
   -- parameters, which it keeps no body of: of a header which the C++ library decides parts of
   -- (Known_Macros.Library), as boost parser's config.hpp, whose BOOST_PARSER_USE_CONCEPTS is 1
   -- where <iterator> defines '__cpp_lib_concepts', and else 0. Without Doubtful_Too, the
   -- Doubtful parts are none, as they are read again for them.

   function seen_Errors (Text : in String;   is_CPP : in Boolean;
                                             Ahead  : in Known_Macros) return Natural;
   --
   -- How many '#error's of the Text swig4ada is sure to see, as as_Seen has it, each of which
   -- stops it, as abseil's "C++ versions less than C++17 are not supported".

   function seen_Error_Tests (Text : in String;   is_CPP : in Boolean;
                                                  Ahead  : in Known_Macros;
                                                  Tests  : in line_Name_Map) return Name_Set;
   --
   -- The names which the Tests, the erring_Tests of the Text, have of those of its '#error's
   -- which swig4ada is sure to see, as seen_Errors has them.

   function library_Names (Of_It : in Item;   Text : in String;   Ahead : in Known_Macros) return Name_Set;
   --
   -- The macros which swig4ada may define where a header, Of_It, of the Text, includes one of
   -- the compiler's C++ library, in any part, as as_Seen has them, where the Ahead have the
   -- Library and '__GNUC__' is defined, under the CPP_Version, as one which a header ahead of
   -- another includes defines them for that one too: none in C, nor otherwise. The Text is
   -- read only where a condition of the header asks '__has_include', as to take each header's
   -- comments out for it made drafting take 10% longer, and it may be "" otherwise.

   function with_Bodies (Names : in Name_Set;   Macros : in Definition_Map) return Name_Set;
   --
   -- The Names, of the Macros, and those of the Macros which their bodies name, and theirs, as
   -- gcc's '__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__' names '__ORDER_LITTLE_ENDIAN__'.

   function with_Pasted (Names : in Name_Set;   Macros : in Definition_Map) return Name_Set;
   --
   -- with_Bodies, with those of the Macros whose names begin with a word which a '##' follows
   -- in the body of one of them, but a parameter, and theirs, as such a name is pasted
   -- together: libcudacxx's '_CCCL_PP_SPLICE_WITH_IMPL_DISPATCH(N) _CCCL_PP_SPLICE_WITH_IMPL##N'
   -- names each of '_CCCL_PP_SPLICE_WITH_IMPL1' to '_CCCL_PP_SPLICE_WITH_IMPL30'. Not where more
   -- than 64 begin with the word, which is then shared by several families of them, but those
   -- of them whose names go on from it with a digit, as a table which a number indexes (boost's
   -- 'BOOST_PP_WHILE_ ## n', of 256). And so of a word of a body which is no macro, ends in a
   -- '_' and is a whole argument of a call, as one which a macro pastes, as boost's 'BOOST_PP_CAT
   -- (BOOST_PP_REPEAT_CHECK_, ...)',
   -- but where up to 2,048 begin with it, as the 258 of BOOST_PP_NOT_EQUAL_CHECK_.

   function declaring_Definition (Definition : in String;   Macros : in Definition_Map) return String;
   --
   -- The Definition of a macro, as a Definition_Map has it ('G_GNUC_PURE __attribute__
   -- ((__pure__))'), where its body is but what swig4ada may do without in a declaration, with
   -- that taken out ('G_GNUC_PURE'), and the keywords of a declaration which it may also have:
   -- 'extern', 'static', 'inline' and 'constexpr' (HDF5's 'H5_DLLVAR extern', libcudacxx's
   -- '_CCCL_GLOBAL_CONSTANT', as 'inline constexpr'; gcc's '__inline' is given as 'inline', as
   -- swig4ada does not know it), 'extern "C" {' and '}' (glibc's '__BEGIN_DECLS' and
   -- '__END_DECLS' in C++), the opening of a namespace, whose name is kept as it is, as it may
   -- be a macro, but not an alias ('namespace cuda { inline namespace _LIBCUDACXX_ABI_NAMESPACE
   -- {', of libcudacxx's), 'noexcept (true)' and 'throw ()' (its '__THROW'), and 'virtual',
   -- 'override' and 'final', which swig4ada parses (protobuf's 'PROTOBUF_VIRTUAL',
   -- 'PROTOBUF_OVERRIDE' and 'PROTOBUF_FINAL', at whose names it stopped undefined). What it
   -- may do without is an attribute ('__attribute__ (...)', '__declspec (...)', '[[...]]'), a
   -- pragma ('_Pragma (...)'), '__extension__' (GLib's 'G_GNUC_EXTENSION', ahead of a
   -- structure of GTK 4's) or a static assertion ('_Static_assert (...)', 'static_assert
   -- (...)', GLib's 'G_STATIC_ASSERT (e)', which leaves but its ';'). An attribute of the
   -- layout of a structure ('packed', 'aligned') is kept, as swig4ada reads it, and the
   -- structure would be laid out otherwise (CUDA's '__CUDA_ALIGN__(n) __attribute__ ((aligned
   -- (n)))'), but where it is not of '__attribute__', nor one which swig4ada reads ('mode',
   -- 'vector_size'), nor reached by a macro of parameters, whose arguments are not put in its
   -- body. A macro of the Macros which the body names counts as its own body does, so glibc's
   -- '__wur', whose body is '__attribute_warn_unused_result__', is but an attribute. Else the
   -- result is "". swig4ada now parses '__extension__', '_Pragma', '__inline' and static
   -- assertions too, but an older one did not, and it does no harm to define them away.

   function clearing_Macros (Text       : in String;
                             is_CPP     : in Boolean;
                             Ahead      : in Known_Macros;
                             Macros     : in Definition_Map;
                             Candidates : in Name_Set;
                             Given      : in Name_Set;
                             At_Line    : in Natural := 0) return Name_Set;
   --
   -- The fewest of the Candidates, of the Macros, under which swig4ada sees the fewest of the
   -- '#error's of the Text, as each is defined as the Macros have it, with its body's
   -- (with_Bodies), ahead of the Text, and the Given too; none where they see no fewer than
   -- the Given alone. So of those which gcc defines of the platform, as swig4ada defines none,
   -- '__BYTE_ORDER__' clears Qt's "Unable to determine byte order!".
   --
   -- Where At_Line is not 0, only the '#error' of that line counts, as one which swig4ada told
   -- of, so it is seen unless it is within a part which swig4ada does not see (unseen_Parts),
   -- whether or not the Ahead are whole.

   function defined_Names (Text : in String) return Name_Set;
   --
   -- The macros which a '#define' of the Text defines, or a '%define' of an interface file, in
   -- any part of it, even in a comment: all which may be defined once the Text is read.

   function undefined_Names (Text : in String) return Name_Set;
   --
   -- The macros which an '#undef' of the Text undefines, in any part of it, even in a comment,
   -- as a draft's '#undef SWIG'.

   function is_Own (Name : in String) return Boolean;
   --
   -- Whether swig4ada defines the macro of itself, whatever the options, as a '-U' of it does
   -- not take it away: SWIG, SWIGADA, SWIGAda, SWIG_VERSION, SWIGWORDSIZE64 or __STDC__ (with
   -- __cplusplus and __STDC_VERSION__, which the language and the standard decide).


   ---------
   --- Pieces
   --

   function without_Comments (Text : in String) return String;
   --
   -- Each comment becomes a space, and a line which ends in a backslash is joined to the next.
   -- The line ends which are lost so are put at the next one, so lines mostly keep their numbers.

   function is_Guarded (Text : in String) return Boolean;
   --
   -- Whether the Text of a header keeps it from being read twice: by '#pragma once', or by an
   -- '#ifndef X' (or '#if !defined (X)') of no part, whose next directive is '#define X', and
   -- whose '#endif' is its last directive. GTK 3's headers have an '#if' of their '#error'
   -- ahead of it; NVTX's nvtxDetail/nvtxImpl*_v3.h and Eigen's InternalHeaderCheck.h have none.

   function is_Word     (Self : in Character) return Boolean;
   --
   -- True when the character may be in an identifier or a number.

   function literal_End (Text : in String;   From : in Positive) return Positive;
   --
   -- The closing quote of the literal whose opening quote is at 'From'. A literal which is
   -- not closed, such as the apostrophe of an '#error', ends with its line.


end swig4ada_GUI.Header;
