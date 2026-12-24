with
     swig4ada_GUI.Directive,
     swig4ada_GUI.Header,

     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Directive
is
   use
        Ahven,
        swig4ada_GUI.Directive,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;



   procedure check (Found : in String;   Expected : in String)
   is
   begin
      assert (Found = Expected,   "'" & Found & "' should be '" & Expected & "' ... failed !");
   end check;



   function the_Item (Label : in String) return Item
   is
      use type Vector;

      all_Items : constant Vector := Directives & library_Files;
   begin
      for Each of all_Items
      loop
         if Each.Label = Label
         then
            return Each;
         end if;
      end loop;

      raise program_Error with "No item is labeled '" & Label & "'.";
   end the_Item;



   function Image (Label : in String;   Name : in String) return String
   --
   -- The text put in, with what is selected of it within [].
   --
   is
      the_Insertion : constant Insertion := filled (the_Item (Label), Name);
      Text          : constant String    := to_String (the_Insertion.Text);
   begin
      if the_Insertion.First = 0
      then
         return Text;
      end if;

      return   Text (Text'First            .. the_Insertion.First - 1) & "["
             & Text (the_Insertion.First   .. the_Insertion.Last)      & "]"
             & Text (the_Insertion.Last + 1 .. Text'Last);
   end Image;



   procedure Names_Test
   is
   begin
      check (Name_at ("%ignore Foo::bar;",             14),   "Foo::bar");
      check (Name_at ("int foo (int x);",                8),   "foo");          -- At its end.
      check (Name_at ("int foo (int x);",                5),   "foo");          -- At its start.
      check (Name_at ("std::vector<Bar> f ();",         14),   "Bar");
      check (Name_at ("::geo::Point p;",                 3),   "geo::Point");   -- From the outermost scope.
      check (Name_at ("~Foo ();",                        2),   "~Foo");
      check (Name_at ("Foo",                             4),   "Foo");
      check (Name_at ("Foo",                            10),   "Foo");          -- Past the end.

      check (Name_at ("",                                1),   "");
      check (Name_at ("a  b",                            3),   "");
      check (Name_at ("x = 42;",                         6),   "");
      check (Name_at ("%ignore Foo;",                    3),   "");             -- The word of a directive.
      check (Name_at ("#define FOO 1",                   3),   "");
      check (Name_at ("%include ""foo.h""",             11),   "");             -- A file.
      check (Name_at ("#include <foo.h>",               11),   "");
      check (Name_at ("   %import ""bar.h""",           13),   "");
   end Names_Test;



   procedure filled_Test
   is
   begin
      check (Image ("%ignore name;",             "Foo::bar"),     "%ignore Foo::bar;" & LF);
      check (Image ("%ignore name;",             ""),             "%ignore [name];" & LF);

      check (Image ("%rename (new_name) name;",  "Foo"),          "%rename ([new_name]) Foo;" & LF);
      check (Image ("%rename (new_name) name;",  ""),             "%rename ([new_name]) old_name;" & LF);

      check (Image ("%template (int_Vector) std::vector<int>;",   "geo::Point"),   "%template (Point_Vector) std::vector<geo::Point>;" & LF);
      check (Image ("%template (int_Vector) std::vector<int>;",   ""),             "%template ([int_Vector) std::vector<int]>;" & LF);

      check (Image ("%exceptionclass Class;",    "geo::Failure"), "%exceptionclass geo::Failure;" & LF);
      check (Image ("%exceptionclass Class;",    ""),             "%exceptionclass [Class];" & LF);
      check (Image ("%constant int NAME = 0;",   "MAX"),          "%constant int MAX = [0];" & LF);
      check (Image ("%extend Class { ... }",     "Shape"),        "%extend Shape" & LF & "{" & LF & "[   // The functions to add, with their code.]" & LF & "}" & LF);

      check (Image ("%include ""header.h""",     "Foo"),          "%include ""[header.h]""" & LF);     -- It takes no name.
      check (Image ("%inline %{ ... %}",         ""),             "%inline %{" & LF & "[// Declarations, with their code.]" & LF & "%}" & LF);
      check (Image ("%include <std_vector.i>",   ""),             "%include <std_vector.i>" & LF);
   end filled_Test;



   procedure Place_Test
   is
   begin
      assert (Place_for ("",                     1) = Within,   "A blank line ... failed !");
      assert (Place_for ("   ",                  2) = Within,   "Spaces ... failed !");
      assert (Place_for ("%include ""a.h""",     1) = Before,   "At the start ... failed !");
      assert (Place_for ("%include ""a.h""",     5) = Before,   "Within ... failed !");
      assert (Place_for ("%include ""a.h""",    15) = After,    "At the end ... failed !");
   end Place_Test;



   procedure Lists_Test
   --
   -- Each item can be shown and put in.
   --
   is
      type Lists is array (Positive range <>) of Vector;

      the_Lists : constant Lists := [Directives, library_Files];
      Names     : constant array (1 .. 2) of unbounded_String := [null_unbounded_String, to_unbounded_String ("Foo")];
   begin
      for the_List of the_Lists
      loop
         declare
            last_Group : Positive := 1;
         begin
            for Each of the_List
            loop
               declare
                  Label : constant String := to_String (Each.Label);
               begin
                  assert (Each.Group >= last_Group,                       "'" & Label & "' is out of its group ... failed !");
                  assert (Index (Each.Label,       [1 => LF]) = 0,        "'" & Label & "' is of one line ... failed !");
                  assert (Index (Each.Explanation, [1 => LF]) = 0,        "'" & Label & "' is explained on one line ... failed !");
                  assert (Length (Each.Explanation) in 10 .. 140,         "'" & Label & "' is explained briefly ... failed !");
                  assert ((Each.Example = "") = (Index (Each.Text, "@") = 0),   "'" & Label & "' takes a name if it has an example ... failed !");

                  for Name of Names
                  loop
                     declare
                        Selected : constant unbounded_String := (if Name = "" or else Each.Example = ""
                                                                 then Each.unnamed_Selected
                                                                 else Each.named_Selected);
                     begin
                        assert (Selected = "" or else filled (Each, to_String (Name)).First /= 0,
                                "'" & Label & "' has what it selects ... failed !");
                     end;
                  end loop;

                  last_Group := Each.Group;
               end;
            end loop;
         end;
      end loop;
   end Lists_Test;



   procedure named_Test
   is
      Text : constant String :=   "%module foo"                                                          & LF     --  1
                                & "// %ignore in_comment;"                                               & LF     --  2
                                & "/* %ignore in_block_comment; */"                                      & LF     --  3
                                & "%ignore geo::Circle::scale;"                                          & LF     --  4
                                & "%rename (shape_area) geo::Shape::area;"                               & LF     --  5
                                & "%rename(""new"") ""quoted"";"                                         & LF     --  6
                                & "%warnfilter(861, 862) bar (int) const;"                               & LF     --  7
                                & "%feature(""director"");"                                              & LF     --  8
                                & "%feature(""notabstract"") Shape;"                                     & LF     --  9
                                & "%feature(""docstring"") Shape::x ""Not %ignore in_string; (nor ')'"";" & LF     -- 10
                                & "%newobject ::make;"                                                   & LF     -- 11
                                & "%ignore Foo::operator==;"                                             & LF     -- 12
                                & "%ignore Foo::~Foo;"                                                   & LF     -- 13
                                & "%ignore std::vector<int>::size;"                                      & LF     -- 14
                                & "%{"                                                                   & LF     -- 15
                                & "%ignore in_code;"                                                     & LF     -- 16
                                & "%}"                                                                   & LF     -- 17
                                & "%define IGNORE(name)"                                                 & LF     -- 18
                                & "%ignore name;"                                                        & LF     -- 19
                                & "%enddef"                                                              & LF     -- 20
                                & "%ignore"                                                              & LF     -- 21
                                & "   on_next_line; %ignore second_on_line;"                             & LF     -- 22
                                & "%inline %{"                                                           & LF     -- 23
                                & "int inlined (void);"                                                  & LF     -- 24
                                & "%}"                                                                   & LF     -- 25
                                & "%ignore 1;"                                                           & LF     -- 26
                                & "%ignorewarn(""Not this one"") foo;"                                   & LF     -- 27
                                & "%feature(""docstring"") Esc ""A \""quoted %ignore inside;\"" one"";" & LF     -- 28
                                & "%rename(""odd)name"") pq;"                                            & LF     -- 29
                                & "%ignore last";                                                                 -- 30

      function "+" (Text : in String) return unbounded_String renames to_unbounded_String;

      Expected : constant array (Positive range <>) of unbounded_String
        := [+"geo::Circle::scale",   +"geo::Shape::area",   +"bar",
            +"Shape",                +"Shape::x",           +"make",
            +"on_next_line",         +"second_on_line",     +"Esc",
            +"pq",                   +"last"];
      Lines    : constant array (Positive range <>) of Positive := [4, 5, 7, 9, 10, 11, 21, 22, 28, 29, 30];
      Kinds    : constant array (Positive range <>) of named_Kind
        := [Ignore,    Rename,    Warnfilter,
            Feature,   Feature,   Newobject,
            Ignore,    Ignore,    Feature,
            Rename,    Ignore];
      Wholes   : constant array (Positive range <>) of unbounded_String
        := [+"%ignore geo::Circle::scale;",
            +"%rename (shape_area) geo::Shape::area;",
            +"%warnfilter(861, 862) bar (int) const;",
            +"%feature(""notabstract"") Shape;",
            +"%feature(""docstring"") Shape::x ""Not %ignore in_string; (nor ')'"";",
            +"%newobject ::make;",
            +"%ignore" & LF & "   on_next_line;",
            +"%ignore second_on_line;",
            +"%feature(""docstring"") Esc ""A \""quoted %ignore inside;\"" one"";",
            +"%rename(""odd)name"") pq;",
            +"%ignore last"];

      Names    : constant named_Vectors.Vector := Names_in (Text);
      Own      : constant String               := own_Text (Text);


      function Line_of (the_Text : in String;   Number : in Positive) return String
      is
         use ada.Strings.fixed;

         First : Positive := the_Text'First;
         Last  : Natural;
      begin
         for Each in 2 .. Number
         loop
            First := Index (the_Text, [1 => LF], From => First) + 1;
         end loop;

         Last := Index (the_Text, [1 => LF], From => First);
         return the_Text (First .. (if Last = 0 then the_Text'Last else Last - 1));
      end Line_of;

   begin
      assert (Natural (Names.Length) = Expected'Length,   "there are" & Names.Length'Image & " names ... failed !");

      for Each in Expected'Range
      loop
         check  (to_String (Names (Each).Name), to_String (Expected (Each)));
         assert (Names (Each).Line = Lines (Each),   to_String (Expected (Each)) & " is on line" & Names (Each).Line'Image & " ... failed !");
         assert (Names (Each).Kind = Kinds (Each),   to_String (Expected (Each)) & " is of " & Names (Each).Kind'Image & " ... failed !");
         check  (Text (Names (Each).Place.First .. Names (Each).Place.Last),   to_String (Expected (Each)));
         check  (Text (Names (Each).Whole.First .. Names (Each).Whole.Last),   to_String (Wholes   (Each)));
      end loop;

      assert (ada.Strings.fixed.Count (Own, [1 => LF]) = 29,   "the lines are not kept ... failed !");

      check (Line_of (Own, 24), "int inlined (void);");                 -- What is not read is kept, as is code which is bound,
      check (Line_of (Own,  1), [1 .. 11 => ' ']);                      -- but not the name of the module,
      check (Line_of (Own,  4), [1 .. 26 => ' '] & ";");                -- What is read is not,
      check (Line_of (Own,  5), [1 .. 37 => ' '] & ";");
      check (Line_of (Own,  6), [1 .. 15 => ' '] & """quoted"";");      -- up to where its name would be,
      check (Line_of (Own,  8), [1 .. 20 => ' '] & ";");
      check (Line_of (Own, 22), [1 .. 15 => ' '] & ";" & [1 .. 23 => ' '] & ";");
      check (Line_of (Own, 16), [1 .. 16 => ' ']);                      -- nor code which is not bound,
      check (Line_of (Own,  3), [1 .. 31 => ' ']);                      -- nor a comment, though all else keeps its place.

      check (own_Text ("%include ""extra.h""" & LF & "  %import(module=""m"") <a.h>" & LF & "%includes x;" & LF & "%" & LF & "int x;"),     -- Nor the file of an inclusion.
             [1 .. 18 => ' '] & LF & [1 .. 27 => ' '] & LF & "%includes x;" & LF & "%" & LF & "int x;");
   end named_Test;



   procedure removal_Test
   is
      CR : constant Character := ada.Characters.latin_1.CR;

      Text : constant String :=   "%module foo"                                        & LF     --  1
                                & "%ignore alone;"                                     & LF     --  2
                                & "   %ignore indented;   // Gone in 2.0."             & LF     --  3
                                & "int x; %ignore after_code;"                         & LF     --  4
                                & "%ignore before_code; int y;"                        & LF     --  5
                                & "%ignore first_of_two;  %ignore second_of_two;"      & LF     --  6
                                & "%ignore with_block; /* begins"                      & LF     --  7
                                & "ends */"                                            & LF     --  8
                                & "%feature(""except"") with_code {"                   & LF     --  9
                                & "  try { $action } catch (...) { return; }"          & LF     -- 10
                                & "}"                                                  & LF     -- 11
                                & "%feature(""except"") with_block_code %{ $action %}" & LF     -- 12
                                & "%ignore no_end"                                     & LF     -- 13
                                & "%ignore crlf;" & CR                                 & LF     -- 14
                                & "%ignore on_line; /* closed */  "                    & LF     -- 15
                                & "int z;  %ignore between; int w;"                    & LF     -- 16
                                & "%ignore last;";                                              -- 17

      Names : constant named_Vectors.Vector := Names_in (Text);


      procedure check_Removal (Name : in String;   Expected : in String)
      is
         Index : constant Natural := nearest (Names, Name, Line => 1);
      begin
         assert (Index /= 0,   Name & " is not found ... failed !");

         declare
            Removal : constant Extent := Removal_of (Names (Index), Text);
         begin
            check (Text (Removal.First .. Removal.Last), Expected);
         end;
      end check_Removal;

   begin
      check_Removal ("alone",           "%ignore alone;" & LF);                                  -- Its line,
      check_Removal ("indented",        "   %ignore indented;   // Gone in 2.0." & LF);          -- with a comment after it,
      check_Removal ("on_line",         "%ignore on_line; /* closed */  " & LF);
      check_Removal ("crlf",            "%ignore crlf;" & CR & LF);
      check_Removal ("last",            "%ignore last;");
      check_Removal ("after_code",      " %ignore after_code;");                                 -- else it and the blanks which part it from the rest,
      check_Removal ("before_code",     "%ignore before_code; ");
      check_Removal ("first_of_two",    "%ignore first_of_two;  ");
      check_Removal ("second_of_two",   "  %ignore second_of_two;");
      check_Removal ("between",         "%ignore between; ");
      check_Removal ("with_block",      "%ignore with_block; ");                                 -- but not a part of a comment.
      check_Removal ("with_code",       "%feature(""except"") with_code {" & LF                  -- With the code which it ends with.
                                      & "  try { $action } catch (...) { return; }" & LF
                                      & "}" & LF);
      check_Removal ("with_block_code", "%feature(""except"") with_block_code %{ $action %}" & LF);
      check_Removal ("no_end",          "%ignore no_end" & LF);                                  -- Where it has no end, as far as it goes.
   end removal_Test;



   procedure nearest_Test
   is
      Text : constant String :=   "%ignore a;"      & LF     -- 1
                                & "%ignore b;"      & LF     -- 2
                                & "%ignore a;"      & LF     -- 3
                                & ""                & LF     -- 4
                                & "%rename(x) a;"   & LF;    -- 5

      Names : constant named_Vectors.Vector := Names_in (Text);
   begin
      assert (nearest (Names, "a", Line => 3) = 3,   "that on the line is not found ... failed !");
      assert (nearest (Names, "a", Line => 5) = 4,   "that on the last line is not found ... failed !");
      assert (nearest (Names, "a", Line => 2) = 1,   "the earlier of two as near is not found ... failed !");
      assert (nearest (Names, "a", Line => 4) = 3,   "the earlier of two as near is not found ... failed !");
      assert (nearest (Names, "b", Line => 9) = 2,   "the nearest is not found ... failed !");
      assert (nearest (Names, "c", Line => 1) = 0,   "a name which no directive has is found ... failed !");
   end nearest_Test;



   procedure names_Member_Test
   is
      Text : constant String :=   "%rename(spin) Circle::scale;"        & LF
                                & "%newobject geo::Circle::make;"       & LF
                                & "%feature(""f"") geo::Circle::area;"  & LF
                                & "%ignore draw;"                       & LF;

      Names : constant named_Vectors.Vector := Names_in (Text);
   begin
      assert (    names_Member (Names, "geo::Circle::scale", Ignore),       "a rename does not name the member for an ignore ... failed !");
      assert (    names_Member (Names, "geo::Circle::scale", Rename),       "it does not name the member for a rename ... failed !");
      assert (not names_Member (Names, "geo::Circle::scale", Newobject),    "it names the member for a newobject ... failed !");
      assert (not names_Member (Names, "geo::Ring::scale",   Rename),       "it names the member of another class ... failed !");
      assert (not names_Member (Names, "geo::OvalCircle::scale", Rename),   "it names the member of a class whose name ends alike ... failed !");
      assert (    names_Member (Names, "geo::Circle::make",  Newobject),    "a newobject does not name the member for a newobject ... failed !");
      assert (not names_Member (Names, "geo::Circle::make",  Ignore),       "it names the member for an ignore ... failed !");
      assert (not names_Member (Names, "geo::Circle::area",  Feature),      "a feature names the member, though its feature is not read ... failed !");
      assert (not names_Member (Names, "geo::Circle::draw",  Ignore),       "a name of no class names the member ... failed !");
   end names_Member_Test;



   procedure Note_Test
   is
      the_Named : constant Named := (Kind  => Rename,
                                     Name  => to_unbounded_String ("geo::Shape::area"),
                                     Line  => 7,
                                     Place => (1, 1),
                                     Whole => (1, 1));

      function At_Line (Header : in String;   Line    : in Positive;
                                              Derived : in Boolean := False) return Acted
      is (to_unbounded_String (Header), Line, Derived);

      Prefix : constant String := "%rename of geo::Shape::area: ";
   begin
      check (Note (the_Named, [], Declared, is_Own => False),
             Prefix & "no header which this file binds declares it, so the directive does nothing.");
      check (Note (the_Named, [], Declared, is_Own => True),
             Prefix & "no header which this file binds declares it, but the file names it outside its directives, as %inline may declare it.");
      check (Note (the_Named, [At_Line ("nav.hpp", 15)], Declared, is_Own => False),
             Prefix & "1 declaration, nav.hpp line 15. F12 shows it.");
      check (Note (the_Named, [At_Line ("nav.hpp", 23, Derived => True)], Declared, is_Own => False),
             Prefix & "1 declaration, nav.hpp line 23, in a derived class. F12 shows it.");
      check (Note (the_Named, [At_Line ("nav.hpp", 15), At_Line ("nav.hpp", 23, Derived => True), At_Line ("more.h", 3)], Declared, is_Own => False),
             Prefix & "3 declarations, nav.hpp lines 15, 23; more.h line 3, 1 of them in a derived class. F12 shows each in turn.");
      check (Note (the_Named, [At_Line ("a.h", 1, True), At_Line ("a.h", 2, True)], Declared, is_Own => False),
             Prefix & "2 declarations, a.h lines 1, 2, all in derived classes. F12 shows each in turn.");
      check (Note (the_Named, [At_Line ("a.h", 1), At_Line ("a.h", 2, True), At_Line ("b.h", 3, True), At_Line ("b.h", 4),
                               At_Line ("b.h", 5), At_Line ("c.h", 6), At_Line ("c.h", 7), At_Line ("c.h", 8)], Declared, is_Own => False),
             Prefix & "8 declarations, a.h lines 1, 2; b.h lines 3, 4, 5; c.h line 6 and 2 more, 2 of them in derived classes. F12 shows each in turn.");
      check (Note (the_Named, [At_Line ("nav.hpp", 3)], Defined, is_Own => False),
             Prefix & "the macro of nav.hpp line 3. F12 shows it.");
      check (Note (the_Named, [At_Line ("png.h", 40)], Mentioned, is_Own => False),
             Prefix & "no declaration of it is seen, but png.h line 40 names it, as where a macro declares it. F12 shows it.");
   end Note_Test;



   procedure Edits_Test
   is
      Text : constant String :=   "%module m"                 & LF     -- 1
                                & "%ignore aa;"               & LF     -- 2
                                & "%rename(x) bb;"            & LF     -- 3
                                & "%ignore aa;"               & LF     -- 4
                                & "%feature(""f"") cc ""v"";" & LF     -- 5
                                & "%ignore dd;  %ignore ee;"  & LF     -- 6
                                & "%ignore ff;"               & LF;    -- 7

      function "+" (Text : in String) return unbounded_String renames to_unbounded_String;

      Changes : constant change_Vectors.Vector := [(+"aa", 2, +"AA"),
                                                   (+"cc", 6, +"CC"),          -- Whose directive has moved since,
                                                   (+"bb", 3, +"BBB"),
                                                   (+"aa", 4, +"A3"),
                                                   (+"zz", 2, +"ZZ"),          -- whose directive is gone,
                                                   (+"aa", 2, +"again"),       -- and a second for one directive.
                                                   (+"ee", 6, +""),            -- Removals, of two on one line,
                                                   (+"dd", 6, +""),
                                                   (+"ff", 7, +"")];           -- and of a line.

      Edits   : constant edit_Vectors.Vector   := Edits_for (Changes, Text);
      Changed :          unbounded_String      := +Text;
   begin
      assert (Natural (Edits.Length) = 7,   "there are" & Edits.Length'Image & " edits ... failed !");

      for Each of Edits     -- In their order, which leaves the places of the rest as they are.
      loop
         replace_Slice (Changed, Each.Place.First, Each.Place.Last, to_String (Each.By));
      end loop;

      check (to_String (Changed),   "%module m"                  & LF
                                  & "%ignore AA;"                & LF
                                  & "%rename(x) BBB;"            & LF
                                  & "%ignore A3;"                & LF
                                  & "%feature(""f"") CC ""v"";"  & LF
                                  & ""                           & LF);
   end Edits_Test;



   procedure Explanation_Test
   --
   -- What the tooltip of a directive tells, by the character under the pointer.
   --
   is
      function of_Item (Label : in String) return String
      is (to_String (the_Item (Label).Explanation));

      Ignore   : constant String := of_Item ("%ignore name;");
      Include  : constant String := of_Item ("%include ""header.h""");
      Block    : constant String := of_Item ("%{ #include ""header.h"" %}");
      Director : constant String := of_Item ("%feature(""director"") Class;");
      String_I : constant String := of_Item ("%include <std_string.i>");
   begin
      check (Explanation_at ("%ignore foo;",     1),    Ignore);          -- At its '%',
      check (Explanation_at ("%ignore foo;",     4),    Ignore);          -- within its word,
      check (Explanation_at ("%ignore foo;",     7),    Ignore);          -- and at its end,
      check (Explanation_at ("%ignore foo;",     8),    "");              -- but not after it,
      check (Explanation_at ("%ignore foo;",     10),   "");              -- nor at its name.
      check (Explanation_at ("  %ignore foo;",   3),    Ignore);
      check (Explanation_at ("%ignore",          7),    Ignore);
      check (Explanation_at ("%ignored x;",      3),    "");              -- Another word.
      check (Explanation_at ("%inc x;",          3),    "");              -- One which only begins that of a directive.
      check (Explanation_at ("%module foo",      2),    "");              -- Not of the menu.
      check (Explanation_at ("%",                1),    "");
      check (Explanation_at ("%ignore foo;",     20),   "");

      check (Explanation_at ("%{",               1),    Block);
      check (Explanation_at ("%{",               2),    Block);
      check (Explanation_at ("%}",               2),    Block);           -- As it ends one.
      check (Explanation_at ("{",                1),    "");

      check (Explanation_at ("%feature(""director"") Foo;",      3),   Director);     -- By the feature,
      check (Explanation_at ("%feature(""notabstract"") Foo;",   3),   of_Item ("%feature(""notabstract"") Class;"));
      check (Explanation_at ("%feature(""nodefault"") Foo;",     3),   "");           -- or none, of one not of the menu.
      check (Explanation_at ("%exceptionclass Foo;",             5),   of_Item ("%exceptionclass Class;"));
      check (Explanation_at ("%noexceptionclass Foo;",           5),   "");           -- Which begins with another word.

      check (Explanation_at ("%include <std_string.i>",    12),   String_I);     -- By the library file,
      check (Explanation_at ("%include <std_string.i>",    10),   String_I);     -- from its '<'
      check (Explanation_at ("%include <std_string.i>",    23),   String_I);     -- to its '>',
      check (Explanation_at ("%include <std_string.i>",     3),   Include);      -- else by the directive.
      check (Explanation_at ("%include <unknown.i>",       12),   "");
      check (Explanation_at ("%include ""std_string.i""",  12),   "");
      check (Explanation_at ("%include <a.i> > x",         17),   "");           -- Not after it.
   end Explanation_Test;



   procedure Messages_Test
   is
      the_Named : constant Named   := (Kind  => Ignore,
                                       Name  => to_unbounded_String ("geo::Circle::spin"),
                                       Line  => 12,
                                       Place => (1, 1),
                                       Whole => (1, 1));
      Message   : constant String  := not_Declared ("foo.i", the_Named);
   begin
      check (Message, "foo.i:12: geo::Circle::spin is declared in no header which this file binds.");
      check (undeclared_Name (Message), "geo::Circle::spin");

      check (undeclared_Name ("foo.i:12: Warning 861: Not bound."), "");
      check (undeclared_Name ("foo.i:12: a b is declared in no header which this file binds."), "");
      check (undeclared_Name ("foo.i:12:  is declared in no header which this file binds."),    "");
      check (undeclared_Name (" is declared in no header which this file binds."),              "");

      declare
         Unseen : constant String := not_Seen ("foo.i", the_Named, Header => "plat.h", Line => 4, Part => "#ifdef _WIN32", Part_Line => 3);
      begin
         check  (Unseen, "foo.i:12: geo::Circle::spin is declared only where swig4ada does not see it: in plat.h, line 4, within '#ifdef _WIN32' of line 3.");
         check  (unseen_Name (Unseen),  "geo::Circle::spin");
         check  (undeclared_Name (Unseen), "");
         check  (unseen_Name (Message), "");
         assert (is_of_Check (Unseen),  "that of not_Seen is not of a check ... failed !");

         check (unseen_Name ("foo.i:12: a b is declared only where swig4ada does not see it: in a.h, line 1, within '#if 0' of line 1."), "");
         check (unseen_Name ("foo.i:12:  is declared only where swig4ada does not see it: in a.h, line 1, within '#if 0' of line 1."),  "");
         check (unseen_Name ("geo is declared only where swig4ada does not see it: in a.h, line 1, within '#if 0' of line 1."),         "");
      end;

      declare
         Renamed : constant String := renamed_Message ("foo.i", the_Named, Seen => "geo::Circle::spin_78");
         Tail    : constant String := " by a macro which swig4ada comes to only after this directive, so the directive does nothing.";
      begin
         check  (Renamed, "foo.i:12: geo::Circle::spin is renamed to geo::Circle::spin_78" & Tail);
         check  (renamed_Name (Renamed),  "geo::Circle::spin");
         check  (renamed_To   (Renamed),  "geo::Circle::spin_78");
         check  (unseen_Name  (Renamed),  "");
         check  (renamed_Name (Message),  "");
         check  (renamed_To   (Message),  "");
         assert (is_of_Check (Renamed),   "that of renamed_Message is not of a check ... failed !");

         check (renamed_Name ("foo.i:12: a b is renamed to c" & Tail),  "");     -- A name of two words,
         check (renamed_Name ("foo.i:12: a is renamed to b c" & Tail),  "");
         check (renamed_Name ("foo.i:12:  is renamed to c" & Tail),     "");     -- or none,
         check (renamed_To   ("foo.i:12:  is renamed to c" & Tail),     "");
         check (renamed_Name ("foo.i:12: a is renamed to " & Tail),     "");
         check (renamed_Name ("foo.i:12: is renamed to c" & Tail),      "");
         check (renamed_Name ("a is renamed to c" & Tail),              "");     -- no place,
         check (renamed_Name ("foo.i:12: a is renamed to c."),          "");     -- or another end.
         check (renamed_Name ("foo.i:12: a is renamed to c" & Tail (Tail'First .. Tail'Last - 1) & "!"),  "");
         check (renamed_Name (Tail),                                    "");
      end;

      check (changed_Message ("foo.i", 7, "NAV_LIMT", "NAV_LIMIT"), "foo.i:7: NAV_LIMT is changed to NAV_LIMIT.");

      check (Summary (7, 2, 0, 0), "Checked 7 names of directives, in 2 headers: each is declared.");
      check (Summary (7, 2, 0, 0, Unseen => 1), "Checked 7 names of directives, in 2 headers: each is declared."
                                              & " 1 is declared only where swig4ada does not see it, so its directive does nothing.");
      check (Summary (7, 2, 0, 0, Renamed => 1), "Checked 7 names of directives, in 2 headers: each is declared."
                                               & " 1 is renamed by a macro which swig4ada comes to only after its directive, so that does nothing."
                                               & " The menu of its message changes it to the name which swig4ada sees.");
      check (Summary (7, 2, 0, 0, Unseen => 1, Renamed => 2), "Checked 7 names of directives, in 2 headers: each is declared."
                                                            & " 1 is declared only where swig4ada does not see it, so its directive does nothing."
                                                            & " 2 are renamed by macros which swig4ada comes to only after their directives, so those do nothing either."
                                                            & " The menu of a message changes each to the name which swig4ada sees.");
      check (Summary (7, 2, 0, 0, Unseen => 1, Renamed => 1), "Checked 7 names of directives, in 2 headers: each is declared."
                                                            & " 1 is declared only where swig4ada does not see it, so its directive does nothing."
                                                            & " 1 is renamed by a macro which swig4ada comes to only after its directive, so that does nothing either."
                                                            & " The menu of its message changes it to the name which swig4ada sees.");
      check (Summary (7, 2, 1, 0, Renamed => 1), "Checked 7 names of directives, in 2 headers: 1 is not, so its directive does nothing, unless a macro makes the name."
                                               & " 1 is renamed by a macro which swig4ada comes to only after its directive, so that does nothing either."
                                               & " The menu of its message changes it to the name which swig4ada sees.");
      check (Summary (7, 2, 1, 0, Unseen => 2), "Checked 7 names of directives, in 2 headers: 1 is not, so its directive does nothing, unless a macro makes the name."
                                              & " 2 are declared only where swig4ada does not see them, so their directives do nothing either.");
      check (Summary (1, 1, 1, 1), "Checked 1 name of directives, in 1 header: 1 is not, so its directive does nothing, unless a macro makes the name."
                                 & " It has but one near name, and the menu of its message changes it to that.");
      check (Summary (7, 2, 6, 1), "Checked 7 names of directives, in 2 headers: 6 are not, so their directives do nothing, unless a macro makes the name."
                                 & " 1 of them has but one near name, and the menu of its message changes it to that.");
      check (Summary (7, 2, 6, 4), "Checked 7 names of directives, in 2 headers: 6 are not, so their directives do nothing, unless a macro makes the name."
                                 & " 4 of them have but one near name, and the menu of a message changes each to it.");

      assert (is_of_Check (Message),                                          "that of not_Declared is not of a check ... failed !");     -- Each message of a check,
      assert (is_of_Check (changed_Message ("foo.i", 7, "a::b", "a::c")),     "that of changed_Message is not of a check ... failed !");
      assert (is_of_Check (Summary (7, 2, 6, 4)),                             "a summary is not of a check ... failed !");

      assert (not is_of_Check ("foo.i:12: Warning 861: Not bound."),           "a warning is of a check ... failed !");                    -- but no other.
      assert (not is_of_Check ("Checked the wrapper."),                        "another which begins alike is of a check ... failed !");
      assert (not is_of_Check ("foo.i:7: the type is changed to int."),        "one with more words is of a check ... failed !");
      assert (not is_of_Check ("foo.i:7: a is changed to bc"),                 "one with no full stop is of a check ... failed !");
      assert (not is_of_Check ("foo.i:7: a is changed to ."),                  "one with no new name is of a check ... failed !");
      assert (not is_of_Check ("foo.i:7: a is changed to b c."),               "one with a new name of two words is of a check ... failed !");
      assert (not is_of_Check ("name is changed to b."),                       "one with no place is of a check ... failed !");

      check  (removed_Message ("foo.i", 8, "geo::Circle::spin"), "foo.i:8: The directive of geo::Circle::spin is removed.");
      assert (is_of_Check (removed_Message ("foo.i", 8, "a::b")),                    "that of removed_Message is not of a check ... failed !");
      assert (not is_of_Check ("foo.i:8: The directive of  is removed."),            "one with no name is of a check ... failed !");
      assert (not is_of_Check ("foo.i:8: The directive of a b is removed."),         "one with a name of two words is of a check ... failed !");
      assert (not is_of_Check ("foo.i:8: The directive of geo::spin is removed"),    "one with no full stop is of a check ... failed !");
      assert (not is_of_Check ("The directive of a is removed."),                    "one with no place is of a check ... failed !");

      check  (not_Found ("foo.i", 3, "%include", "geo.h"),   "foo.i:3: geo.h, which %include names, is in no folder which swig4ada looks in.");
      check  (not_Found ("foo.i", 4, "%import",  "a b.h"),   "foo.i:4: a b.h, which %import names, is in no folder which swig4ada looks in.");
      assert (is_of_Check (not_Found ("foo.i", 3, "%include", "geo.h")),                  "that of not_Found is not of a check ... failed !");
      assert (not is_of_Check ("foo.i:3: geo.h is in no folder which swig4ada looks in."), "one which names no directive is of a check ... failed !");
      assert (not is_of_Check (", which %include names, is in no folder which swig4ada looks in"),  "one with no full stop is of a check ... failed !");

      check (Summary (7, 2, 0, 0, Unfound => 1), "Checked 7 names of directives, in 2 headers: each is declared."
                                               & " 1 file which this file includes is not found, so what it declares is not looked in.");
      check (Summary (7, 2, 6, 0, Unfound => 2), "Checked 7 names of directives, in 2 headers: 6 are not, so their directives do nothing, unless a macro makes the name."
                                               & " 2 files which this file includes are not found, so what they declare is not looked in.");
      check (Summary (7, 0, 0, 0, Unfound => 1), "Checked no name of directives, in no header, as 1 file which this file includes is not found.");     -- None is checked,
      check (Summary (7, 0, 0, 0, Unfound => 3), "Checked no name of directives, in no header, as 3 files which this file includes are not found.");  -- with none found.
      assert (is_of_Check (Summary (7, 0, 0, 0, Unfound => 3)),                             "a summary of none checked is not of a check ... failed !");
   end Messages_Test;



   procedure Completion_Test
   is
      Names : swig4ada_GUI.Header.Name_Set;


      procedure check_Start (Line : in String;   Index : in Positive;   Expected : in Positive)
      is
         Found : constant Positive := name_Start (Line, Index);
      begin
         assert (Found = Expected,   "The name of '" & Line & "' at" & Index'Image & " starts at" & Found'Image
                                   & ", not" & Expected'Image & " ... failed !");
      end check_Start;


      function Image (Typed : in String;   Most : in Positive := 10) return String
      --
      -- Those offered for what is Typed, each as 'name|'.
      --
      is
         Result : unbounded_String;
      begin
         for Each of Completions (Typed, Names, Most)
         loop
            append (Result, Each & "|");
         end loop;

         return to_String (Result);
      end Image;


      Line : constant String := "abc foo";

   begin
      check_Start ("%ignore geo::Ci",                  16,   9);
      check_Start ("%rename (sc) geo::Circle::scale;", 32,  14);
      check_Start ("%ignore ",                          9,   9);     -- None is typed.
      check_Start ("%ignore ::geo",                    14,  11);     -- Less the outermost scope,
      check_Start ("%ignore ::",                       11,  11);
      check_Start ("%ignore ::",                       10,  10);     -- Between them.
      check_Start ("foo",                               2,   1);     -- Within a name,
      check_Start ("foo",                              10,   1);     -- or past the end.
      check_Start ("",                                  1,   1);
      check_Start (Line (5 .. 7),                       8,   5);     -- Of a slice.
      check_Start (Line (5 .. 7),                       5,   5);

      Names.include ("NAV_LIMIT");
      Names.include ("Scale");
      Names.include ("geo::Circle");
      Names.include ("geo::Circle::scale");
      Names.include ("geo::Circle::scales");
      Names.include ("geo::scaled");
      Names.include ("xmlFreeDoc");
      Names.include ("xmlfree");

      check (Image ("geo::Circle::sc"),  "geo::Circle::scale|geo::Circle::scales|");
      check (Image ("sc"),               "geo::Circle::scale|geo::Circle::scales|geo::scaled|Scale|");     -- Less outer scopes, then the case aside.
      check (Image ("Circle::"),         "geo::Circle::scale|geo::Circle::scales|");
      check (Image ("Scale"),            "Scale|geo::Circle::scale|geo::Circle::scales|geo::scaled|");
      check (Image ("xmlfree"),          "xmlfree|xmlFreeDoc|");
      check (Image ("zz"),               "");
      check (Image ("",    Most => 3),   "NAV_LIMIT|Scale|geo::Circle|");                                     -- All, but no more than Most,
      check (Image ("sc",  Most => 2),   "geo::Circle::scale|geo::Circle::scales|");
      check (Image ("geo", Most => 2),   "geo::Circle|geo::Circle::scale|");

      Names.include ("a::Box::scale_by");
      Names.include ("z::scale");

      check (Image ("scale"),            "geo::Circle::scale|z::scale|a::Box::scale_by|geo::Circle::scales|geo::scaled|Scale|");     -- Those whose last parts are it,
      check (Image ("Circle::scale"),    "geo::Circle::scale|geo::Circle::scales|");                                               -- with scopes too,
      check (Image ("scale", Most => 1), "geo::Circle::scale|");                                                                   -- ahead of the rest.
   end Completion_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Directive Tests");

      Framework.add_test_Routine (T, Names_Test   'Access, "Names Test");
      Framework.add_test_Routine (T, filled_Test  'Access, "filled Test");
      Framework.add_test_Routine (T, Place_Test   'Access, "Place Test");
      Framework.add_test_Routine (T, Lists_Test   'Access, "Lists Test");
      Framework.add_test_Routine (T, named_Test   'Access, "named Test");
      Framework.add_test_Routine (T, removal_Test 'Access, "removal Test");
      Framework.add_test_Routine (T, nearest_Test 'Access, "nearest Test");
      Framework.add_test_Routine (T, names_Member_Test'Access, "names_Member Test");
      Framework.add_test_Routine (T, Note_Test    'Access, "Note Test");
      Framework.add_test_Routine (T, Edits_Test   'Access, "Edits Test");
      Framework.add_test_Routine (T, Messages_Test'Access, "Messages Test");
      Framework.add_test_Routine (T, Explanation_Test'Access, "Explanation Test");
      Framework.add_test_Routine (T, Completion_Test 'Access, "Completion Test");
   end initialize;


end swig4ada_GUI_Tests.Directive;
