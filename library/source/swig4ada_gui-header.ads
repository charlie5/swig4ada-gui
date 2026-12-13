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


   ------------
   --- As seen
   --

   type Known_Macros is
      record
         Names       : Name_Set;                -- Those which may be defined ahead of a header, as swig4ada reads it,
         is_Whole    : Boolean  := False;       -- and whether they are all of them, so that no other is.
         CPP_Version : Positive := 199711;      -- The value of '__cplusplus' in a module of C++, which '-std=c++11' and the like change.
      end record;

   function as_Seen (Text : in String;   is_CPP : in Boolean;
                                         Ahead  : in Known_Macros) return String;
   --
   -- The Text of a header less its comments (without_Comments), and less each line which
   -- swig4ada does not see as it reads the header, in a module of C++ where is_CPP: that of a
   -- part whose condition is false, as of '#ifdef _WIN32', or of an '#elif' or '#else' after a
   -- part which is seen, which is made blank, so that the lines keep their places.
   --
   -- A macro is defined where swig4ada defines it ('SWIG', '__STDC__' and '__cplusplus', each
   -- of its value), or the header does ahead of the condition, and is not where the header has
   -- undefined it, or where the Ahead are whole and have it not, as swig4ada takes a name which
   -- it does not know for 0. Else it may be, and its value is not known, so a part which turns
   -- on that is kept, as is one whose condition is not read. A condition which swig4ada can not
   -- work out is false, as it is to swig4ada (its warning 202): one with '?:', a literal, or a
   -- macro of parameters which is not defined, as '__has_include (<a.h>)'. A name of swig4ada's
   -- own ('SWIG...') may be defined in any case, as its library files, which are not read, define
   -- many.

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

   function defined_Names (Text : in String) return Name_Set;
   --
   -- The macros which a '#define' of the Text defines, or a '%define' of an interface file, in
   -- any part of it, even in a comment: all which may be defined once the Text is read.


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
