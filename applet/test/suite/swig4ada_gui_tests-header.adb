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
   -- Each is as <foo.h> or "foo.h", with a '?' when it is doubtful, and the macro which it needs,
   -- and a '+' when it is late.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Includes
      loop
         append (Result,   (if Each.is_Quoted then '"' & Each.Name & '"' else '<' & Each.Name & '>')
                         & (if Each.is_Doubtful then "?" & to_String (Each.needed_Macro) else "")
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
             """a.h""?A ""b.h"" ""c.h"" ""d.h""? ""e.h""? ""f.h"" ""g.h""?A ");
   end doubtful_Includes_Test;



   procedure needed_Macros_Test
   --
   -- The macro on whose definition alone a doubtful include turns.
   --
   is
   begin
      check (Image (to_Header (  "#ifndef LIB_INCLUDE"           & LF
                               &    "#ifdef FIXED"               & LF & "#include ""fixed.h"""   & LF     -- As in fann.h.
                               &    "#else"                      & LF & "#include ""float.h"""   & LF
                               &    "#endif"                     & LF
                               & "#else"                         & LF & "#include ""data.h"""    & LF
                               &    "#ifdef A"                   & LF & "#include ""two.h"""     & LF     -- Within two doubtful parts.
                               &    "#endif"                     & LF
                               & "#endif"                        & LF
                               & "#if defined A"                 & LF & "#include ""p.h"""       & LF
                               & "#endif"                        & LF
                               & "#if defined(B) && defined(C)"  & LF & "#include ""q.h"""       & LF
                               & "#endif"                        & LF
                               & "#if definedX"                  & LF & "#include ""r.h"""       & LF
                               & "#endif"                        & LF
                               & "#ifdef A B"                    & LF & "#include ""s.h"""       & LF
                               & "#endif"                        & LF
                               & "#ifdef __cplusplus"            & LF
                               & "#else"                         & LF
                               &    "#ifdef D"                   & LF & "#include ""t.h"""       & LF     -- Only for C, which is not doubtful.
                               &    "#endif"                     & LF
                               & "#endif"                        & LF
                               & "#if ! defined ( E )"           & LF & "#include ""u.h"""       & LF
                               & "#else"                         & LF & "#include ""v.h"""       & LF
                               & "#endif"                        & LF
                               & "#ifdef F"                      & LF & "#include ""w.h"""       & LF
                               & "#elif defined G"               & LF & "#include ""x.h"""       & LF     -- Which tests another.
                               & "#endif"                        & LF
                               & "#if defined ()"                & LF & "#include ""y.h"""       & LF
                               & "#endif"                        & LF).Includes),
             """fixed.h""?FIXED ""float.h"" ""data.h""?LIB_INCLUDE ""two.h""? ""p.h""?A ""q.h""? ""r.h""? ""s.h""? "
           & """t.h""?D ""u.h"" ""v.h""?E ""w.h""?F ""x.h""? ""y.h""? ");

      check (Image (to_Header (  "#define M"                     & LF                                     -- One which the header has defined by then is not doubtful,
                               & "#ifdef M"                      & LF & "#include ""a.h"""       & LF
                               & "#endif"                        & LF
                               & "#ifdef N"                      & LF & "#include ""b.h"""       & LF     -- but one which it defines after is,
                               & "#endif"                        & LF
                               & "#define N"                     & LF
                               & "#define U"                     & LF
                               & "#undef U"                      & LF
                               & "#ifdef U"                      & LF & "#include ""c.h"""       & LF     -- and one which it has undefined,
                               & "#endif"                        & LF
                               & "#ifdef X"                      & LF & "#define V"              & LF     -- or defined in a doubtful part.
                               & "#endif"                        & LF
                               & "#ifdef V"                      & LF & "#include ""d.h"""       & LF
                               & "#endif"                        & LF
                               & "#define (x)"                   & LF                                     -- A define with no name defines none,
                               & "#if V > 1"                     & LF & "#include ""e.h"""       & LF     -- so is not that which this needs.
                               & "#endif"                        & LF).Includes),
             """a.h"" ""b.h""?N ""c.h""?U ""d.h""?V ""e.h""? ");
   end needed_Macros_Test;



   procedure sure_Macros_Test
   --
   -- Those which are defined outside any doubtful part.
   --
   is
      the_Header : constant Item := to_Header (  "#ifndef G_H"     & LF & "#define G_H"   & LF
                                               & "#define ONE 1"   & LF
                                               & "#ifdef X"        & LF & "#define TWO"   & LF & "#endif" & LF
                                               & "#ifndef Y"       & LF & "#define THREE" & LF
                                               & "#else"           & LF & "#define FOUR"  & LF & "#endif" & LF
                                               & "#if __cplusplus >= 201402L" & LF & "#define CPP"   & LF     -- As in boost.
                                               & "#elif defined (_MSC_VER)"   & LF & "#define MSC"   & LF
                                               & "#endif"                     & LF
                                               & "#endif");
   begin
      check (Image (the_Header.Macros),        "FOUR G_H MSC ONE THREE TWO ");
      check (Image (the_Header.sure_Macros),   "G_H ONE THREE ");

      check (Image (to_Header (  "#define A"   & LF & "#define B"   & LF & "#define C" & LF
                               & "#undef A"    & LF                                           -- That which is undefined is not sure,
                               & "#ifdef X"    & LF & "#undef B"    & LF & "#endif"   & LF   -- unless that is on some condition.
                               & "#undef D").sure_Macros),
             "B C ");
   end sure_Macros_Test;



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



   procedure Enumerations_Test
   is
      procedure check (Text : in String;   has_Enumerations : in Boolean)
      is
      begin
         assert (to_Header (Text).has_Enumerations = has_Enumerations,   "'" & Text & "' has enumerations ? ... failed !");
      end check;

   begin
      check ("enum E { a, b };",                                True);      -- One with a tag,
      check ("typedef enum { a, b } E;",                        True);      -- or of a typedef,
      check ("typedef" & LF & "enum" & LF & "{" & LF & "a",     True);
      check ("enum class E : int { a, b };",                    True);      -- or of C++,
      check ("enum struct E { a, b };",                         True);
      check ("#define E_START typedef enum E { \" & LF & "a",   True);      -- or in the body of a macro, which may be used here,
      check ("enum E;",                                         False);     -- but not one which is only declared,
      check ("typedef enum E E;",                               False);
      check ("struct S { int a; };",                            False);     -- nor a structure,
      check ("enum { a, b };",                                  False);     -- nor one with no name, which is no type,
      check ("enum : int { a, b };",                            False);
      check ("typedef int T;" & LF & "enum { a, b };",          False);     -- after a typedef which has ended,
      check ("#define CONSTANT(a) enum { a }",                  False);     -- as boost's BOOST_STATIC_CONSTANT has,
      check ("void f (enum E e) { }",                           False);     -- nor the body of a function with one.
   end Enumerations_Test;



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
      Framework.add_test_Routine (T, Enumerations_Test     'Access, "Enumerations Test");
      Framework.add_test_Routine (T, needed_Macros_Test    'Access, "needed Macros Test");
      Framework.add_test_Routine (T, sure_Macros_Test      'Access, "sure Macros Test");
      Framework.add_test_Routine (T, bare_Test             'Access, "bare Test");
      Framework.add_test_Routine (T, Macros_Test           'Access, "Macros Test");
      Framework.add_test_Routine (T, Comments_Test         'Access, "Comments Test");
   end initialize;


end swig4ada_GUI_Tests.Header;
