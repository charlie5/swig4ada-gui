with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,
     swig4ada_GUI.Template,

     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Fix
--
-- Finds what may be added to an interface file to deal with a message of swig4ada, when the
-- message is that something could not be bound, or with one of the compiler or the linker
-- which check the binding, when the message is that the compiler does not see a declaration
-- which the wrapper uses, or that a library does not have what the binding calls.
--
-- A type which is not known is often declared in a header after it is used, or in one which
-- the interface does not include. To declare it ahead of the headers lets what uses it be bound.
-- Or it is an instance of a template, which is bound once it is given a name.
--
is
   type Piece is
      record
         Text : ada.Strings.unbounded.unbounded_String;     -- What is to be put into the interface file,
         Line : Positive;                                   -- and the line which it goes before, or one past the last.
      end record;

   package Piece_Vectors is new ada.Containers.Vectors (Positive, Piece);
   subtype Piece_Vector  is     Piece_Vectors.Vector;


   type Item is
      record
         Label    : ada.Strings.unbounded.unbounded_String;     -- What the fix does, on one line (but that of sure_Fix).
         Pieces   : Piece_Vector;                               -- The last place first, so that none moves the place of the next.
         Standard : ada.Strings.unbounded.unbounded_String;     -- The option of a standard of the language ('-std=c++17') to give swig4ada in place of any other, else none,
         Platform : Boolean := False;                           -- and whether to give it '-platform-macros', which defines gcc's macros of the platform,
         Folder   : ada.Strings.unbounded.unbounded_String;     -- and a folder to give it and the compiler by '-I', after the others, else none,
         Defined  : Filenames.Vector;                           -- and the options which define macros ('-D_GNU_SOURCE=1') to give them after the others,
         Linked   : Filenames.Vector;                           -- and the libraries to link with too ('-lupb'), after the others,
         Removed  : Filenames.Vector;                           -- and the files to remove, by their full names: bodies which an earlier run left beside specs which allow none.
      end record;

   package Vectors is new ada.Containers.Vectors (Positive, Item);
   subtype Vector  is     Vectors.Vector;


   type Context is private;
   --
   -- What must be known of a run of swig4ada, to deal with any of its messages.


   function to_Context (Filename : in String;   Options  : in String;
                                                Messages : in String;
                                                Library  : in String := "";
                                                Linked   : in String := "") return Context;
   --
   -- The interface file and the Options are those of the run, and the Messages all that it gave.
   -- The Library is the folder of swig4ada's library (Generator.library_Folder), where it finds
   -- the files which an interface file includes, else "". The Linked are the libraries which
   -- the run linked the wrapper with, as Compile is given them ('-lxml2 -L/opt/lib').
   --
   -- Raises the exceptions of ada.IO_Exceptions, when the interface file can not be read.

   function Fixes_for  (Message  : in String;   Within   : in Context;
                                                Text     : in String) return Vector;
   --
   -- The Text is that of the interface file as it is now. A fix which it already has is left out.

   function with_Linked (Libraries : in String;   the_Fix : in Item) return String;
   --
   -- The Libraries, as Compile is given them, with each of the_Fix's Linked which they do not
   -- have after them.

   function sure_Fix   (Messages : in String;   Within   : in Context;
                                                Text     : in String) return Item;
   --
   -- The fixes of the Messages which can not be wrong, as one, which has no Pieces where there
   -- are none: an '%ignore' of each name which the libraries lack, or which the compiler of the
   -- wrapper does not see declared, as the binding builds only without them; and, of each
   -- '#error' of a header, the first fix which clears it, a standard of the language, else
   -- '-platform-macros', else the macros of the platform, as swig4ada stops at it; of a header
   -- which the compiler does not find, the folder of the library's tree which has it; of a
   -- function of the C library which a header calls undeclared, the macros of its features
   -- which the headers define too late; and of a class which the wrapper uses whole, which the
   -- headers but declare, an '#include' of the header of the library which defines it, else an
   -- '%ignore' of the function of a header which C++ is to define by it ('= default'); and of a
   -- body which an earlier run of swig4ada wrote ('-thicken'), whose spec allows none, to remove
   -- it, and every other such; and of a type which swig4ada took for a handle, as the interface
   -- file alone declared it, which the wrapper's check finds is none, or which swig4ada warns of
   -- (its warning 865), the declarations of the headers which show swig4ada what it is, with
   -- those of every other such, but not to turn the warning off. But where a library
   -- of the linker's folders defines what the libraries lack, to link with it, alone, as it may
   -- define more of what they lack.
   -- Its Label tells each, on a line of its own, with no line end after the last.



