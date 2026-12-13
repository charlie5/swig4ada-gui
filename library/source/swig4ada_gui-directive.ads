with
     swig4ada_GUI.Filenames,
     swig4ada_GUI.Header,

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


   function name_Start (Line : in String;   Index : in Positive) return Positive;
   --
   -- That of the first character of the name which the cursor is at the end of, as for Name_at,
   -- but for a scope which it begins with ('::foo'), or the Index where it is at the end of none:
   -- so that of what has been typed of a name, for it to be completed.


   function Completions (Typed : in String;   Names : in Header.Name_Set;
                                                Most  : in Positive) return Filenames.Vector;
   --
   -- Those of the Names, each with its scopes, which may be what has been Typed of one: first
   -- those which begin with it; then those whose last parts are it, as 'geo::Circle::scale' of
   -- 'scale'; then those which begin with it less outer scopes, so that both 'sc' and
   -- 'Circle::sc' are of 'geo::Circle::scale'; then those which do either as the case may be.
   -- Each is in the order of the Names, and there are no more than Most.


   function Explanation_at (Line : in String;   Index : in Positive) return String;
   --
   -- That of what the Line has at the character of the Index, of those of the insert menu: of
   -- the library file which an '%include' names, where the Index is in its name, else of the
   -- directive whose word is there ('%ignore', or '%{' and '%}'). A '%feature' is told of by
   -- the feature which the Line names. "" where there is none, as of a feature which the menu
   -- does not have.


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


   type Extent is
      record
         First : Positive;     -- The index in a text of its first character,
         Last  : Natural;      -- and of its last.
      end record;

   type named_Kind is (Ignore, Rename, Warnfilter, Feature, Newobject);     -- Of the directives which act on a name.

   type Named is
      record
         Kind  : named_Kind;                                 -- That of the directive,
         Name  : ada.Strings.unbounded.unbounded_String;     -- the name which it acts on, as 'geo::Circle::scale', less any parameters,
         Line  : Positive;                                   -- the line which the directive begins on,
         Place : Extent;                                     -- where in the text the Name is,
         Whole : Extent;                                     -- and the directive, from its '%' to its ';', or to the end of its value or its code.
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
   -- The Text of an interface file, less its comments, the directives which Names_in reads, the
   -- lines of '%module', '%include' and '%import', and the code of its blocks, but for those of
   -- '%inline': what may declare a name in the interface file itself, which SWIG binds. Each
   -- line keeps its end.

   function nearest (Names : in named_Vectors.Vector;   Name : in String;
                                                         Line : in Positive) return Natural;
   --
   -- The index among the Names of that which is of the Name and whose directive begins on the
   -- Line, else of that of the Name which is nearest to it, the earlier of two as near. So a
   -- directive is found again after lines are added or taken out above it. Zero for none.

   function names_Member (Names : in named_Vectors.Vector;   Member : in String;
                                                              Kind   : in named_Kind) return Boolean;
   --
   -- Whether one of the Names, of a directive which SWIG keeps where it keeps one of the Kind,
   -- names the Member of a class itself, as 'Circle::area' or 'geo::Circle::area' do
   -- 'geo::Circle::area', so that SWIG does not give the Member that of the Kind which a
   -- directive gives the same member of a class which the Member's class is derived from.
   -- '%ignore' and '%rename' are kept alike. A '%feature' is never taken to, as the feature
   -- which it names is not read, and only one of the same feature is kept.

   type Change is
      record
         Name : ada.Strings.unbounded.unbounded_String;     -- That which a directive acts on,
         Line : Positive;                                   -- the line which the directive began on when its name was checked,
         To   : ada.Strings.unbounded.unbounded_String;     -- and the name to change it to, or "" to remove the directive.
      end record;

   package change_Vectors is new ada.Containers.Vectors (Positive, Change);


   type Edit is
      record
         Place : Extent;                                    -- Of a text,
         By    : ada.Strings.unbounded.unbounded_String;    -- what is to take its place,
         Name  : ada.Strings.unbounded.unbounded_String;    -- and the name of the directive which it changes or removes.
      end record;

   package edit_Vectors is new ada.Containers.Vectors (Positive, Edit);


   function Edits_for (Changes : in change_Vectors.Vector;   Text : in String) return edit_Vectors.Vector;
   --
   -- Those which make the Changes of the names of the directives of the Text, as Names_in reads
   -- it, or remove the directives, as Removal_of would. The directive of each is found as
   -- 'nearest' finds it, so a Change is left out where no directive of its name is left, and only
   -- the first of two which find one directive is made. The last is first, so that each leaves
   -- the places of those after it as they are, and none takes in what the one after it does, as
   -- the blanks between two directives on a line, which the removal of either would take.

   function Removal_of (the_Named : in Named;   Text : in String) return Extent;
   --
   -- What to take out of the Text, as Names_in read it, to remove the directive. Its lines, with
   -- their ends, where it has them to itself, but for blanks, and for a comment after it which
   -- ends on its last line. Else the directive, and the blanks which part it from what is left
   -- of the line.


   ------------
   --- Messages
   --

   function not_Declared (Filename : in String;   the_Named : in Named) return String;
   --
   -- That a name which a directive of an interface file acts on is declared in no header, as
   -- 'foo.i:12: geo::Circle::spin is declared in no header which this file binds.', which
   -- begins with the place, as the messages of swig4ada do, and has no line end.

   function undeclared_Name (Message : in String) return String;
   --
   -- The name which a message of not_Declared tells of, or "" for any other message.

   function not_Seen (Filename : in String;   the_Named : in Named;
                                              Header    : in String;
                                              Line      : in Positive;
                                              Part      : in String;
                                              Part_Line : in Positive) return String;
   --
   -- That a name which a directive of an interface file acts on is declared only in parts of
   -- a header which swig4ada does not see, as 'foo.i:12: win_only is declared only where
   -- swig4ada does not see it: in plat.h, line 4, within '#ifdef _WIN32' of line 3.'. The
   -- Header is the simple name of the header, the Line that of the first declaration, and the
   -- Part the directive which begins the part that it is within, on the Part_Line.

   function unseen_Name (Message : in String) return String;
   --
   -- The name which a message of not_Seen tells of, or "" for any other message.

   function renamed_Message (Filename : in String;   the_Named : in Named;
                                                     Seen      : in String) return String;
   --
   -- That a name which a directive of an interface file acts on is one which a macro of a
   -- header renames, but which swig4ada comes to only after the directive, so that it reads the
   -- directive's name as it is, and the declaration by the name which the macro makes, the
   -- Seen, as 'foo.i:12: u_errorName is renamed to u_errorName_78 by a macro which swig4ada
   -- comes to only after this directive, so the directive does nothing.'.

   function renamed_Name (Message : in String) return String;
   --
   -- The name which a message of renamed_Message tells of, or "" for any other message.

   function renamed_To (Message : in String) return String;
   --
   -- The name which swig4ada sees in its place, which a message of renamed_Message tells of, or
   -- "" for any other message.

   function changed_Message (Filename : in String;   Line : in Positive;
                                                     From : in String;
                                                     To   : in String) return String;
   --
   -- That the name of a directive is changed, as 'foo.i:7: NAV_LIMT is changed to NAV_LIMIT.'.

   function removed_Message (Filename : in String;   Line : in Positive;
                                                     Name : in String) return String;
   --
   -- That a directive is removed, as 'foo.i:8: The directive of geo::Circle::spin is removed.',
   -- where the Line is that which is now where it was.

   type Acted is
      record
         Header  : ada.Strings.unbounded.unbounded_String;     -- The simple name of a header which has what a directive acts on,
         Line    : Positive;                                   -- the line which has it,
         Derived : Boolean := False;                           -- as the same member of a class derived from that which the directive names.
      end record;

   package acted_Vectors is new ada.Containers.Vectors (Positive, Acted);

   type acted_Kind is (Declared,     -- How the headers have what a directive acts on: by its declarations,
                       Defined,      -- by the '#define' of a macro,
                       Mentioned);   -- or by a line which names it, as where a macro declares it.

   function Note (the_Named : in Named;   Places : in acted_Vectors.Vector;
                                          Kind   : in acted_Kind;
                                          is_Own : in Boolean) return String;
   --
   -- What the status tells of a directive while the cursor is on its name: the Places which
   -- have what it acts on, by header, as 'nav.hpp lines 24, 25', the first six of them. Where
   -- there are none, it acts on nothing, unless the interface file declares the name itself
   -- (is_Own), as by '%inline'.

   function not_Found (Filename : in String;   Line : in Positive;
                                               Kind : in String;
                                               Name : in String) return String;
   --
   -- That the file of the Name, which a directive of the Kind ('%include' or '%import') on the
   -- Line of an interface file names, is in none of the folders which swig4ada looks in, as
   -- 'foo.i:3: geo.h, which %include names, is in no folder which swig4ada looks in.'.

   function Summary (Names   : in Natural;   Headers : in Natural;
                     Missing : in Natural;   Sure    : in Natural;
                     Unfound : in Natural := 0;
                     Unseen  : in Natural := 0;
                     Renamed : in Natural := 0) return String;
   --
   -- Of a check of the Names of the directives of an interface file, in its Headers, of which
   -- Missing are declared in none, and Sure of those have but one near name, Unseen are
   -- declared only where swig4ada does not see them, and Renamed are renamed by a macro which
   -- it comes to only after the directive. Unfound files which the interface file includes are
   -- not found, so what they declare is not looked in. Where no header is found, none is
   -- checked.

   function is_of_Check (Message : in String) return Boolean;
   --
   -- Whether the message is one of those above, which a check of the names gives.


end swig4ada_GUI.Directive;
