with
     swig4ada_GUI.Header,

     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Header
is
   use
        Ahven,
        swig4ada_GUI.Header,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   function Image (Names : in Name_Set) return String
   is
      Result : unbounded_String;
   begin
      for Each of Names
      loop
         append (Result, Each & ' ');
      end loop;

      return to_String (Result);
   end Image;



   function Image (Includes : in Include_Vector) return String
   --
   -- Each is as <foo.h> or "foo.h", with a '?' when it is doubtful and a '+' when it is late.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Includes
      loop
         append (Result,   (if Each.is_Quoted then '"' & Each.Name & '"' else '<' & Each.Name & '>')
                         & (if Each.is_Doubtful then "?" else "")
                         & (if Each.is_Late     then "+" else "")
                         & ' ');
      end loop;

      return to_String (Result);
   end Image;



   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure Includes_Test
   is
   begin
      check (Image (to_Header (  "#ifndef FOO_H"             & LF
                               & "#define FOO_H"             & LF
                               & "#include <stdio.h>"        & CR & LF
                               & "  #  include ""a b.h"" // c" & LF
                               & "/* #include ""not.h"" */"  & LF
                               & "// #include ""not.h"""     & LF
                               & "#include /* d */ ""c.h"""  & LF
                               & "#include MACRO"            & LF
                               & "#endif").Includes),
             "<stdio.h> ""a b.h"" ""c.h"" ");
   end Includes_Test;



   procedure doubtful_Includes_Test
   is
   begin
      check (Image (to_Header (  "#ifdef A"            & LF & "#include ""a.h""" & LF
                               & "#else"               & LF & "#include ""b.h""" & LF
                               & "#endif"              & LF & "#include ""c.h""" & LF
                               & "#if A > 1"           & LF & "#include ""d.h""" & LF
                               & "#elif A"             & LF & "#include ""e.h""" & LF
                               & "#endif"              & LF
                               & "#if !defined (A)"    & LF & "#include ""f.h""" & LF
                               & "#else"               & LF & "#include ""g.h""" & LF
                               & "#endif"              & LF
                               & "#ifdef __cplusplus"  & LF & "#include ""h.h""" & LF
                               & "#endif"              & LF).Includes),
             """a.h""? ""b.h"" ""c.h"" ""d.h""? ""e.h""? ""f.h"" ""g.h""? ");
   end doubtful_Includes_Test;



   procedure late_Includes_Test
   is
   begin
      check (Image (to_Header (  "#include ""a.h"""  & LF
                               & "typedef int T;"    & LF
                               & "#include ""b.h"""  & LF
                               & "T f (void);"       & LF
                               & "T g (void);"       & LF
                               & "#include ""c.h""").Includes),
             """a.h"" ""b.h"" ""c.h""+ ");
   end late_Includes_Test;



   procedure CPP_Test
   is
      procedure check (Text : in String;   is_CPP : in Boolean)
      is
      begin
         assert (to_Header (Text).is_CPP = is_CPP,   "'" & Text & "' is C++ ? ... failed !");
      end check;

   begin
      check ("class Foo;",                                                             True);
      check ("namespace foo { int f (); }",                                            True);
      check ("template <typename T> T f (T t);",                                       True);
      check ("int f (std::string s);",                                                 True);
      check ("#include <vector>",                                                      True);
      check ("",                                                                       False);
      check ("struct foo { int class; };",                                             False);
      check ("#include <stdio.h>",                                                     False);
      check ("/* class Foo */ int f (void);",                                          False);
      check ("// class Foo \" & LF & " class Bar;",                                    False);
      check ("const char *s = ""class Foo;"";",                                        False);
      check ("#error don't include this, class Foo" & LF & "int f (void);",            False);
      check ("#ifdef __cplusplus" & LF & "extern ""C"" { class Foo;" & LF & "#endif",  False);
   end CPP_Test;



   procedure Names_Test
   is
      the_Header : constant Item := to_Header (  "#if INT_MAX > 1"                           & LF
                                               & "#define FOO_API"                           & LF
                                               & "#define FOO_SIZE BUFSIZ"                   & LF
                                               & "#endif"                                    & LF
                                               & "FOO_API FILE *f (std::string s, ::std ::vector<int> v);");
   begin
      check (Image (the_Header.tested_Names),     "1 INT_MAX ");
      check (Image (the_Header.empty_Macros),     "FOO_API ");
      check (Image (the_Header.standard_Names),   "string vector ");

      assert (the_Header.Names.contains ("FILE"),         "'FILE' is used ... failed !");
      assert (the_Header.Names.contains ("BUFSIZ"),       "'BUFSIZ' is used ... failed !");
      assert (not the_Header.Names.contains ("INT_MAX"),  "'INT_MAX' is not in the code ... failed !");
   end Names_Test;



   procedure Structures_Test
   is
      procedure check (Text : in String;   has_Structures : in Boolean)
      is
      begin
         assert (to_Header (Text).has_Structures = has_Structures,   "'" & Text & "' has structures ? ... failed !");
      end check;

   begin
      check ("struct Foo { int a; };",                        True);
      check ("typedef union { int a; float b; } Foo;",        True);
      check ("class API Foo : public Bar" & LF & "{" & LF,    True);
      check ("struct Foo;",                                   False);
      check ("typedef struct Foo *Foo_p; enum E { a, b };",   False);

      check ("int f (struct Foo *foo) { return foo->a; }",    False);     -- The body of a function is not,
      check ("#define GET(name) int get_ ## name (struct Foo *foo) { return foo->name; }",   False);     -- as fann_internal.h has,
      check ("void f (struct Foo *);" & LF & "struct Bar { int a; };",           True);      -- but a structure after one is,
      check ("struct __attribute__ ((packed)) Foo { int a; };",                  True);      -- as is one with an attribute,
      check ("#define OPEN (" & LF & "int a;" & LF & "struct Bar { int b; };",   True);      -- and one after a parenthesis left open,
      check ("#define OPEN (" & LF & "struct Bar { int b; };",                   True);
      check ("PACKED (struct Foo { int a; });",                                  True);      -- or within one,
      check ("void f (int a, struct Foo *foo, struct Bar *bar) { }",             False);     -- but not two parameters,
      check ("struct Foo *next (struct Foo *foo) { return foo; }",               False);     -- nor a result and a parameter,
      check ("void f (struct Foo *foo) { }" & LF & "struct Bar { int b; };",     True);      -- which a structure may follow,
      check ("ATTRIBUTE_ALIGNED16(class) Box : public Shape" & LF & "{",         True);      -- nor a word alone, as bullet has,
      check ("ALIGNED (struct) Foo { int a; };",                                 True);
      check ("ALIGNED (union) Foo { int a; };",                                  True);
      check ("#define CLOSE )" & LF & "struct Bar { int b; };",                  True);      -- and a parenthesis which closes none is passed over.
   end Structures_Test;



   procedure bare_Test
   is
   begin
      assert (    to_Header ("#include ""a.h""" & LF & "// None; here").is_Bare,   "nothing is declared ... failed !");
      assert (not to_Header ("#include ""a.h""" & LF & "int f (void);").is_Bare,   "'f' is declared ... failed !");
   end bare_Test;



   procedure Macros_Test
   is
      the_Header : constant Item := to_Header (  "#define ONE"         & LF
                                               & "#define TWO 2"       & LF
                                               & "#define THREE(a) a"  & LF
                                               & "int four;");
   begin
      check (Image (the_Header.Macros),         "ONE THREE TWO ");
      check (Image (the_Header.empty_Macros),   "ONE ");
   end Macros_Test;



   procedure Comments_Test
   --
   -- The lines of what is left keep their numbers.
   --
   is
   begin
      check (without_Comments ("a /* b" & LF & "c */ d" & LF & "e"),       "a   d" & LF & LF & "e");
      check (without_Comments ("a // b" & LF & "c"),                       "a  " & LF & "c");
      check (without_Comments ("#define a \" & LF & "   b" & LF & "c"),    "#define a     b" & LF & LF & "c");
   end Comments_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Header Tests");

      Framework.add_test_Routine (T, Includes_Test         'Access, "Includes Test");
      Framework.add_test_Routine (T, doubtful_Includes_Test'Access, "doubtful Includes Test");
      Framework.add_test_Routine (T, late_Includes_Test    'Access, "late Includes Test");
      Framework.add_test_Routine (T, CPP_Test              'Access, "C++ Test");
      Framework.add_test_Routine (T, Names_Test            'Access, "Names Test");
      Framework.add_test_Routine (T, Structures_Test       'Access, "Structures Test");
      Framework.add_test_Routine (T, bare_Test             'Access, "bare Test");
      Framework.add_test_Routine (T, Macros_Test           'Access, "Macros Test");
      Framework.add_test_Routine (T, Comments_Test         'Access, "Comments Test");
   end initialize;


end swig4ada_GUI_Tests.Header;