private

   package Index_Maps is new ada.Containers.indefinite_ordered_Maps (String, Positive);
   package Name_Maps  is new ada.Containers.indefinite_ordered_Maps (String, String);
   package Use_Maps   is new ada.Containers.indefinite_ordered_Maps (String, Declaration.Use_Vector,
                                                                     "=" => Declaration.Use_Vectors."=");

   type Wanted_Instance is
      record
         Instances : Template.Vector;                            -- The instance, after those which it is made of. It is empty when they are not to be made.
         Key       : ada.Strings.unbounded.unbounded_String;
         is_Base   : Boolean;                                    -- A class is derived from it, so must come after it,
         Before    : ada.Strings.unbounded.unbounded_String;     -- as must the header which has the class, or empty when that is a template.
      end record;

   package Wanted_Vectors is new ada.Containers.Vectors (Positive, Wanted_Instance);
   subtype Wanted_Vector  is     Wanted_Vectors.Vector;


   type Definition is
      record
         Class   : ada.Strings.unbounded.unbounded_String;     -- As 'mlir::StringAttr',
         Include : ada.Strings.unbounded.unbounded_String;     -- and the header which defines it, as an '#include' names it: '<mlir/IR/BuiltinAttributes.h>'.
      end record;

   package Definition_Maps is new ada.Containers.indefinite_ordered_Maps (String, Definition);


   type Context is
      record
         Folder        : ada.Strings.unbounded.unbounded_String;     -- That which swig4ada ran in.
         Folders       : Filenames.Vector;
         is_CPP        : Boolean := False;
         Options       : ada.Strings.unbounded.unbounded_String;     -- Those of the run,
         Linked        : ada.Strings.unbounded.unbounded_String;     -- the libraries which it linked with,
         Library       : ada.Strings.unbounded.unbounded_String;     -- and the folder of swig4ada's library.

         Types         : Declaration.Vector;     -- Those of the headers, and of all which they include.
         full_Names    : Index_Maps.Map;         -- Where each is in Types,
         short_Names   : Index_Maps.Map;         -- and by its name without some or all of its namespaces.
         unsure_Types  : Header.Name_Set;        -- Those of which the headers have typedefs which differ.
         module_Types  : Header.Name_Set;        -- Those which an imported module has.
         own_Types     : Header.Name_Set;        -- Those which the headers that the interface file names declare themselves.
         Macros        : Header.Name_Set;        -- Of the same headers.

         unknown_Types : Filenames.Vector;       -- The names which the messages are about.
         handle_Types  : Filenames.Vector;       -- Those which the wrapper's checks find are no handles, though swig4ada took them for such, or which it warns that it did, each once.
         held_Members  : Name_Maps.Map;          -- Of each member which the checks tell is of such, as the binding names it ('httpcli_c.Shard.shard_mu'), the member of its class, as an '%ignore' names it,
         held_Types    : Name_Maps.Map;          -- and the type of it which they name.
         missing_Names : Filenames.Vector;       -- Those by which an '%ignore' leaves out what the libraries lack, as the linker tells, or what uses it, each once,
         hidden_Names  : Filenames.Vector;       -- and what the compiler does not see declared, as it tells, or which a macro of the headers that uses such is,
         Expanding     : Name_Maps.Map;          -- of the place of each message that a name is not declared, which the wrapper's line does not have, the name there, or where it is at a header's line, the macro which the wrapper expands.
         member_Names  : Filenames.Vector;       -- Of each message that a name is not a member of its scope, 'S::N', each once, which may be that of a type,
         scoped_Names  : Name_Maps.Map;          -- and of each that its scope is not declared, alike, which may be that of a class within a type, the name within the scope,
         Scoped        : Name_Maps.Map;          -- and of the line of each of the second, that which the wrapper uses within the scope.
         Users         : Name_Maps.Map;          -- Of the line of each message that the libraries lack a symbol, that of the function of the headers whose code refers to it.
         Exporters     : Name_Maps.Map;          -- Of each symbol of C which the libraries lack, the library of the linker's folders which defines it, as '-lupb'.
         found_Folders : Name_Maps.Map;          -- Of each message that the compiler does not find a header, the folder of the library's tree which has it.
         Features      : Filenames.Vector;       -- The options which define the macros of the features of the C library which the wrapper defines too late (find_Features),
         feature_Users : Header.Name_Set;        -- and the messages of the functions which a header calls without the C library declaring them, which they are for.
         Definitions   : Definition_Maps.Map;    -- Of each message that the wrapper uses a class whole which the headers but declare, the header which defines it,
         Defaulted     : Name_Maps.Map;          -- or, where none does, the function of a header which C++ is to define by it, as an '%ignore' names it.
         Adjusting     : Definition_Maps.Map;    -- Of each warning that the interface does not show a class ahead of an override which returns it, the class and the header which defines it, by its full name.
         Standards     : Definition_Maps.Map;    -- Of each message that a header uses a name of the C or C++ library without including its header, the name and that header.
         Declarers     : Definition_Maps.Map;    -- Of each message that a header of C++ uses a name of its library which is not declared there, the name and the header which declares it.
         Renaming      : Name_Maps.Map;          -- Of each message of the wrapper's call of a function which a macro of the headers makes a call of another, that macro,
         Reached       : Name_Maps.Map;          -- and the other.
         left_Bodies   : Filenames.Vector;       -- The full names of the bodies which GNAT tells that their specs allow none, which swig4ada wrote, each once.
         same_Profiles : Filenames.Vector;       -- The warnings 861 that Ada can not tell a function from another of its name, each once.
         class_Filters : Header.Name_Set;        -- The numbers of the warnings of a class which swig4ada turns off by a '%warnfilter' of the class, of those which the messages have (Compiler.class_Filters).
         library_Files : Name_Maps.Map;          -- That which declares a type, for those which have one.

         the_Table     : Template.Table;         -- The types of the headers which the interface file includes or imports,
         the_Uses      : Use_Maps.Map;           -- and the types which each of them uses, by the name of the header.
         module_Names  : Filenames.Vector;       -- The '%template' lines of the interface files which it includes or imports.
         the_Wanted    : Wanted_Vector;          -- The instances of templates which the messages are about.
      end record;

end swig4ada_GUI.Fix;
