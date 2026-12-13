with
     ada.Containers.indefinite_ordered_Sets,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Header
--
-- Finds what must be known of a C or C++ header, to write an interface file for it. The
-- header is only looked over, not compiled, so these are but the likeliest answers.
--
is
   type Include is
      record
         Name        : ada.Strings.unbounded.unbounded_String;
         is_Quoted   : Boolean;     -- As "foo.h", rather than <foo.h>.
         is_Doubtful : Boolean;     -- It is made only on some condition, which is likely to be False: not where it is but that a macro
                                    -- is defined, which the header has defined by then.
         is_Late     : Boolean;     -- Most of the declarations of the header come before it.

         needed_Macro : ada.Strings.unbounded.unbounded_String;     -- Where it is doubtful but for whether a macro is defined, as within '#ifdef FOO',
      end record;                                                    -- or after the '#else' of '#ifndef FOO', that macro, else "".

   package Include_Vectors is new ada.Containers.Vectors (Positive, Include);
   subtype Include_Vector  is     Include_Vectors.Vector;

   package Name_Sets is new ada.Containers.indefinite_ordered_Sets (String);
   subtype Name_Set  is     Name_Sets.Set;


   type Item is
      record
         Includes        : Include_Vector;       -- In the order of the header.

         Names           : Name_Set;             -- The identifiers of the code,
         tested_Names    : Name_Set;             -- and those of the conditions, such as that of an '#if'.
         standard_Names  : Name_Set;             -- 'string' where the code has 'std::string'.
         Macros          : Name_Set;
         empty_Macros    : Name_Set;             -- Those which are defined as nothing,
         sure_Macros     : Name_Set;             -- and those which are defined, and not undefined after, outside any doubtful part or one for C alone.

         is_CPP          : Boolean := False;     -- A C header may have parts for C++ alone, which do not count.
         is_Bare         : Boolean := False;     -- It declares nothing, so is there for what it includes.
         has_Structures   : Boolean := False;     -- It defines a structure, union or class,
         has_Enumerations : Boolean := False;     -- or an enumeration with a name, by its tag or a typedef.
      end record;

   function to_Header (Text : in String) return Item;


   ---------
   --- Pieces
   --

   function without_Comments (Text : in String) return String;
   --
   -- Each comment becomes a space, and a line which ends in a backslash is joined to the next.
   -- The line ends which are lost so are put at the next one, so lines mostly keep their numbers.

   function is_Word     (Self : in Character) return Boolean;
   --
   -- True when the character may be in an identifier or a number.

   function literal_End (Text : in String;   From : in Positive) return Positive;
   --
   -- The closing quote of the literal whose opening quote is at 'From'. A literal which is
   -- not closed, such as the apostrophe of an '#error', ends with its line.


end swig4ada_GUI.Header;
