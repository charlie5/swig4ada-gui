with
     swig4ada_GUI.Declaration,

     ada.Characters.latin_1,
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



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Declaration Tests");

      Framework.add_test_Routine (T, Types_Test     'Access, "Types Test");
      Framework.add_test_Routine (T, Structures_Test'Access, "Structures Test");
      Framework.add_test_Routine (T, Others_Test    'Access, "Others Test");
      Framework.add_test_Routine (T, Conditions_Test'Access, "Conditions Test");
      Framework.add_test_Routine (T, Namespaces_Test'Access, "Namespaces Test");
      Framework.add_test_Routine (T, Subject_Test   'Access, "Subject Test");
      Framework.add_test_Routine (T, Overloads_Test 'Access, "Overloads Test");
      Framework.add_test_Routine (T, Names_Test     'Access, "Names Test");
      Framework.add_test_Routine (T, Uses_Test      'Access, "Uses Test");
      Framework.add_test_Routine (T, qualified_Test 'Access, "qualified Test");
   end initialize;


end swig4ada_GUI_Tests.Declaration;
