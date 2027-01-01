with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Module
--
-- Finds what must be known of an interface file, for the interface file of another module
-- to import it.
--
is
   type Item is
      record
         Filename : ada.Strings.unbounded.unbounded_String;     -- The absolute name of the interface file.
         Name     : ada.Strings.unbounded.unbounded_String;     -- As its '%module' gives it, or empty when it has none.

         Bound    : Filenames.Vector;                           -- The headers which the module binds, as absolute names.
         Imported : Filenames.Vector;                           -- Those of them which are bound by a module that it imports.
         Known    : Filenames.Vector;                           -- Those of which it has but the types and macros.
         Own      : Filenames.Vector;                           -- Those which it binds itself, as SWIG reads a file once: those which it first comes to by an '%include', not in a module which it imports.

         Folders  : Filenames.Vector;                           -- Where its files are found, beside its own folder.
         Options  : Filenames.Vector;                           -- The others which it must be read, or imported, with, one to each element.
         is_CPP   : Boolean := False;
      end record;

   package Vectors is new ada.Containers.Vectors (Positive, Item);
   subtype Vector  is     Vectors.Vector;


   function to_Module (Filename : in String;   Options : in String) return Item;
   --
   -- The Options are those which the binding of the module itself is generated with.
   --
   -- Raises the exceptions of ada.IO_Exceptions, when the interface file can not be read. Any
   -- file which that includes is passed over when it can not be found.

   function Headers_of (Filename : in String;   Options : in String;
                                                 Text    : in String) return Filenames.Vector;
   --
   -- The headers which the interface file binds, as it is edited, then those of which it has but
   -- the types and macros: those which what its directives name is declared in. Its Text may
   -- differ from the file, which need not be there: the Filename tells where the files which it
   -- includes are looked for. The headers are not read, as to_Module reads them to tell whether
   -- they are of C++: 1 s for simdjson.h, in the debug mode.

   function own_Headers (Filename : in String;   Options : in String;
                                                  Text    : in String) return Filenames.Vector;
   --
   -- The headers which the interface file binds itself (Item.Own), as for Headers_of, in the
   -- order that it comes to them.

   function Name_in   (Line : in String;   Directive : in String) return String;
   --
   -- The name of the file which the Line of an interface file includes, or the like, or "" when
   -- the Line is not of the Directive, as of a word which but begins with it. The name may be
   -- within "", within <> or bare.

   function Switched  (Line : in String) return String;
   --
   -- The Line of an '%include' of a header as an '%import' of it, or that of an '%import' as an
   -- '%include', with the name of the header where it was, as far as the blanks after the
   -- directive allow, as a draft aligns them: '%include <a.h>' and '%import  <a.h>'. "" where
   -- the Line is of neither, or names an interface file (a module, or a file of swig4ada's
   -- library), or has options, as '%import(module="geo") "geo.h"', which an '%include' has not.


   function included_File (Name : in String;   Folder  : in String;
                                                Options : in String;
                                                Library : in String) return String;
   --
   -- The absolute name of the file which an interface file in the Folder, generated with the
   -- Options, includes by the Name. It is looked for as swig4ada looks: beside the interface
   -- file, else in each folder which a '-I' option names, else in swig4ada's Library, in its
   -- folder for Ada first. Else it is looked for in the folders of the system, which swig4ada
   -- looks in only when an option names them. "" when it is in none of those.


   type Inclusion is
      record
         Directive : ada.Strings.unbounded.unbounded_String;     -- '%include' or '%import'.
         Name      : ada.Strings.unbounded.unbounded_String;     -- Of the file, as the line has it, less its "" or <>.
         Line      : Positive;
      end record;

   package inclusion_Vectors is new ada.Containers.Vectors (Positive, Inclusion);

   function Inclusions_in (Text : in String) return inclusion_Vectors.Vector;
   --
   -- Each '%include' and '%import' of the Text of an interface file, in their order, but those
   -- in a comment or in a block of code.


   function is_Interface (Name : in String) return Boolean;
   --
   -- Whether the Name is that of an interface file ('.i', '.swg' or '.swig'), rather than of a
   -- header.

   function option_Macros (Options : in String) return Header.Known_Macros;
   --
   -- Those which swig4ada defines, given the Options, ahead of an interface file: of each '-D'
   -- option, the values of '__cplusplus' and '__STDC_VERSION__' which a '-std=c++11' or a
   -- '-std=c11' option, or the like, gives, and with '-platform-macros' those of the platform,
   -- as it tells them (Compiler.swig_platform_Macros), or with '-compiler-macros' those and
   -- those of the compiler ('__GNUC__', Compiler.swig_compiler_Macros), under the language and
   -- the standard of the options, as some differ by them, and in C++ by '-cpp-exceptions',
   -- with which swig4ada defines the macros of more headers of the C++ library from the start
   -- ('__cpp_lib_string_view' of C++17), each in the Predefined
   -- and the Names, of the value of a '-D' where one defines it ('-D__GNUC__=16'), as it then
   -- does, and none which a '-U' takes away, as it does since fb7e21e0, of a '-D' and a '-U' of
   -- a name the later, as gcc; those are the Taken_away too, as it then defines none of them at
   -- an include of the C++ library either. They are whole, as swig4ada defines no other but its
   -- own. With '-compiler-macros',
   -- in C++, the Library is Compiler.library_Macros, as swig4ada then defines the macros of
   -- the compiler's C++ library at an '#include' of one of its headers, and the Folders those
   -- of the '-I' options which are absolute. The Queries are Compiler.query_Answers, as swig4ada
   -- answers the operators by which a header asks the compiler what it has.


   type Standard is
      record
         Version : Natural;             -- That of '__cplusplus', or of '__STDC_VERSION__', which is 0 where it is not defined,
         Name    : String (1 .. 2);     -- under the standard which '-std=c++17', or '-std=c11', names so.
      end record;

   type Standards is array (Positive range <>) of Standard;

   function Standards_of (is_CPP : in Boolean) return Standards;
   --
   -- Those of the language which swig4ada knows, of C++ where is_CPP, else of C, the least
   -- first.

   function Option_of (the_Standard : in Standard;   is_CPP : in Boolean) return String;
   --
   -- That which gives swig4ada the Standard, as '-std=c++17'.


   function under_Standard (Ahead  : in Header.Known_Macros;
                            Before : in Header.Known_Macros;
                            After  : in Header.Known_Macros;
                            is_CPP : in Boolean) return Header.Known_Macros;
   --
   -- The Ahead, which may be defined ahead of a header under the options of which Before is
   -- the option_Macros, under the standard which After adds to them (option_Macros of the
   -- options with Option_of the standard): of its version of '__cplusplus', or of
   -- '__STDC_VERSION__', and of the Predefined which swig4ada defines otherwise under it, where
   -- the options give it its macros of the platform or of the compiler, as '__cpp_if_constexpr'
   -- from C++17, which boost's config/compiler/gcc.hpp tests.

   function define_Line (Definition : in String;
                         Among      : in Header.Definition_Map := Header.Definition_Maps.empty_Map) return String;
   --
   -- The line by which an interface file defines a macro of the Definition ('NAME BODY', as
   -- Header.Definition_Map has it): '%define NAME BODY %enddef' where it has a body, of one
   -- line, and no parameters, as swig4ada binds a '#define' of a value as a constant of the
   -- module ('__x86_64__'), else '#define NAME BODY'; and so where the body is but the name
   -- of a macro which the definitions Among it have with parameters, as swig4ada does not
   -- read a '%define' whose body is such a name with the arguments after it (gnulib's
   -- '_GL_ATTRIBUTE_DEALLOC _UC_ATTRIBUTE_DEALLOC', of uninorm.h's '_GL_ATTRIBUTE_DEALLOC
   -- (uninorm_filter_free, 1)'), and binds no constant of a '#define' of it, or but a call of
   -- one which pastes, by its body or by the macro which that begins with, and so on, which
   -- may come to such a name ('BOOST_PP_REPEAT_FROM_TO BOOST_PP_CAT (BOOST_PP_REPEAT_FROM_TO_,
   -- BOOST_PP_AUTO_REC (BOOST_PP_REPEAT_P, 4))'), as a call of another may come to a value.

   function with_Standard (Options : in String;   Option : in String) return String;
   --
   -- The Options with the Option of a standard ('-std=c++17') in place of the first which they
   -- have, and with no other, else after them.

   function with_Platform (Options : in String) return String;
   --
   -- The Options with '-platform-macros' after them, where they have it not as a word, nor
   -- '-compiler-macros', which defines those of the platform too.

   function has_Switch  (Options : in String;   Switch : in String) return Boolean;
   --
   -- Whether the Options have the Switch ('-thicken') as a word.

   function with_Switch (Options : in String;   Switch : in String;
                                                On     : in Boolean) return String;
   --
   -- The Options with the Switch after them, where On and they have it not as a word; else,
   -- where not On, less each word of it, with the blanks after it, or ahead of it at their
   -- end. The rest are as they were, with their quotes.

   type Comments is (no_Comments, doxygen_Comments, all_Comments);
   --
   -- Which comments of the headers swig4ada writes ahead of the declarations of the specs:
   -- none, those which Doxygen reads ('-doxygen'), or plain ones too ('-comments').

   function Comments_of   (Options : in String)                          return Comments;
   --
   -- Of the Options: all_Comments where they have '-comments' as a word, though they have
   -- '-doxygen' too, as it writes whatever that does; else doxygen_Comments where they have
   -- '-doxygen'; else no_Comments.

   function with_Comments (Options : in String;   Kind : in Comments) return String;
   --
   -- The Options with the switch of the Kind after them, where they have it not, and less each
   -- word of the other (with_Switch).

   function with_Definition (Options : in String;   Option : in String) return String;
   --
   -- The Options with the Option, which defines a macro ('-D_GNU_SOURCE=1'), after them, where
   -- they define it not, by any value, as '-D_GNU_SOURCE' or '-D _GNU_SOURCE=2'.

   function with_Folder   (Options : in String;   Folder : in String) return String;
   --
   -- The Options with '-I' of the Folder after them, where they give it not, as '-I/opt/x' or
   -- '-I /opt/x'. As it comes after the others, it is looked in for a header after them.

   generic
      -- The macros which the File of a header defines (Header.defined_Names), as the caller may keep them.
      --
      with function Names_in (File : in String) return Header.Name_Set;
   function Macros_ahead (Text    : in String;
                          Line    : in Positive;
                          Folder  : in String;
                          Options : in String;
                          Library : in String) return Header.Known_Macros;
   --
   -- Those which may be defined as swig4ada comes to the Line of the Text of an interface file
   -- in the Folder, generated with the Options: by a '-D' option, by the Text ahead of the Line,
   -- and by each file which it includes or imports ahead of the Line (Inclusions_in), found as
   -- swig4ada finds it (included_File), with all of an interface file of those, and of each
   -- which that includes, and so on, as well as those of the Options (option_Macros). They are
   -- whole but where such a file is not found.


   generic
      -- As those of Macros_ahead.
      --
      with function Names_in (File : in String) return Header.Name_Set;
   procedure Macros_before (Text    : in     String;
                            File    : in     String;
                            Folder  : in     String;
                            Options : in     String;
                            Library : in     String;
                            Found   :    out Boolean;
                            Result  :    out Header.Known_Macros);
   --
   -- Those of Macros_ahead, as swig4ada comes to the first '%include' or '%import' of the File
   -- of a header, by the Text of an interface file or by an interface file which it includes,
   -- and so on, which is Found or not, in which case they are those of the whole Text.


   generic
      -- As those of Macros_ahead.
      --
      with function Names_in (File : in String) return Header.Name_Set;

      -- Takes the File of a header, with the macros which may be defined Ahead of it.
      --
      with procedure take (File : in String;   Ahead : in Header.Known_Macros);
   procedure for_each_Header (Text    : in String;
                              Folder  : in String;
                              Options : in String;
                              Library : in String);
   --
   -- Takes each header which the Text of an interface file includes or imports, directly or by
   -- an interface file which it includes, and so on, once, in the order which swig4ada comes to
   -- them, with the macros which may be defined ahead of it, as Macros_before gives them.


   function include_Name (Header : in String;   Folder  : in String;
                                                 Options : in String) return String;
   --
   -- The name by which an interface file in the Folder, generated with the Options, includes
   -- the Header, of an absolute name, so that swig4ada finds it there (included_File) and the
   -- wrapper's compiler does too: from the Folder, where it is within it, else from the first
   -- folder which a '-I' option names that it is within and from which no other file of that
   -- name is found ahead of it, else from a folder which they share by '../', at most two
   -- folders up, else the Header's own name, as one in a folder of the system is not looked for
   -- unless an option names it.


   function with_Headers (Text : in String;   Names : in Filenames.Vector) return String;
   --
   -- The Text of an interface file, with an '%include' of each header of the Names, as they
   -- are included (include_Name): after the last line which includes a header, else at the
   -- end, after the directives which may act on it. And with an '#include' of each in its
   -- first block of code ('%{ ... %}', or '%header %{ ... %}', but not one which '%inline' or
   -- another directive begins), after the last there, else at its start, or in a block of its
   -- own after the '%module' where the Text has none, so that the wrapper declares what it
   -- binds. A name which the Text includes so already is not included again.


   type Place_in_Code is
      record
         Line       : Positive;             -- That which an '#include' goes ahead of, or one past the last,
         in_Block   : Boolean;              -- and whether that is within the first block of code; else a block of its own goes there.
         Hashed     : Filenames.Vector;     -- What the Text includes by '#include' already, less the "" or <> of each.
         first_Line : Positive;             -- That of the first '#include' of the block, which one of the C or C++ library goes ahead of, else the Line.
      end record;

   function code_Place (Text : in String) return Place_in_Code;
   --
   -- Where an '#include' goes in the Text of an interface file, as with_Headers puts one: after
   -- the last '#include' of its first block of code, else at the start of the block, where its
   -- '%{' ends its line; else in a block of its own, after the line of that '%}', or after the
   -- '%module' where the Text has no such block.

end swig4ada_GUI.Module;
