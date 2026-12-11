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
   end initialize;


end swig4ada_GUI_Tests.Declaration;
