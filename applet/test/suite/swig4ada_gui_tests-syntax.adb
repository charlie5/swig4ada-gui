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
   HT : constant Character := ada.Characters.latin_1.HT;



   function Image (Text : in String;   of_Ada : in Boolean := False) return String
   --
   -- Each span, as its letter with its text within [], and with '|' for an end of line. Those
   -- of Ada where of_Ada, else those of an interface file.
   --
   is
      Letter : constant array (Kind) of Character := [Comment      => 'C',
                                                      Directive    => 'D',
                                                      Preprocessor => 'P',
                                                      Literal      => 'L',
                                                      Code         => 'K'];
      Spans  : constant Span_Vector := (if of_Ada then Ada_Spans_of (Text) else Spans_of (Text));
      Result :          unbounded_String;
   begin
      for Each of Spans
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



   procedure Ada_Test
   --
   -- Of the specs which the source shows.
   --
   is
      procedure check_Ada (Text : in String;   Expected : in String)
      is
         Found : constant String := Image (Text, of_Ada => True);
      begin
         assert (Found = Expected,   "'" & Found & "' should be '" & Expected & "' ... failed !");
      end check_Ada;

   begin
      check_Ada ("package geo_c.Circle is",          "D[package] D[is]");
      check_Ada ("PACKAGE Foo IS",                    "D[PACKAGE] D[IS]");                   -- Of any case.
      check_Ada ("procedure scale; -- Of it.",        "D[procedure] C[-- Of it.]");          -- A comment, to the end of its line,
      check_Ada ("x : Integer; -- One." & LF & "end;", "C[-- One.] D[end]");
      check_Ada ("-- 'a' ""b""",                      "C[-- 'a' ""b""]");                    -- which holds what it may.
      check_Ada ("x - -1",                            "");                                   -- Two minus signs apart.
      check_Ada ("Name : constant String := ""a b"";", "D[constant] L[""a b""]");           -- A string,
      check_Ada ("S := ""say """"hi"""""";",          "L[""say """"hi""""""]");              -- with quotes in it,
      check_Ada ("S := ""open",                       "L[""open]");                          -- or not closed,
      check_Ada ("S := ""open" & LF & "is",           "L[""open] D[is]");                    -- which its line ends.
      check_Ada ("C : Character := 'a';",             "L['a']");                             -- A character,
      check_Ada ("C := ''';",                         "L[''']");                             -- even of an apostrophe,
      check_Ada ("C := 'a'",                          "L['a']");                             -- at the end of the text.
      check_Ada ("Item'Class",                        "");                                   -- An attribute is not a character,
      check_Ada ("Item'Access",                       "");                                   -- nor a word, though reserved,
      check_Ada ("f (x)'Range",                       "");                                   -- after a ')' too,
      check_Ada ("Item 'Access",                      "");                                   -- or a blank,
      check_Ada ("T'('x')",                           "L['x']");                             -- nor a qualified expression.
      check_Ada ("access all",                        "D[access] D[all]");
      check_Ada ("type is_Done",                      "D[type]");                            -- A word which but begins with one,
      check_Ada ("Reuse",                             "");                                   -- or ends with one,
      check_Ada ("x_is",                              "");                                   -- or holds one after a '_',
      check_Ada ("é is",                              "D[is]");
      check_Ada ("éis",                               "");                                   -- or a letter of UTF-8.
      check_Ada ("is",                                "D[is]");                              -- At the ends of the text.
      check_Ada ("",                                  "");
      check_Ada ("some",                              "D[some]");                            -- Of Ada 2022,
      check_Ada ("xor",                               "D[xor]");                             -- the last,
      check_Ada ("abort",                             "D[abort]");                           -- and the first.
   end Ada_Test;



   procedure Indentation_Test
   is
      procedure check_Indentation (Line : in String;   Expected : in String)
      is
         Found : constant String := Indentation (Line);
      begin
         assert (Found = Expected,   "'" & Line & "' is indented by '" & Found & "' ... failed !");
      end check_Indentation;

   begin
      check_Indentation ("   %ignore x;",       "   ");
      check_Indentation (HT & " x",             HT & " ");             -- Tabs too,
      check_Indentation (" " & HT & HT & "x",   " " & HT & HT);
      check_Indentation ("x  y",                "");                   -- but only those it begins with.
      check_Indentation ("   ",                 "   ");                -- A line of nothing else.
      check_Indentation ("",                    "");
      check_Indentation ("  " & LF & "  x",     "  ");                 -- Nor a line end.
      check_Indentation (String'("abc   ") (4 .. 6), "   ");          -- Of a slice.
   end Indentation_Test;



   procedure Swapped_Test
   is
      procedure check_Swapped (First : in String;   Second : in String;   Expected : in String)
      is
         function lines (Text : in String) return String
         is (ada.Strings.fixed.Translate (Text, ada.Strings.maps.to_Mapping ("|", [1 => LF])));

         Found : constant String := ada.Strings.fixed.Translate (Swapped (lines (First), lines (Second)),
                                                                 ada.Strings.maps.to_Mapping ([1 => LF], "|"));
      begin
         assert (Found = Expected,   "'" & First & "' and '" & Second & "' are '" & Found & "' swapped ... failed !");
      end check_Swapped;

   begin
      check_Swapped ("a|",      "b|",      "b|a|");
      check_Swapped ("a|b|",    "c|",      "c|a|b|");        -- Lines moved down,
      check_Swapped ("a|",      "b|c|",    "b|c|a|");        -- or up.
      check_Swapped ("a|",      "b",       "b|a");           -- The last of the text, with no line end, keeps none.
      check_Swapped ("a|b|",    "c",       "c|a|b");
      check_Swapped ("|",       "b",       "b|");            -- A blank line.
      check_Swapped ("a|",      "",        "a|");            -- Nothing.
      check_Swapped ("",        "b",       "b");
      check_Swapped ("a",       "b",       "ba");            -- Not of whole lines, so but put together.

      declare
         Text : constant String := "xa" & LF;
      begin
         assert (Swapped (Text (2 .. 3), "b") = "b" & LF & "a",   "lines of a slice are swapped wrong ... failed !");
      end;
   end Swapped_Test;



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



   procedure Toggled_Test
   --
   -- Putting lines in a comment, and out of one. A '|' stands for a line end.
   --
   is
      function lines (Image : in String) return String
      is (ada.Strings.fixed.Translate (Image, ada.Strings.maps.to_Mapping ("|", [1 => LF])));


      procedure check_Toggled (Before : in String;   After : in String;   Reversible : in Boolean := True)
      is
         Found : constant String := ada.Strings.fixed.Translate (Toggled (lines (Before)),
                                                                 ada.Strings.maps.to_Mapping ([1 => LF], "|"));
      begin
         assert (Found = After,                                 "'" & Before & "' is '" & Found & "', not '" & After & "' ... failed !");
         assert (not Reversible
                 or else Toggled (Toggled (lines (Before))) = lines (Before),   "'" & Before & "' is not as it was after two ... failed !");
      end check_Toggled;

   begin
      check_Toggled ("%ignore foo;",                        "// %ignore foo;");
      check_Toggled ("// %ignore foo;",                     "%ignore foo;");
      check_Toggled ("//%ignore foo;",                      "%ignore foo;",                       Reversible => False);     -- With no blank after it.
      check_Toggled ("%ignore a;|%ignore b;|",              "// %ignore a;|// %ignore b;|");     -- The end of the last line is kept,
      check_Toggled ("%ignore a;||%ignore b;",              "// %ignore a;||// %ignore b;");     -- as are blank lines,
      check_Toggled ("%ignore a;|   |%ignore b;",           "// %ignore a;|   |// %ignore b;");
      check_Toggled ("  %ignore a;|    %ignore b;",         "  // %ignore a;|  //   %ignore b;");     -- at the least indentation.
      check_Toggled ("  // %ignore a;|  //   %ignore b;",   "  %ignore a;|    %ignore b;");
      check_Toggled ("   %ignore a;||   %ignore b;",       "   // %ignore a;||   // %ignore b;");     -- A blank line has none.
      check_Toggled (ASCII.HT & "%ignore a;",               ASCII.HT & "// %ignore a;");
      check_Toggled ("// %ignore a;|%ignore b;",            "// // %ignore a;|// %ignore b;");     -- Not each is in one, so each is put in one.
      check_Toggled ("//",                                  "",                                   Reversible => False);
      check_Toggled ("",                                    "");     -- Nothing is put in one.
      check_Toggled ("   |",                                "   |");

      assert (    are_Commented (lines ("// a||  //b|")),   "commented ... failed !");
      assert (not are_Commented (lines ("// a|b")),         "one is not ... failed !");
      assert (not are_Commented (lines ("  |")),            "only blank ... failed !");
      assert (not are_Commented ("/ a"),                    "one slash ... failed !");
   end Toggled_Test;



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
      Framework.add_test_Routine (T, Ada_Test         'Access, "Ada Test");
      Framework.add_test_Routine (T, Indentation_Test 'Access, "Indentation Test");
      Framework.add_test_Routine (T, Swapped_Test     'Access, "Swapped Test");
      Framework.add_test_Routine (T, Toggled_Test     'Access, "Toggled Test");
   end initialize;


end swig4ada_GUI_Tests.Syntax;
