with
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Header,

     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Declaration
is
   use
        Ahven,
        swig4ada_GUI.Declaration,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure check_Types (Text : in String;   Expected : in String)
   --
   -- Each of those expected is as 'Name = Text', with a '|' after it.
   --
   is
      Image : unbounded_String;
   begin
      for Each of Types (Text)
      loop
         append (Image, Each.Name & " = " & Each.Text & '|');
      end loop;

      check (to_String (Image), Expected);
   end check_Types;



   procedure Types_Test
   is
   begin
      check_Types ("typedef struct _Doc Doc;",                       "Doc = typedef struct _Doc Doc;|");
      check_Types ("typedef Doc *DocPtr;",                           "DocPtr = typedef Doc *DocPtr;|");
      check_Types ("typedef int" & LF & "   Count;  /* Of. */",      "Count = typedef int Count;|");
      check_Types ("typedef char Name[20];",                         "Name = typedef char Name[20];|");
      check_Types ("typedef int (*Compare) (const void *a, int b);", "Compare = typedef int (*Compare) (const void *a, int b);|");
      check_Types ("struct Foo;",                                    "Foo = struct Foo;|");
      check_Types ("struct Foo { struct Bar *bar; int i; };",        "Foo = struct Foo;|");
      check_Types ("class API_EXPORT Foo final : public Bar {};",    "Foo = class Foo;|");
      check_Types ("using Count = unsigned int;",                    "Count = using Count = unsigned int;|");
   end Types_Test;



   procedure Structures_Test
   --
   -- Those which are defined in a typedef.
   --
   is
   begin
      check_Types ("typedef struct { int i; } Foo;",           "Foo = struct Foo;|");
      check_Types ("typedef struct _Foo { int i; } Foo;",      "Foo = struct Foo;|");
      check_Types ("typedef struct { int i; } Foo, *FooPtr;",  "Foo = struct Foo;|");
      check_Types ("typedef struct { int i; } Foo [1];",       "");     -- An array is no structure.
   end Structures_Test;



   procedure Others_Test
   --
   -- What is not a type, or can not be declared alone.
   --
   is
   begin
      check_Types ("",                                           "");
      check_Types ("int f (struct Foo *foo);",                   "");
      check_Types ("struct Foo *f (void);",                      "");
      check_Types ("struct Foo the_Foo;",                        "");
      check_Types ("extern int i;",                              "");
      check_Types ("enum Colour {Red, Green};",                  "");
      check_Types ("typedef enum {Red, Green} Colour;",          "");
      check_Types ("#define Foo struct Bar;" & LF & "int i;",    "");
      check_Types ("// struct Foo;",                             "");
      check_Types ("template <class T> class Foo {};",           "");
      check_Types ("struct Foo { typedef int Count; class Bar {}; };   struct After;",
                   "Foo = struct Foo;|After = struct After;|");
      check_Types ("void f (void) { struct Foo {int i;}; }   struct After;",
                   "After = struct After;|");
   end Others_Test;



   procedure Conditions_Test
   --
   -- A type which is declared in two ways is there twice.
   --
   is
   begin
      check_Types (  "#ifdef WIDE"         & LF
                   & "typedef long Limb;"  & LF
                   & "#else"               & LF
                   & "typedef int Limb;"   & LF
                   & "#endif"              & LF
                   & "typedef int  Limb;",
                   "Limb = typedef long Limb;|Limb = typedef int Limb;|");
   end Conditions_Test;



   procedure Namespaces_Test
   is
   begin
      check_Types (  "namespace a {"                    & LF
                   & "   class One;"                    & LF
                   & "   namespace b { struct Two {}; }" & LF
                   & "}"                                & LF
                   & "namespace c::d { class Three; }"  & LF
                   & "extern ""C"" { struct Four; }"    & LF
                   & "class Five;",
                     "a::One = namespace a { class One; }|"
                   & "a::b::Two = namespace a { namespace b { struct Two; } }|"
                   & "c::d::Three = namespace c { namespace d { class Three; } }|"
                   & "Four = struct Four;|"
                   & "Five = class Five;|");
   end Namespaces_Test;



   procedure Subject_Test
   is
      Text : constant String :=   "int f (int i);"                           & LF
                                & "extern Foo *made"                         & LF
                                & "   (void);"                               & LF
                                & "extern int count;"                        & LF
                                & "EXPORT (1, void, hidden, (int i));"       & LF;


      function in_C (Name : in String;   Line : in Positive) return String
      is (Subject (Text, Name, Line, is_CPP => False));

   begin
      check (in_C ("f",      1),   "f");
      check (in_C ("made",   2),   "made");
      check (in_C ("count",  4),   "count");
      check (in_C ("hidden", 5),   "hidden");     -- A macro declares it.
      check (in_C ("g",      1),   "");
   end Subject_Test;



   procedure Overloads_Test
   is
      Text : constant String :=   "/* Of"                                    & LF
                                & "   several lines. */"                     & LF
                                & "namespace N {"                            & LF
                                & "class Foo {"                              & LF
                                & "public:"                                  & LF
                                & "   int f ( int i,"                        & LF
                                & "           int j = g (3) ) const;"        & LF
                                & "   int f (char c) { return f (1, 2); }"   & LF
                                & "   struct Bar { void f (); };"            & LF
                                & "   static int total;"                     & LF
                                & "};"                                       & LF
                                & "int f (Foo &foo);"                        & LF
                                & "}"                                        & LF
                                & "int f (N::Foo *foo);"                     & LF;


      function in_CPP (Name : in String;   Line : in Positive) return String
      is (Subject (Text, Name, Line, is_CPP => True));

   begin
      check (in_CPP ("f",      6),   "N::Foo::f (int i, int j = g (3)) const");
      check (in_CPP ("f",      8),   "N::Foo::f (char c)");
      check (in_CPP ("f",      9),   "N::Foo::Bar::f ()");
      check (in_CPP ("total", 10),   "N::Foo::total");
      check (in_CPP ("f",     12),   "N::f (Foo &foo)");
      check (in_CPP ("f",     14),   "::f (N::Foo *foo)");
      check (in_CPP ("g",      7),   "");                     -- It is but called there.

      declare
         Inline : constant String :=   "class Foo {"                     & LF
                                     & "   int g () {"                   & LF
                                     & "      return 1;"                 & LF
                                     & "   }"                            & LF
                                     & "   int g (int i);"               & LF
                                     & "};"                              & LF;
      begin
         check (Subject (Inline, "g", 4, is_CPP => True),   "Foo::g ()");         -- That which ends at the line, as SWIG tells of it,
         check (Subject (Inline, "g", 5, is_CPP => True),   "Foo::g (int i)");    -- not the nearer.
         check (Subject (Inline, "f", 4, is_CPP => True),   "");
      end;
   end Overloads_Test;



   procedure Names_Test
   is
      procedure check_Names (Text : in String;   Expected : in String)
      --
      -- Each of those expected is as 'Name' or 'Name = Alias', with any marks and then a '|' after it.
      --
      is
         Image : unbounded_String;
      begin
         for Each of Names (Text)
         loop
            append (Image,   Each.Name
                           & (if Each.Alias = ""  then "" else " = " & to_String (Each.Alias))
                           & (if Each.is_in_Class then " in"         else "")
                           & (if Each.is_Template then " template"   else "")
                           & (if Each.is_Defined  then ""            else " declared")
                           & (if Each.is_Hidden   then " hidden"     else "")
                           & '|');
         end loop;

         check (to_String (Image), Expected);
      end check_Names;

   begin
      check_Names ("namespace a { class Foo; struct Bar {int i;}; }",           "a::Foo declared|a::Bar|");
      check_Names ("class Foo { enum Kind {One}; struct Bar {int i;}; };",      "Foo|Foo::Kind in|Foo::Bar in|");
      check_Names ("class EXPORT Foo final : public Bar {};",                   "Foo|");
      check_Names ("enum class Kind : int {One}; enum Other {Two};",            "Kind|Other|");
      check_Names ("typedef std::vector<int> Ints; using Map = std::map<int, Bar>;",
                   "Ints = std::vector<int>|Map = std::map<int, Bar>|");
      check_Names ("typedef int (*Call) (int i); typedef int Table[4];",        "");     -- Neither is of a kind which is sought.
      check_Names ("typedef struct _Foo {int i;} Foo;",                         "Foo|");

      check_Names ("template <class T> class Foo {T item; class Bar {};};",     "Foo template|");
      check_Names ("template <class T> class Foo;",                             "Foo template declared|");
      check_Names ("template <> struct Foo<Bar> {int i;};",                     "");
      check_Names ("template <class T> using Foo = Bar<T>;",                    "Foo = Bar<T> template|");
      check_Names ("int f (struct Foo *foo); Foo g;",                           "");

      check_Names ("MY_NAMESPACE_BEGIN class Foo {}; class Bar;",               "Foo hidden|Bar declared hidden|");
      check_Names ("EXPORT class Foo {};",                                      "Foo|");
   end Names_Test;



   procedure Uses_Test
   is
      Text    : constant String     :=   "namespace a {"                                                            & LF
                                       & "class Foo : public Base<Foo> {"                                           & LF
                                       & "   std::vector<std::pair<int, Bar> > items (const Bar::Kind& kind);"      & LF
                                       & "};"                                                                       & LF
                                       & "template <class T> T* make ();"                                           & LF
                                       & "}"                                                                        & LF;
      the_Uses : constant Use_Vector := Uses (Text);

   begin
      assert (Natural (the_Uses.Length) = 3,   "There should be 3 declarations, not" & the_Uses.Length'Image & " ... failed !");

      assert (the_Uses (1).Types.contains ("Base<Foo>"),                             "The base of a class is used ... failed !");
      assert (the_Uses (2).Types.contains ("std::vector<std::pair<int, Bar> >"),     "The result of a function is used ... failed !");
      assert (the_Uses (2).Types.contains ("Bar::Kind"),                             "The type of a parameter is used ... failed !");
      assert (the_Uses (1).Names.contains ("Foo"),                                   "The class is declared ... failed !");
      assert (the_Uses (2).Names.contains ("items"),                                 "The function is declared ... failed !");
      assert (not the_Uses (2).Names.contains ("kind"),                              "A parameter is not declared beyond it ... failed !");
      assert (the_Uses (2).Line = 3,                                                 "It is on line 3 ... failed !");
      check  (to_String (the_Uses (2).Scope),                                        "a::Foo::");

      assert (not the_Uses (2).is_Template,                                          "The function is of no template ... failed !");
      assert (    the_Uses (3).is_Template,                                          "The last is a template ... failed !");

      declare
         Exported : constant Use_Vector := Uses ("class FOO_API Bar final : public Base {" & LF & "};" & LF);
      begin
         assert (    Exported (1).Names.contains ("Bar"),                            "A class is declared after a macro ... failed !");
         assert (not Exported (1).Names.contains ("Base"),                           "Its base is not declared ... failed !");
      end;

      declare
         Bits : constant Use_Vector := Uses ("template <class T> struct Box { unsigned bits : 3; };" & LF);
      begin
         assert (not Bits (1).Names.contains ("bits"),                               "A bit field is taken for the name of a class ... failed !");
      end;
   end Uses_Test;



   procedure qualified_Test
   is
      Text     : constant String     :=   "// A comment, which names Foo."                                          & LF
                                        & "namespace a {"                                                           & LF
                                        & "class Foo : public Base<Foo> {"                                          & LF
                                        & "   std::vector<std::pair<int, Bar> > items (const Bar::Kind& kind,"      & LF
                                        & "                                            int count);"                 & LF
                                        & "};"                                                                      & LF
                                        & "template <class T> T* make ();"                                          & LF
                                        & "int width = size (2), height;"                                           & LF
                                        & "}"                                                                       & LF
                                        & "int add (int x, int y);"                                                 & LF;
      the_Uses : constant Use_Vector := Uses (Text);


      procedure check (Name : in String;   Line : in Positive;   Expected : in String)
      is
         Actual : constant String := qualified (Name, Line, the_Uses);
      begin
         assert (Actual = Expected,   "'" & Name & "' on line" & Line'Image & " is '" & Actual & "', not '" & Expected & "' ... failed !");
      end check;

   begin
      check ("Foo",       Line => 3,   Expected => "a::Foo");             -- A class.
      check ("items",     Line => 4,   Expected => "a::Foo::items");      -- A function of it.
      check ("make",      Line => 7,   Expected => "a::make");            -- A template.
      check ("height",    Line => 8,   Expected => "a::height");          -- After the parentheses of another.
      check ("size",      Line => 8,   Expected => "size");               -- Which its value calls.
      check ("add",       Line => 10,  Expected => "add");                -- In no namespace.

      check ("kind",      Line => 4,   Expected => "kind");               -- A parameter.
      check ("count",     Line => 5,   Expected => "count");              -- On a later line of the declaration.
      check ("Bar",       Line => 4,   Expected => "Bar");                -- A type which is declared elsewhere.
      check ("Bar::Kind", Line => 4,   Expected => "Bar::Kind");
      check ("Base",      Line => 3,   Expected => "Base");
      check ("Foo",       Line => 1,   Expected => "Foo");                -- Ahead of every declaration.

      check ("const",     Line => 4,   Expected => "");                   -- A keyword,
      check ("class",     Line => 3,   Expected => "");
      check ("int",       Line => 10,  Expected => "int");                -- but for a fundamental type.
   end qualified_Test;



   procedure declared_At_Test
   --
   -- Where a name is declared, as seen from a line, and the macros which are defined.
   --
   is
      Text     : constant String     :=   "namespace a {"                                   & LF     --  1
                                        & "class Foo;"                                      & LF     --  2
                                        & "enum Color { RED, GREEN };"                      & LF     --  3
                                        & "class Foo : public Base {"                       & LF     --  4
                                        & "public:"                                         & LF     --  5
                                        & "   int f (int);"                                 & LF     --  6
                                        & "   int f (double);"                              & LF     --  7
                                        & "   Color c;"                                     & LF     --  8
                                        & "   typedef int Color;"                           & LF     --  9
                                        & "   Color d;"                                     & LF     -- 10
                                        & "};"                                              & LF     -- 11
                                        & "int f (long);"                                   & LF     -- 12
                                        & "void use (Foo* foo, Color c);"                   & LF     -- 13
                                        & "}"                                               & LF     -- 14
                                        & "namespace b {"                                   & LF     -- 15
                                        & "enum Color { BLUE };"                            & LF     -- 16
                                        & "}"                                               & LF     -- 17
                                        & "void outer (a::Color x, b::Color y, Base* z);"   & LF     -- 18
                                        & "#define LIMIT 10"                                & LF     -- 19
                                        & "#  define  LIMIT2(x) x"                          & LF     -- 20
                                        & "#ifdef BIG"                                      & LF     -- 21
                                        & "#define LIMIT 20"                                & LF     -- 22
                                        & "#endif"                                          & LF     -- 23
                                        & "namespace a {"                                   & LF     -- 24
                                        & "using Alias = Color;"                            & LF     -- 25
                                        & "template <class T> struct Box : Base<T> {"       & LF     -- 26
                                        & "   using type = Color;"                          & LF     -- 27
                                        & "   operator Color () const;"                     & LF     -- 28
                                        & "   Color tint{RED};"                             & LF     -- 29
                                        & "   enum Shade { DARK = 1, LIGHT };"              & LF     -- 30
                                        & "};"                                              & LF     -- 31
                                        & "}"                                               & LF     -- 32
                                        & "typedef Alias (*Maker) (int (*inner) (Foo));"    & LF     -- 33
                                        & "struct Thing;"                                   & LF     -- 34
                                        & "namespace b { struct Thing { int x; }; }"        & LF     -- 35
                                        & "void g (int);"                                   & LF     -- 36
                                        & "void g (long);"                                  & LF     -- 37
                                        & "void g (char);"                                  & LF     -- 38
                                        & "#define LIMIT 30"                                & LF     -- 39
                                        & "namespace z { namespace r { struct Pt; } }"      & LF     -- 40
                                        & "struct Pt { int x; };"                           & LF;    -- 41
      the_Uses : constant Use_Vector := Uses (Text);


      function use_At (Line : in Positive) return Type_Use
      is
      begin
         for Each of the_Uses
         loop
            if Each.Line = Line
            then
               return Each;
            end if;
         end loop;

         raise program_Error with "no declaration begins at line" & Line'Image;
      end use_At;


      procedure check (Name : in String;   Line : in Positive;   Expected : in Natural)
      is
         Actual : constant Natural := declared_At (Name, Line, the_Uses);
      begin
         assert (Actual = Expected,   "'" & Name & "' from line" & Line'Image & " is declared at" & Actual'Image & ", not" & Expected'Image & " ... failed !");
      end check;


      procedure check_In (Name : in String;   Expected : in Natural)
      is
         Actual : constant Natural := declared_In (Name, the_Uses).Line;
      begin
         assert (Actual = Expected,   "'" & Name & "', as an interface file names it, is declared at" & Actual'Image & ", not" & Expected'Image & " ... failed !");
      end check_In;


      procedure check_Macro (Name : in String;   Line : in Positive;   Expected : in Natural)
      is
         Actual : constant Natural := defined_At (Name, Line, Text);
      begin
         assert (Actual = Expected,   "'" & Name & "' from line" & Line'Image & " is defined at" & Actual'Image & ", not" & Expected'Image & " ... failed !");
      end check_Macro;

   begin
      assert (    use_At (4).Names.contains ("Foo"),    "the class is declared ... failed !");
      assert (not use_At (4).Names.contains ("Base"),   "its base is not declared ... failed !");
      assert (qualified ("Base", 4, the_Uses) = "Base",  "its base is not given the scopes of the class ... failed !");
      assert (    use_At (4).is_Definition,             "the class is defined ... failed !");
      assert (not use_At (2).is_Definition,             "the declaration ahead of it is no definition ... failed !");

      assert (    use_At (25).Names.contains ("Alias"),   "an alias is declared ... failed !");
      assert (not use_At (25).Names.contains ("Color"),   "what it stands for is not ... failed !");

      for Each in 1 .. 6     -- Of the class template, which is read as one declaration.
      loop
         declare
            Name : constant String := (case Each is
                                          when 1 => "Box",     when 2 => "type",  when 3 => "tint",
                                          when 4 => "Shade",   when 5 => "DARK",  when others => "LIGHT");
         begin
            assert (use_At (26).Names.contains (Name),   "the template declares '" & Name & "' ... failed !");
         end;
      end loop;

      assert (not use_At (26).Names.contains ("Color"),   "a value, a conversion and a type do not declare 'Color' ... failed !");
      assert (not use_At (26).Names.contains ("RED"),     "the value within braces does not declare 'RED' ... failed !");

      assert (    use_At (33).Names.contains ("Maker"),   "the pointer to a function is declared ... failed !");
      assert (not use_At (33).Names.contains ("Alias"),   "what it returns is not ... failed !");
      assert (not use_At (33).Names.contains ("inner"),   "nor is a pointer among its parameters ... failed !");

      check ("Foo",       Line => 13,  Expected => 4);      -- The definition, rather than the declaration ahead,
      check ("Foo",       Line => 2,   Expected => 4);      -- even from that,
      check ("Foo",       Line => 4,   Expected => 2);      -- which the definition leads back to.
      check ("f",         Line => 6,   Expected => 7);      -- An overload, to the next,
      check ("f",         Line => 7,   Expected => 6);      -- going round, and that of the class rather than of the namespace.
      check ("Color",     Line => 10,  Expected => 9);      -- The innermost, which hides the others.
      check ("Color",     Line => 13,  Expected => 3);      -- That of the namespace which the line is in.
      check ("b::Color",  Line => 18,  Expected => 16);     -- As the Name has it.
      check ("a::Color",  Line => 18,  Expected => 3);
      check ("Foo::f",    Line => 13,  Expected => 6);      -- Not that of the namespace, at line 12.
      check ("a::Foo::f", Line => 18,  Expected => 6);
      check ("RED",       Line => 13,  Expected => 3);      -- A literal of an enumeration,
      check ("BLUE",      Line => 1,   Expected => 16);     -- and the last.
      check ("Base",      Line => 18,  Expected => 0);      -- Not declared in the header.
      check ("Nothing",   Line => 5,   Expected => 0);
      check ("Thing",     Line => 18,  Expected => 34);     -- That which is seen from the line, though the other is defined.
      check ("g",         Line => 37,  Expected => 38);     -- The next overload, not the first.

      check_In ("a::Foo",     Expected => 4);      -- The definition, as from within the header,
      check_In ("Foo",        Expected => 4);      -- by a name which leaves out its namespace too.
      check_In ("a::Foo::f",  Expected => 6);      -- The first, as there is no line to go on from.
      check_In ("f",          Expected => 6);
      check_In ("g",          Expected => 36);
      check_In ("Thing",      Expected => 34);     -- That of the global scope, though the other is defined,
      check_In ("b::Thing",   Expected => 35);     -- unless the name tells the other.
      check_In ("Color",      Expected => 3);
      check_In ("Nothing",    Expected => 0);

      check_In ("x::a::Foo::f",  Expected => 6);      -- The header leaves out a scope, as where a macro opens a namespace,
      check_In ("x::g",          Expected => 36);
      check_In ("x::Foo::f",     Expected => 0);      -- but not one which it has otherwise,
      check_In ("x::y::g",       Expected => 0);      -- nor a class,
      check_In ("r::Pt",         Expected => 40);     -- nor where one has all the scopes of the name, though it is no definition.

      declare
         Sliced : constant String := "  g  a::Foo::f";


         procedure check_Match (Name : in String;   Fit : in swig4ada_GUI.Declaration.Fit;   As : in String)
         is
            the_Match : constant Match := declared_In (Name, the_Uses);
         begin
            assert (the_Match.Fit  = Fit,   "the fit of '" & Name & "' is " & the_Match.Fit'Image & ", not " & Fit'Image & " ... failed !");
            assert (the_Match.Name = As,    "'" & Name & "' is declared as '" & to_String (the_Match.Name) & "', not '" & As & "' ... failed !");
         end check_Match;
      begin
         check_Match ("a::Foo",        exact_Body,   As => "a::Foo");
         check_Match ("a::Foo::f",     Exact,        As => "a::Foo::f");
         check_Match ("Foo",           inner_Body,   As => "a::Foo");          -- What the name leaves out is told,
         check_Match ("Foo::f",        Inner,        As => "a::Foo::f");
         check_Match ("x::a::Foo::f",  Partly,       As => "a::Foo::f");       -- as is what the header leaves out.
         check_Match ("g",             Exact,        As => "g");
         check_Match ("Nothing",       Unfit,        As => "");

         check_Match (Sliced (3 .. 3),  Exact,       As => "g");               -- A name which does not begin at 1,
         check_Match (Sliced (6 .. 14), Exact,       As => "a::Foo::f");
         assert (named_At (Sliced (3 .. 3), "int g;") = 1,   "a sliced name is not named ... failed !");
      end;

      check_Macro ("LIMIT",  Line => 1,   Expected => 19);
      check_Macro ("LIMIT",  Line => 19,  Expected => 22);     -- The next, not that of 'LIMIT2',
      check_Macro ("LIMIT",  Line => 22,  Expected => 39);     -- nor the first,
      check_Macro ("LIMIT",  Line => 39,  Expected => 19);     -- going round.
      check_Macro ("LIMIT2", Line => 1,   Expected => 20);     -- With blanks, and parameters.
      check_Macro ("LIMIT2", Line => 20,  Expected => 0);      -- None but the one on the line.
      check_Macro ("BIG",    Line => 1,   Expected => 0);      -- Which is only tested.
      check_Macro ("Foo",    Line => 1,   Expected => 0);
   end declared_At_Test;



   procedure named_At_Test
   is
      Text : constant String :=   "/* png_foo, in a comment, does not count,"                   & LF     --  1
                                & "   nor on its second line. */"                               & LF     --  2
                                & "// png_foo"                                                  & LF     --  3
                                & "#define PNG_EXPORT(name, type) type name"                    & LF     --  4
                                & "int png_foobar; /* A comment */ int png_foo_ (void);"        & LF     --  5
                                & "PNG_EXPORT (png_foo, int);"                                  & LF     --  6
                                & "int png_foo; int a::png_foo;"                                & LF     --  7
                                & "#error ""png_bar is not here, \""png_esc\"", nor 'png_bar'"""  & LF     --  8
                                & "char *s = ""png_baz""; char c = 'x'; int png_baz;"           & LF     --  9
                                & "#error don't use png_qux"                                    & LF     -- 10
                                & "int png_bar, png_qux;"                                       & LF     -- 11
                                & "#  error png_unq is not defined, nor png_unq2"               & LF     -- 12
                                & "#warning png_unq2"                                           & LF     -- 13
                                & "#include <png_inc.h>"                                        & LF     -- 14
                                & "int png_unq, png_unq2, errors, include;"                     & LF     -- 15
                                & "#elif defined (png_def) || defined_too"                      & LF     -- 16
                                & "int defined_too;"                                            & LF     -- 17
                                & HT & "#" & HT & "error png_tab"                               & LF     -- 18
                                & "int png_tab;";                                                        -- 19

      procedure check (Name : in String;   Expected : in Natural)
      is
         Actual : constant Natural := named_At (Name, swig4ada_GUI.Header.without_Comments (Text));
      begin
         assert (Actual = Expected,   "'" & Name & "' is named at" & Actual'Image & ", not" & Expected'Image & " ... failed !");
      end check;

   begin
      check ("png_foo",     Expected => 6);     -- The first, as a whole word, outside a comment.
      check ("PNG_EXPORT",  Expected => 4);
      check ("png_foobar",  Expected => 5);
      check ("int",         Expected => 5);
      check ("png",         Expected => 0);     -- Not a part of a word,
      check ("foobar",      Expected => 0);     -- at its start or its end.
      check ("a::png_foo",  Expected => 0);     -- A name with a scope is not looked for.
      check ("png_bar",     Expected => 11);    -- Nor one in a string,
      check ("png_esc",     Expected => 0);     -- after a quote which is escaped too,
      check ("not",         Expected => 0);
      check ("png_baz",     Expected => 9);     -- but after it,
      check ("x",           Expected => 0);     -- nor in a character,
      check ("png_qux",     Expected => 11);    -- nor after an apostrophe which no other ends,
      check ("png_unq",     Expected => 15);    -- nor in the message of an '#error',
      check ("png_unq2",    Expected => 15);    -- or a '#warning',
      check ("error",       Expected => 0);     -- nor as the word of a directive,
      check ("include",     Expected => 15);
      check ("errors",      Expected => 15);
      check ("png_inc",     Expected => 14);    -- but in another directive.
      check ("png_def",     Expected => 16);
      check ("defined",     Expected => 0);     -- Nor as the operator of a condition,
      check ("defined_too", Expected => 16);    -- which is but a part of another word.
      check ("png_tab",     Expected => 19);    -- With tabs.
      check ("",            Expected => 0);

      declare
         Pasted : constant String :=   "/* __MPN (in_comment) */"                     & LF     -- 1
                                     & "#define __MPN(x) __gmpn_##x"                  & LF     -- 2
                                     & "#  define SUFFIXED( x )  x ## _r " & CR        & LF     -- 3
                                     & "#define TWICE(x) x ## x"                      & LF     -- 4
                                     & "#define NOT_ALONE(x) pre_ ## x + 1"           & LF     -- 5
                                     & "#define mpn_add __MPN (add)"                  & LF     -- 6
                                     & "#define mpn_sub X__MPN(sub)"                  & LF     -- 7
                                     & "int SUFFIXED( read );"                        & LF     -- 8
                                     & "int NOT_ALONE (alone);"                       & LF     -- 9
                                     & "int TWICE (aa);"                              & LF     -- 10
                                     & "int __MPN(in_comment);"                       & LF     -- 11
                                     & "int TWICE (a);";                                       -- 12
         Plain : constant String := swig4ada_GUI.Header.without_Comments (Pasted);
      begin
         assert (named_At ("__gmpn_add",        Plain) = 6,     "a prefix is not pasted ... failed !");
         assert (named_At ("read_r",            Plain) = 8,     "a suffix is not pasted ... failed !");
         assert (named_At ("__gmpn_in_comment", Plain) = 11,    "the first which pastes it, outside a comment, is not found ... failed !");
         assert (named_At ("__gmpn_sub",        Plain) = 0,     "a part of a word pastes it ... failed !");
         assert (named_At ("pre_alone",         Plain) = 0,     "more than the paste pastes it ... failed !");
         assert (named_At ("aaaa",              Plain) = 0,     "a parameter twice pastes it ... failed !");
         assert (named_At ("xa",                Plain) = 0,     "the name of a parameter is taken for a prefix ... failed !");
      end;

      assert (named_At ("png_foo", "")         = 0,   "an empty text names it ... failed !");
      assert (named_At ("png_foo", "png_foo")  = 1,   "the whole text does not name it ... failed !");
   end named_At_Test;



   procedure declaration_Text_Test
   is
      Text : constant String :=   "#define LIMIT 10"                       & LF
                                & "   class Circle"                        & LF
                                & "   {"                                   & LF
                                & "      void scale (double by,"           & LF
                                & "                  int    times);"       & LF
                                & "      int  area ();"                    & ASCII.CR & LF
                                & "  int ragged (int a,"                   & LF
                                & "  int b, int c,"                        & LF
                                & "  int d, int e,"                        & LF
                                & "  int f, int g,"                        & LF
                                & "  int h);"                              & LF
                                & "int last (void)";
   begin
      check (declaration_Text (Text,  1),           "#define LIMIT 10" & LF & "   class Circle" & LF & "   {");     -- To that which ends it,
      check (declaration_Text (Text,  1, Most => 1), "#define LIMIT 10");                                       -- or no more than Most,
      check (declaration_Text (Text,  2),           "class Circle" & LF & "{");                                 -- less the indentation of the first,
      check (declaration_Text (Text,  4),           "void scale (double by," & LF & "            int    times);");
      check (declaration_Text (Text,  6),           "int  area ();");                                           -- less a carriage return,
      check (declaration_Text (Text,  7),           "int ragged (int a," & LF & "int b, int c," & LF & "int d, int e," & LF & "int f, int g,");
      check (declaration_Text (Text, 12),           "int last (void)");                                         -- to the end of the text,
      check (declaration_Text (Text, 13),           "");                                                        -- but for a line it has not.
      check (declaration_Text (Text, 40),           "");
      check (declaration_Text ("",    1),           "");
      check (declaration_Text ("a;" & LF,  2),      "");                                                        -- Past a last line end,
      check (declaration_Text ("a;" & LF,  3),      "");
      check (declaration_Text ("int f (int a," & LF, 1),   "int f (int a,");
      check (declaration_Text (LF & "int x;", 1),   LF & "int x;");                                             -- from an empty line,
      check (declaration_Text (HT & "int f ();", 1), "int f ();");                                              -- less a tab,
      check (declaration_Text ("    void f (int a," & LF & "  int b);", 1),   "void f (int a," & LF & "int b);");     -- and no more than a line has.
   end declaration_Text_Test;



   procedure declared_Names_Test
   is
      Text : constant String :=   "#define NAV_LIMIT 10"                   & LF
                                & "#  define NAV_SPEED(x) (x)"             & LF
                                & "// #define NAV_GONE 1"                  & LF
                                & "namespace geo"                          & LF
                                & "{"                                      & LF
                                & "   class Circle"                        & LF
                                & "   {"                                   & LF
                                & "   public:"                             & LF
                                & "      void scale (double factor);"      & LF
                                & "      void scale (int    factor);"      & LF
                                & "      int  area  () const override;"    & LF
                                & "   };"                                  & LF
                                & "   enum Colour { Red };"                & LF
                                & "}"                                      & LF
                                & "void xmlFreeDoc (void *);"              & LF;

      Names : constant swig4ada_GUI.Header.Name_Set := declared_Names (Uses (Text), Plain => swig4ada_GUI.Header.without_Comments (Text));
      Image :          unbounded_String;
   begin
      for Each of Names
      loop
         append (Image, Each & "|");
      end loop;

      check (to_String (Image), "NAV_LIMIT|NAV_SPEED|geo::Circle|geo::Circle::area|geo::Circle::scale|geo::Colour|geo::Red|xmlFreeDoc|");     -- Each once, with its
                                                                                                                                          -- scopes, but no parameter,
                                                                                                                                          -- keyword, nor macro of a
                                                                                                                                          -- comment.
   end declared_Names_Test;



   procedure near_Test
   is
      Text : constant String :=   "#define NAV_LIMIT 10"                       & LF
                                & "#  define NAV_SPEED 3"                      & LF
                                & "namespace geo"                              & LF
                                & "{"                                          & LF
                                & "   class Circle"                            & LF
                                & "   {"                                       & LF
                                & "   public:"                                 & LF
                                & "      void   scale  (double);"              & LF
                                & "      void   scales (int);"                 & LF
                                & "      double radius () const;"              & LF
                                & "   };"                                      & LF
                                & "   enum Colour { Red, Green, Blue };"       & LF
                                & "}"                                          & LF
                                & "namespace geo2"                             & LF
                                & "{"                                          & LF
                                & "   class Circle { public: void spin (); };" & LF
                                & "}"                                          & LF
                                & "// void xmlFreeDca (void *);"               & LF
                                & "void xmlFreeDoc (void *);"                  & LF
                                & "int  ab1, ab2, ab3, ab4, ab5, ab6, ab7;"    & LF
                                & "int  abcdefaa, abcdefbb, abcdefcc, abcdefdd, abcdefee, abcdefxz;" & LF;

      the_Uses : constant Use_Vector := Uses (Text);
      Plain    : constant String     := swig4ada_GUI.Header.without_Comments (Text);


      function Image (Name : in String) return String
      --
      -- Those near the Name, each as 'name distance|'.
      --
      is
         Found  : near_Vectors.Vector;
         Result : unbounded_String;
      begin
         add_near_Names (Name, the_Uses, Plain, To => Found);
         add_near_Names (Name, the_Uses, Plain, To => Found);     -- Which adds none twice.

         for Each of Found
         loop
            append (Result, Each.Name & Each.Distance'Image & "|");
         end loop;

         return to_String (Result);
      end Image;

   begin
      check (Image ("geo::Circle::scael"),  "geo::Circle::scale 1|");                            -- Two letters swapped are one change,
      check (Image ("geo::Circle::scal"),   "geo::Circle::scale 1|");                            -- and a short name may differ by one letter,
      check (Image ("geo::Circle::scalex"), "geo::Circle::scale 1|geo::Circle::scales 1|");      -- in the order of their names, when as near.
      check (Image ("geo::Circle::rad"),    "");                                                 -- Three letters are too many for a short one,
      check (Image ("geo::Circle::radiusly"), "geo::Circle::radius 2|");                         -- but not for a longer one.
      check (Image ("geo::Circle::spin"),   "geo2::Circle::spin 1|");                            -- The last part in another scope,
      check (Image ("geo::Squares::spin"),  "");                                                 -- but not one too far from it.
      check (Image ("geo::Gren"),           "geo::Green 1|");                                    -- The literal of an enumeration,
      check (Image ("NAV_LIMT"),            "NAV_LIMIT 1|");                                     -- a macro,
      check (Image ("NAV_SPED"),            "NAV_SPEED 1|");
      check (Image ("geo::NAV_LIMT"),       "");                                                 -- which has no scope,
      check (Image ("Circle::scael"),       "Circle::scale 1|");                                 -- One which leaves out outer scopes, as the name does,
      check (Image ("scael"),               "scale 1|");
      check (Image ("Circel::spin"),        "Circle::spin 1|");
      check (Image ("outer::geo::Circle::scael"), "outer::geo::Circle::scale 1|");               -- or which has more,
      check (Image ("outer::Circle::scael"),      "");                                           -- but those which both have differ.
      check (Image ("outer::geo::Circel::spin"),  "outer::geo2::Circle::spin 2|");
      check (Image ("ns::xmlFreeDco"),            "ns::xmlFreeDoc 1|");                          -- That of no scope, for a name of one,
      check (Image ("a::b::xmlFreeDco"),          "");                                           -- but not for a member.
      check (Image ("xmlFreeDco"),          "xmlFreeDoc 1|");                                    -- but not a name of a comment,
      check (Image ("ab0"),                 "ab1 1|ab2 1|ab3 1|ab4 1|ab5 1|");                   -- and no more than five,
      check (Image ("abcdefxy"),            "abcdefxz 1|abcdefaa 2|abcdefbb 2|abcdefcc 2|abcdefdd 2|");     -- the nearest.
      check (Image (""),                    "");
   end near_Test;



   procedure declaring_Lines_Test
   is
      Text : constant String :=   "namespace geo"                                 & LF     --  1
                                & "{"                                             & LF     --  2
                                & "   class Circle"                               & LF     --  3
                                & "   {"                                          & LF     --  4
                                & "   public:"                                    & LF     --  5
                                & "      void scale (double);"                    & LF     --  6
                                & "      void scale (double, int);"               & LF     --  7
                                & "   };"                                         & LF     --  8
                                & "   void f (void);"                             & LF     --  9
                                & "}"                                             & LF     -- 10
                                & "void scale (int);"                             & LF     -- 11
                                & "void f (void);"                                & LF;    -- 12

      the_Uses : constant Use_Vector := Uses (Text);


      function Image (Name : in String) return String
      is
         Result : unbounded_String;
      begin
         for Each of declaring_Lines (Name, the_Uses)
         loop
            append (Result, Each'Image);
         end loop;

         return to_String (Result);
      end Image;

   begin
      check (Image ("geo::Circle::scale"),       " 6 7");          -- Each overload,
      check (Image ("Circle::scale"),            " 6 7");          -- as the name leaves out an outer scope,
      check (Image ("scale"),                    " 6 7 11");       -- or every scope.
      check (Image ("outer::geo::Circle::scale"), " 6 7");         -- Those which leave out an outer scope of the name,
      check (Image ("geo::f"),                   " 9");            -- but only where none has them all,
      check (Image ("other::f"),                 " 12");           -- and not a member for a name of two scopes.
      check (Image ("a::b::f"),                  "");
      check (Image ("nothing"),                  "");
   end declaring_Lines_Test;



   procedure begun_At_Test
   is
      Text : constant String :=   "#include ""kinds.h"""                          & LF     --  1
                                & ""                                              & LF     --  2
                                & "int"                                           & LF     --  3
                                & "   use_kind_twice (kind_t k,"                  & LF     --  4
                                & "                   int    n);"                 & LF     --  5
                                & ""                                              & LF     --  6
                                & "class Circle"                                  & LF     --  7
                                & "{"                                             & LF     --  8
                                & "public:"                                       & LF     --  9
                                & "   void scale (kind_t by"                      & LF     -- 10
                                & "              );"                              & LF     -- 11
                                & "};"                                            & LF     -- 12
                                & "int use_kind (kind_t k);"                      & LF;    -- 13

      the_Uses : constant Use_Vector := Uses (Text);

   begin
      assert (begun_At ( 5, the_Uses) =  3,   "Line 5 is of" & begun_At ( 5, the_Uses)'Image & " ... failed !");     -- Where SWIG tells of it,
      assert (begun_At ( 3, the_Uses) =  3,   "Line 3 is of" & begun_At ( 3, the_Uses)'Image & " ... failed !");     -- where it begins,
      assert (begun_At (11, the_Uses) = 10,   "Line 11 is of" & begun_At (11, the_Uses)'Image & " ... failed !");    -- of a member,
      assert (begun_At (13, the_Uses) = 13,   "Line 13 is of" & begun_At (13, the_Uses)'Image & " ... failed !");
      assert (begun_At ( 1, the_Uses) =  0,   "Line 1 is of" & begun_At ( 1, the_Uses)'Image & " ... failed !");     -- and of none.
      assert (begun_At ( 7, []) = 0,          "Line 7 is of" & begun_At ( 7, [])'Image & " ... failed !");
   end begun_At_Test;



   procedure derived_From_Test
   is
      Text : constant String :=   "namespace geo"                                          & LF     --  1
                                & "{"                                                      & LF     --  2
                                & "   struct Shape { virtual void f (); };"                & LF     --  3
                                & "   class NAV_API Circle : public Shape { void f (); };" & LF     --  4
                                & "   class Ring final : protected virtual geo::Circle"   & LF     --  5
                                & "   {"                                                   & LF     --  6
                                & "      void f ();"                                       & LF     --  7
                                & "   };"                                                  & LF     --  8
                                & "   template <class T> class Box : public Shape { };"    & LF     --  9
                                & "   void draw (Shape s) { }"                             & LF     -- 10
                                & "}"                                                      & LF     -- 11
                                & "class Arc : public ::geo::Circle, Base<int> { };"       & LF     -- 12
                                & "class Odd : Shape { };"                                 & LF     -- 13
                                & "namespace other { class Even : public Shape { }; }"     & LF;    -- 14

      the_Uses : constant Use_Vector := Uses (Text);


      function Image (Class : in String) return String
      is
         Result : unbounded_String;
      begin
         for Each of derived_From (Class, the_Uses)
         loop
            append (Result, " " & Each);
         end loop;

         return to_String (Result);
      end Image;

   begin
      check (Image ("geo::Shape"),  " geo::Circle");             -- Which names its base within their namespace, but not 'Odd' nor 'Even', which are outside it,
      check (Image ("Shape"),       " geo::Circle Odd other::Even");     -- as a name which leaves out the namespace may be of any of them,
      check (Image ("geo::Circle"), " geo::Ring Arc");           -- after keywords, and a base which has all its scopes, or more.
      check (Image ("Circle"),      " geo::Ring Arc");
      check (Image ("Base"),        " Arc");                     -- Less its arguments,
      check (Image ("geo::Ring"),   "");                         -- which no class is derived from.
      check (Image ("draw"),        "");
   end derived_From_Test;



   procedure Contents_Test
   is
      function Image (Text : in String;   is_CPP : in Boolean) return String
      --
      -- As 'F:f,g|V:x|M2:PNG_EXPORT|', of each kind which has names, by its first letter, and of
      -- the declarations by macros, by their count.
      --
      is
         the_Content : constant Content := Contents (Text, is_CPP);
         Result      :          unbounded_String;
      begin
         for Each in Kind
         loop
            if not the_Content.Names (Each).is_Empty
            then
               append (Result, Kind'Image (Each) (1) & ":");

               for Name of the_Content.Names (Each)
               loop
                  append (Result, Name & ",");
               end loop;

               Result := to_unbounded_String (Slice (Result, 1, Length (Result) - 1) & "|");
            end if;
         end loop;

         if the_Content.by_Macros > 0
         then
            append (Result, "M" & ada.Strings.fixed.trim (the_Content.by_Macros'Image, ada.Strings.Left) & ":");

            for Name of the_Content.Macros
            loop
               append (Result, Name & ",");
            end loop;

            Result := to_unbounded_String (Slice (Result, 1, Length (Result) - 1) & "|");
         end if;

         return to_String (Result);
      end Image;


      procedure expect (Text : in String;   Expected : in String;
                                            is_CPP   : in Boolean := False)
      is
         Found : constant String := Image (Text, is_CPP);
      begin
         assert (Found = Expected,   "'" & Text & "' has '" & Found & "', not '" & Expected & "' ... failed !");
      end expect;

   begin
      -- Functions.
      --
      expect ("int f (int a);",                                                           "F:f|");
      expect ("FANN_EXTERNAL int FANN_API fann_save (struct fann *ann, const char *file);", "F:fann_save|");     -- Past the macros around its type,
      expect ("G_DEPRECATED_FOR (g_new) void g_old (void);",                              "F:g_old|");          -- and those of parameters,
      expect ("void f (void) __attribute__ ((pure));",                                    "F:f|");              -- and what the compiler keeps for itself,
      expect ("__declspec (dllimport) int f (void);",                                     "F:f|");
      expect ("static inline int square (int x) { return x * x; }",                       "F:square|");         -- with its body, even 'static', as the wrapper calls it,
      expect ("struct S *next (struct S *s) { int i; return s; }",                        "F:next|");           -- as of a structure, which it is not,
      expect ("int f (int);" & LF & "int f (double);",                                    "F:f|",               -- and once for its overloads.
              is_CPP => True);
      expect ("namespace geo { double area (double r); }",                                "F:geo::area|",       -- With its scopes,
              is_CPP => True);
      expect ("int Foo::f () { return 1; }" & LF & "Foo::Foo () { }",                     "",                   -- but not a member outside its class,
              is_CPP => True);
      expect ("Foo::Foo () : a (1), b (2) { }" & LF & "Foo::operator Bar () { return Bar (); }",
              "",                                                                                                -- what it gives values to,
              is_CPP => True);
      expect ("bool operator== (const A &a, const A &b);",                                "",                   -- nor an operator,
              is_CPP => True);
      expect ("template <class T> T larger (T a, T b);",                                  "",                   -- nor a template,
              is_CPP => True);
      expect ("namespace std { int f (int); }",                                           "",                   -- nor one of the standard library.
              is_CPP => True);

      expect ("PNG_EXPORT (1, png_uint_32, png_access_version_number, (void));" & LF
            & "PNG_EXPORT (2, void, png_set_sig_bytes, (png_structrp png_ptr, int num_bytes));" & LF
            & "PNG_FP_EXPORT (3, double, png_get_x, (void));",
              "M3:PNG_EXPORT,PNG_FP_EXPORT|");                                                                    -- What a macro declares,
      expect ("PNG_DEPRECATED (x) PNG_EXPORT (1, int, png_f, (void));",                   "M1:PNG_EXPORT|");    -- the last, past one of an attribute,
      expect ("ATTRIBUTE_ALIGNED16 (class) Box : public Shape { int a; };",              "M1:ATTRIBUTE_ALIGNED16|",
              is_CPP => True);                                                                                  -- with digits, as bullet's, whose class is taken for what it declares,
      expect ("FOO_DECLARE;",                                                             "");                  -- but not a macro alone.

      -- Variables.
      --
      expect ("extern int level;",                                                        "V:level|");
      expect ("extern const char *names[];",                                              "V:names|");          -- An array,
      expect ("extern void (*hook) (int);",                                               "V:hook|");           -- a pointer to a function,
      expect ("int a, *b, (*c) (int);",                                                   "V:a,b,c|");          -- several,
      expect ("int a = 1, b = f (2);",                                                    "V:a,b|");            -- with values, which may call a function,
      expect ("int a = MAX, b;",                                                          "V:a,b|");            -- or name another,
      expect ("struct S origin;",                                                         "V:origin|");         -- of a structure, but not its name,
      expect ("struct S;",                                                                "");                  -- nor that of one which is but declared,
      expect ("struct { int a; } anon;",                                                  "V:anon|");           -- but of one with no name.
      expect ("int Foo::count = 0;" & LF & "using Count = unsigned int;" & LF & "using namespace std;" & LF
            & "namespace fs = std::filesystem;",
              "",                                                                                                -- Not a member outside its class, nor a name of 'using'.
              is_CPP => True);

      expect ("static int counter = 0;",                                                  "");                  -- One with no symbol outside its file,
      expect ("static const char *const NAMES[] = { ""a"", ""b"" };",                     "");                  -- even with a value, where it is an array,
      expect ("static const int size = 6;",                                               "C:size|");           -- is bound as a constant, where it has a value.
      expect ("const int size = 5;",                                                      "V:size|");           -- One of 'const' with a value is a variable of C,
      expect ("const int size = 5;",                                                      "C:size|",            -- but a constant of C++,
              is_CPP => True);
      expect ("const int sizes[] = { 1, 2 };",                                            "C:sizes|",           -- an array too,
              is_CPP => True);
      expect ("constexpr int limit = 7;",                                                 "C:limit|",
              is_CPP => True);
      expect ("extern const int count;" & LF & "extern const int shared = 5;",            "V:count,shared|",    -- but not one which is 'extern'.
              is_CPP => True);

      -- Structures.
      --
      expect ("struct point { int x; int y; };",                                          "S:point|");          -- Not its members,
      expect ("union value { int i; float f; };",                                         "S:value|");
      expect ("class API Bar : public Base { public: int f (); int n; };",                "S:Bar|",
              is_CPP => True);
      expect ("typedef struct pair { int a; } pair_t;",                                   "S:pair_t|");         -- by the name of its typedef,
      expect ("typedef struct { int a; } anon_t;",                                        "S:anon_t|");
      expect ("typedef struct { int a; } item, *item_ptr;",                               "S:item|");           -- the first,
      expect ("typedef struct { int a; } __attribute__ ((packed)) packed_t;",             "S:packed_t|");       -- past an attribute,
      expect ("typedef struct point point_t;" & LF & "typedef int count_t;" & LF
            & "typedef void (*callback) (int);",
              "");                                                                                                -- but not another type.
      expect ("template <class T> struct Box { T t; };" & LF & "template <> struct Box<int> { int t; };",
              "",                                                                                                 -- Nor a template.
              is_CPP => True);

      -- Enumerations.
      --
      expect ("enum colour { RED, GREEN };",                                              "E:colour|");
      expect ("typedef enum { A, B } letter_t;",                                          "E:letter_t|");
      expect ("enum class Mode : int { On, Off };",                                       "E:Mode|",
              is_CPP => True);
      expect ("enum { ONE = 1, TWO = (1 << 1), THREE = MAKE (1, X) };",                   "C:ONE,TWO,THREE|");  -- The literals of one with no name.

      -- The constants of macros.
      --
      expect ("#define SIZE 42" & LF & "#define NAME ""lib""" & LF & "#define CHAR 'x'" & LF & "#define F (1)",
              "C:SIZE,NAME,CHAR,F|");                                                                             -- Of a literal,
      expect ("#define NEG (-1)" & LF & "#define SUM (NEG + 2)" & LF & "#define ALIAS NEG" & LF & "#define CAST ((int) 4)",
              "C:NEG,SUM,ALIAS,CAST|");                                                                           -- of an expression,
      expect ("enum { ONE = 1 };" & LF & "#define TWO (ONE + 1)",
              "C:ONE,TWO|");                                                                                      -- of the literals of an enumeration,
      expect ("#define LATER (EARLY + 1)" & LF & "#define EARLY 1",
              "C:EARLY|");                                                                                        -- but not of a macro defined after.
      expect ("#define EMPTY" & LF & "#define G(x) (x + 1)" & LF & "#define K() 1" & LF & "#define OTHER foo" & LF & "#define TYPE (int)"
              & LF & "#define BRACE { 1 }" & LF & "#define",
              "");                                                                                                -- Nor of anything else,
      expect ("  #  define  SPACED  3" & LF & "#define TAB" & HT & "4",
              "C:SPACED,TAB|");                                                                                   -- but where there are blanks,
      expect ("#defined 5" & LF & "#pragma pack 4" & LF & "x define Y 2",
              "");                                                                                                -- and not of another word.

      declare
         Text : constant String :=   "#ifdef _WIN32"          & LF
                                   & "int w (void);"          & LF
                                   & "#define SEP 92"         & LF
                                   & "#else"                  & LF
                                   & "int u (void);"          & LF
                                   & "#endif";
      begin
         check (Summary (Contents (Text, is_CPP => False, Ahead => (is_Whole => True, others => <>)), most_Names => 3),     -- A part which swig4ada does not see
                "a function (u)");                                                                                            -- is passed over,
         check (Summary (Contents (Text, is_CPP => False), most_Names => 3),                                                  -- where the macros ahead are whole.
                "2 functions (w, u) and a constant (SEP)");
      end;
   end Contents_Test;



   procedure Empty_Test
   is
      function Empty (Text : in String;   is_CPP : in Boolean := True) return String
      --
      -- The structures which have no data members, each followed by a ','.
      --
      is
         Result : unbounded_String;
      begin
         for Each of Contents (Text, is_CPP).Empty
         loop
            append (Result, Each & ",");
         end loop;

         return to_String (Result);
      end Empty;

   begin
      check (Empty ("struct S { int a; };"),                                    "");               -- A structure with members has them,
      check (Empty ("typedef struct { int a; } T;",           is_CPP => False), "");
      check (Empty ("struct S { int x, y; };"),                                 "");
      check (Empty ("struct S { int (*f) (int); };"),                           "");               -- as a pointer to a function,
      check (Empty ("struct S { int bits : 3; };"),                             "");               -- a field of bits,
      check (Empty ("struct S { char s [sizeof (int)]; };"),                    "");               -- an array,
      check (Empty ("struct S { int a = f (1); };"),                            "");               -- a member with a value,
      check (Empty ("struct S { std::function<void (int)> f; };"),              "");               -- a template of a function,
      check (Empty ("struct S { std::map<int, std::vector<int>> m; };"),        "");
      check (Empty ("struct S { struct In { int a; } in; };"),                  "");               -- or a nested one which it has,
      check (Empty ("class C { public: int a; };"),                             "");               -- also after an access.

      check (Empty ("class C { void f (); C (); virtual ~C (); };"),            "C,");             -- but a class of functions alone has none,
      check (Empty ("class C { public: void f (); };"),                         "C,");
      check (Empty ("class C { public: typedef int T; };"),                     "C,");
      check (Empty ("class C { void f () {}; };"),                              "C,");
      check (Empty ("class C { std::vector<int> f (); };"),                     "C,");
      check (Empty ("class C { std::map<int, std::vector<int>> f (); };"),      "C,");
      check (Empty ("class C { Q_SIGNALS: void f (); };"),                      "C,");
      check (Empty ("struct S { template <class T = int> void f (); };"),       "S,");
      check (Empty ("namespace geo { class C { void f () const; }; }"),         "geo::C,");
      check (Empty ("struct S { static int count; };"),                         "S,");             -- nor one of 'static' members,
      check (Empty ("struct S { typedef int T; friend class F; };"),            "S,");             -- types and friends,
      check (Empty ("struct S { using T = int; };"),                            "S,");
      check (Empty ("struct S { template <class T> using P = T *; };"),         "S,");
      check (Empty ("struct S { struct N; class D; };"),                        "S,");             -- or declarations of them,
      check (Empty ("struct S { enum class E : int; enum F : short; };"),       "S,");
      check (Empty ("struct S { struct N *p; };"),                              "");               -- but for a pointer to one,
      check (Empty ("struct S { enum E e : 3; };"),                             "");               -- or a member of one.
      check (Empty ("struct S { struct;"),                                      "");               -- One cut short is passed over.
      check (Empty ("struct S { enum E { A, B }; };"),                          "S,");
      check (Empty ("struct S { S &operator= (const S &); };"),                 "S,");             -- operators,
      check (Empty ("struct S { struct In { int a; }; };"),                     "S,");             -- a nested structure alone,
      check (Empty ("struct S { };"),                                           "S,");
      check (Empty ("typedef struct { } T;",                  is_CPP => False), "T,");
      check (Empty ("typedef enum { A } E;",                  is_CPP => False), "");             -- Not an enumeration.
      check (Empty ("struct S { DECLARE (S); };"),                              "S,");             -- or a macro, which it takes for a function,
      check (Empty ("class D : public B { void f (); };"),                      "D,");             -- even with a base, whose members it is given.
   end Empty_Test;



   procedure Summary_Test
   --
   -- What an '%include' binds which an '%import' does not, so not the types, which an
   -- '%import' binds in full.
   --
   is
      the_Content : Content;
   begin
      check (Summary (the_Content),                 "");
      check (Summary (the_Content, most_Names => 3), "");

      the_Content.Names (Functions).append ("f");
      check (Summary (the_Content),                 "a function");
      check (Summary (the_Content, most_Names => 3), "a function (f)");

      the_Content.Names (Functions)   .append ("g");
      the_Content.Names (Functions)   .append ("h");
      the_Content.Names (Variables)   .append ("x");
      the_Content.Names (Enumerations).append ("e");
      check (Summary (the_Content),                 "3 functions and a variable");
      check (Summary (the_Content, most_Names => 2), "3 functions (f, g, ...) and a variable (x)");
      check (Summary (the_Content, most_Names => 3), "3 functions (f, g, h) and a variable (x)");

      the_Content := (Names => [Constants  => ["A", "B"],
                                Structures => ["s"],
                                others     => []],
                      others => <>);
      check (Summary (the_Content),                 "2 constants");

      the_Content.by_Macros := 1;
      the_Content.Macros.append ("PNG_EXPORT");
      check (Summary (the_Content, most_Names => 1), "2 constants (A, ...) and a declaration by a macro (PNG_EXPORT)");

      the_Content.by_Macros := 3;
      check (Summary (the_Content),                 "2 constants and 3 declarations by macros");

      the_Content := (Names => [Structures   => ["s"],
                                Enumerations => ["e"],
                                others       => []],
                      others => <>);
      check (Summary (the_Content),                 "");     -- Of types alone, nothing.
   end Summary_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Declaration Tests");

      Framework.add_test_Routine (T, Types_Test      'Access, "Types Test");
      Framework.add_test_Routine (T, Structures_Test 'Access, "Structures Test");
      Framework.add_test_Routine (T, Others_Test     'Access, "Others Test");
      Framework.add_test_Routine (T, Conditions_Test 'Access, "Conditions Test");
      Framework.add_test_Routine (T, Namespaces_Test 'Access, "Namespaces Test");
      Framework.add_test_Routine (T, Subject_Test    'Access, "Subject Test");
      Framework.add_test_Routine (T, Overloads_Test  'Access, "Overloads Test");
      Framework.add_test_Routine (T, Names_Test      'Access, "Names Test");
      Framework.add_test_Routine (T, Uses_Test       'Access, "Uses Test");
      Framework.add_test_Routine (T, qualified_Test  'Access, "qualified Test");
      Framework.add_test_Routine (T, declared_At_Test'Access, "declared_At Test");
      Framework.add_test_Routine (T, named_At_Test   'Access, "named_At Test");
      Framework.add_test_Routine (T, near_Test       'Access, "near Test");
      Framework.add_test_Routine (T, declaring_Lines_Test'Access, "declaring_Lines Test");
      Framework.add_test_Routine (T, begun_At_Test       'Access, "begun_At Test");
      Framework.add_test_Routine (T, derived_From_Test   'Access, "derived_From Test");
      Framework.add_test_Routine (T, declared_Names_Test 'Access, "declared_Names Test");
      Framework.add_test_Routine (T, declaration_Text_Test'Access, "declaration_Text Test");
      Framework.add_test_Routine (T, Contents_Test        'Access, "Contents Test");
      Framework.add_test_Routine (T, Empty_Test           'Access, "Empty Test");
      Framework.add_test_Routine (T, Summary_Test         'Access, "Summary Test");
   end initialize;


end swig4ada_GUI_Tests.Declaration;
