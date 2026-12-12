with
     ada.Containers.Vectors,
     ada.Strings.unbounded;


package swig4ada_GUI.Directive
--
-- The directives which the insert menu of the editor offers, each with what it does and where
-- it goes, and the files of the library which are most used.
--
-- A directive is put in on a line of its own, at the cursor, with the name which the cursor
-- is on, where it takes one.
--
is
   type Item is
      record
         Label            : ada.Strings.unbounded.unbounded_String;     -- As the menu shows it.
         Explanation      : ada.Strings.unbounded.unbounded_String;     -- What it does and where it goes, on one line.
         Text             : ada.Strings.unbounded.unbounded_String;     -- What is put in, where '@' is the name and '$' the last part of it.
         Example          : ada.Strings.unbounded.unbounded_String;     -- The name put in when the cursor is on none, or "" when it takes none.
         unnamed_Selected : ada.Strings.unbounded.unbounded_String;     -- What is then selected of the text, so as to be typed over, or "" for nothing,
         named_Selected   : ada.Strings.unbounded.unbounded_String;     -- and what is selected when the cursor is on a name.
         Group            : Positive;                                   -- Those of a group go together in the menu.
      end record;

   package Vectors is new ada.Containers.Vectors (Positive, Item);
   subtype Vector  is     Vectors.Vector;


   function Directives    return Vector;
   function library_Files return Vector;     -- The '%include' of each.


   function Name_at (Line : in String;   Index : in Positive) return String;
   --
   -- The name which the cursor is within or at the end of, as 'Foo::bar', or "" when it is on
   -- none. The Index is that of the character after the cursor, or one past the last. A word
   -- of a directive or of the preprocessor is no name, and nor is one of an '#include', an
   -- '%include' or an '%import', which names a file.


   type Insertion is
      record
         Text  : ada.Strings.unbounded.unbounded_String;     -- Whole lines, each with its end.
         First : Natural := 0;                               -- What is to be selected of it, by the index of each end,
         Last  : Natural := 0;                               -- or zero for nothing, when the cursor goes after it.
      end record;

   function filled (the_Item : in Item;   Name : in String) return Insertion;
   --
   -- The text of the Item, with the Name in it, or its example where the Name is "".


   type Place is (Before, Within, After);     -- Of the line which the cursor is on.

   function Place_for (Line : in String;   Index : in Positive) return Place;
   --
   -- Where a directive goes: within the Line, where it is blank; after it, where the cursor is
   -- at its end; and otherwise before it. The Index is as for 'Name_at'.


   type Named is
      record
         Name : ada.Strings.unbounded.unbounded_String;     -- As 'geo::Circle::scale', less any parameters.
         Line : Positive;                                   -- That which the directive begins on.
      end record;

   package named_Vectors is new ada.Containers.Vectors (Positive, Named);


   function Names_in (Text : in String) return named_Vectors.Vector;
   --
   -- The names which the directives of the Text of an interface file act on, of the directives
   -- which SWIG passes over without a word where nothing has the name: '%ignore', '%rename',
   -- '%warnfilter', '%feature' and '%newobject'. Not those of a comment, of the code of a block
   -- ('%{ ... %}'), nor of a '%define', whose names may be its parameters. A name which is quoted,
   -- as a pattern is, or which is of an instance of a template, of an operator or of a destructor,
   -- is passed over, as is a directive with no name, as '%feature("director");', which acts on all.

   function own_Text (Text : in String) return String;
   --
   -- The Text of an interface file, less its comments, the directives which Names_in reads and
   -- the code of its blocks, but for those of '%inline': what may declare a name in the interface
   -- file itself, which SWIG binds. Each line keeps its end.


end swig4ada_GUI.Directive;
