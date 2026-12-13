with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,

     ada.Containers.indefinite_ordered_Maps,
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Macro
--
-- The macros which headers define, and what a name is to swig4ada once they are expanded, as
-- where a macro renames a function: ICU's 'u_errorName' is 'u_errorName_78', by '#define
-- u_errorName U_ICU_ENTRY_POINT_RENAME(u_errorName)', so that an '%ignore u_errorName;' does
-- nothing, and an '%ignore u_errorName_78;' leaves it out.
--
is
   type Definitions is private;


   procedure add (Text : in String;   To : in out Definitions);
   --
   -- Adds those of each '#define' of the Text of a header, or of an interface file, in order,
   -- as swig4ada sees it (Header.as_Seen). Of two of a name, the first counts, as where an
   -- '#if' has one and its '#else' another, which as_Seen may both keep, as of a value which it
   -- does not work out ('#if !U_DISABLE_VERSION_SUFFIX'); but an '#undef' takes one away, so
   -- that one after it counts.

   function is_Defined (Name : in String;   the_Definitions : in Definitions) return Boolean;

   function defined_Names (the_Definitions : in Definitions) return Header.Name_Set;
   --
   -- Those of each macro which is defined, as to read the next header by (Header.as_Seen), so
   -- that a part on a macro which a header before defines only in a part which is not seen is
   -- not seen either (ICU's 'U_HAVE_LIB_SUFFIX').


   function expanded (Name : in String;   the_Definitions : in Definitions) return String;
   --
   -- What the Name becomes, as the preprocessor expands it, of the macros of the_Definitions:
   -- its tokens, with a blank between each. The Name is not expanded within its own expansion,
   -- nor is any other macro within its own; a parameter is expanded where it is put in, but not
   -- where '##' joins it to a token, and '#' puts it in quotes. The Name itself where it is no
   -- macro.

   function renamed (Name : in String;   the_Definitions : in Definitions) return String;
   --
   -- The name which the Name becomes, where it is that of a macro without parameters which
   -- expands to another name alone, else "".


   package Name_Maps is new ada.Containers.indefinite_ordered_Maps (String, String);

   function Renamings (the_Definitions : in Definitions) return Name_Maps.Map;
   --
   -- Each name which a macro renames, with that which it becomes (renamed).



private

   type Token is
      record
         Text : ada.Strings.unbounded.unbounded_String;     -- Empty for what an empty parameter leaves where '##' joins it.
         Hide : ada.Strings.unbounded.unbounded_String;     -- The macros which it comes from, which it is not expanded by again, as ' A B ', which is cheap to copy.
      end record;

   package Token_Vectors is new ada.Containers.Vectors (Positive, Token);

   type Definition is
      record
         is_Function : Boolean := False;          -- It has parameters, though there may be none, as of 'F()'.
         Parameters  : Filenames.Vector;          -- '...' for '__VA_ARGS__'.
         Replacement : Token_Vectors.Vector;      -- Its tokens, which no macro hides yet, pasted where it has no parameters, as they are read at each expansion.
      end record;

   package Definition_Maps is new ada.Containers.indefinite_ordered_Maps (String, Definition);

   type Definitions is
      record
         Map   : Definition_Maps.Map;
         Names : Header.Name_Set;          -- Those of the Map, which defined_Names gives, as to build them anew for each header takes long.
      end record;

end swig4ada_GUI.Macro;
