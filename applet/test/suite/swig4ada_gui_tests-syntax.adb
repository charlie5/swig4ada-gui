with
     swig4ada_GUI.Syntax,

     ada.Characters.latin_1,
     ada.Strings.fixed,
     ada.Strings.maps,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Syntax
is
   use
        Ahven,
        swig4ada_GUI.Syntax,
        ada.Strings.unbounded;

   LF : constant Character := ada.Characters.latin_1.LF;



   function Image (Text : in String) return String
   --
   -- Each span, as its letter with its text within [], and with '|' for an end of line.
   --
   is
      Letter : constant array (Kind) of Character := [Comment      => 'C',
                                                      Directive    => 'D',
                                                      Preprocessor => 'P',
                                                      Literal      => 'L',
                                                      Code         => 'K'];
      Result : unbounded_String;
   begin
      for Each of Spans_of (Text)
      loop
         if Result /= ""
         then
            append (Result, " ");
         end if;

         append (Result, Letter (Each.Kind) & "[" & Text (Each.First .. Each.Last) & "]");
      end loop;

      return ada.Strings.fixed.Translate (to_String (Result),
                                          ada.Strings.maps.to_Mapping ([1 => LF], "|"));
   end Image;



   procedure check (Text : in String;   Expected : in String)
   is
      Found : constant String := Image (Text);
   begin
      assert (Found = Expected,   "'" & Found & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure Directives_Test
   is
   begin
      check ("%module shop_c",                          "D[%module]");
      check ("%include <std_string.i>",                 "D[%include] L[<std_string.i>]");
      check ("%include ""shop.h""",                     "D[%include] L[""shop.h""]");
      check ("%import(module=""geo"") ""geo.h""",       "D[%import] L[""geo""] L[""geo.h""]");
      check ("%feature(""notabstract"") Shape;",        "D[%feature] L[""notabstract""]");
      check ("%ignore shop::Shop::stock;",              "D[%ignore]");

      check ("%template (V) std::vector<int>;",         "D[%template]");                  -- Not the name of a file.
      check ("%include <a.i>" & LF & "x<int> y;",       "D[%include] L[<a.i>]");          -- Nor on the next line.
      check ("%include <a.i",                           "D[%include]");                   -- Nor where it has no end.
      check ("x = 5 % y;",                              "");                              -- Not a directive.
      check ("%",                                       "");
   end Directives_Test;



   procedure Comments_Test
   is
   begin
      check ("// With ""quotes"" and %ignore.",         "C[// With ""quotes"" and %ignore.]");
      check ("/* Two" & LF & "lines */ %ignore x;",     "C[/* Two|lines */] D[%ignore]");
      check ("%ignore x;   // Why.",                    "D[%ignore] C[// Why.]");
      check ("/* With no end" & LF & "%ignore x;",      "C[/* With no end|%ignore x;]");
      check ("""http://example.org""",                  "L[""http://example.org""]");     -- Not a comment in a string.
      check ("// One" & LF & "%ignore x;",              "C[// One] D[%ignore]");
   end Comments_Test;



   procedure Preprocessor_Test
   is
   begin
      check ("#define X 1",                             "P[#define]");
      check ("  #  ifdef X",                            "P[#  ifdef]");
      check ("a # b",                                   "");                              -- Not at the start of a line.
      check ("x;" & LF & "#endif",                      "P[#endif]");
      check ("#include <stdio.h>",                      "P[#include] L[<stdio.h>]");
   end Preprocessor_Test;



   procedure Literals_Test
   is
   begin
      check ("""With no end",                           "L[""With no end]");
      check ("""a\""b"" c",                             "L[""a\""b""]");
      check ("'x' '\''",                                "L['x'] L['\'']");
      check ("don't",                                   "");                              -- No quote ends it.
      check ("""a" & LF & "%ignore x;",                 "L[""a] D[%ignore]");             -- Not past the end of its line.
   end Literals_Test;



   procedure Code_Test
   is
   begin
      check ("%{" & LF & "#include ""shop.h""" & LF & "%}",
             "D[%{] K[|#include ""shop.h""|] P[#include] L[""shop.h""] D[%}]");

      check ("%inline %{" & LF & "int f ();" & LF & "%}" & LF & "%ignore f;",
             "D[%inline] D[%{] K[|int f ();|] D[%}] D[%ignore]");

      check ("%{ x %ignore y %}",                       "D[%{] K[ x %ignore y ] D[%}]");                   -- No directive in C.
      check ("%{ /* %} */",                             "D[%{] K[ /* ] C[/* ] D[%}]");                     -- The end of the block ends a comment,
      check ("%{ ""%}"" %}",                            "D[%{] K[ ""] L[""] D[%}] L["" %}]");             -- and a string,
      check ("%{ a %%} b %}",                           "D[%{] K[ a %%} b ] D[%}]");                       -- but not after a '%'.
      check ("%{%}",                                    "D[%{] D[%}]");
      check ("%{ int x;",                               "D[%{] K[ int x;]");                               -- With no end.
      check ("%{ int x; %ignore",                       "D[%{] K[ int x; %ignore]");
   end Code_Test;



   procedure Slice_Test
   --
   -- The spans are of the indices of the Text, not of its characters.
   --
   is
      Whole : constant String := "xx%ignore y;";
      Spans : constant Span_Vector := Spans_of (Whole (3 .. Whole'Last));
   begin
      assert (Natural (Spans.Length) = 1
              and then Spans (1) = (Directive, 3, 9),
              "The span of a slice is of its indices ... failed !");
   end Slice_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Syntax Tests");

      Framework.add_test_Routine (T, Directives_Test  'Access, "Directives Test");
      Framework.add_test_Routine (T, Comments_Test    'Access, "Comments Test");
      Framework.add_test_Routine (T, Preprocessor_Test'Access, "Preprocessor Test");
      Framework.add_test_Routine (T, Literals_Test    'Access, "Literals Test");
      Framework.add_test_Routine (T, Code_Test        'Access, "Code Test");
      Framework.add_test_Routine (T, Slice_Test       'Access, "Slice Test");
   end initialize;


end swig4ada_GUI_Tests.Syntax;
