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



   procedure Brackets_Test
   is
      function Image (the_Pair : in Bracket_Pair) return String
      is (the_Pair.Own  .First'Image & the_Pair.Own  .Last'Image & " >"
        & the_Pair.Match.First'Image & the_Pair.Match.Last'Image);


      procedure check_Brackets (Text : in String;   Index : in Positive;   Expected : in String)
      is
         Found : constant String := Image (Brackets_at (ada.Strings.fixed.Translate (Text, ada.Strings.maps.to_Mapping ("|", [1 => LF])),
                                                        Index));
      begin
         assert (Found = Expected,   "the brackets of '" & Text & "' at" & Index'Image & " are '" & Found & "', not '" & Expected & "' ... failed !");
      end check_Brackets;

   begin
      check_Brackets ("f (a, (b))",   3, " 3 3 > 10 10");     -- An opening one,
      check_Brackets ("f (a, (b))",  10, " 10 10 > 3 3");     -- a closing one, rather than that before it,
      check_Brackets ("f (a, (b))",   7, " 7 7 > 9 9");       -- one within,
      check_Brackets ("f (a, (b))",   4, " 3 3 > 10 10");     -- that before, where that at the place is not one,
      check_Brackets ("f (a, (b))",  11, " 10 10 > 3 3");     -- as at the end of the text,
      check_Brackets ("f (a, (b))",   2, " 0 0 > 0 0");       -- and none where neither is.

      check_Brackets ("{ [ ( ) ] }",  1, " 1 1 > 11 11");     -- Each kind,
      check_Brackets ("{ [ ( ) ] }",  3, " 3 3 > 9 9");
      check_Brackets ("{ [ ( ) ] }",  9, " 9 9 > 3 3");
      check_Brackets ("( ] )",        1, " 1 1 > 5 5");       -- which pairs only with its kind.
      check_Brackets ("[ ) ]",        5, " 5 5 > 1 1");

      check_Brackets ("f ("")"") // )",   3, " 3 3 > 7 7");     -- Not those in a string or a comment,
      check_Brackets ("( /* ) */ )",      1, " 1 1 > 11 11");
      check_Brackets ("f ("")"") // )",  12, " 0 0 > 0 0");     -- which are none.
      check_Brackets ("f ("")"") // )",   5, " 0 0 > 0 0");
      check_Brackets ("( // )|)",         1, " 1 1 > 8 8");     -- One which ends a comment.

      check_Brackets ("(a",   1, " 1 1 > 0 0");     -- With no pair.
      check_Brackets (")",    1, " 1 1 > 0 0");

      check_Brackets ("%{|x|%}",  1, " 1 2 > 6 7");     -- A block of code, at its '%',
      check_Brackets ("%{|x|%}",  2, " 1 2 > 6 7");     -- at its '{',
      check_Brackets ("%{|x|%}",  3, " 1 2 > 6 7");     -- and after it.
      check_Brackets ("%{|x|%}",  6, " 6 7 > 1 2");
      check_Brackets ("%{|x|%}",  8, " 6 7 > 1 2");
      check_Brackets ("%{%}",     1, " 1 2 > 3 4");     -- One with no code,
      check_Brackets ("%{%}",     4, " 3 4 > 1 2");
      check_Brackets ("%{|(",     1, " 1 2 > 0 0");     -- one not closed,
      check_Brackets ("%{ %}|%ignore a;|%{ %}",  4, " 4 5 > 1 2");      -- and one of several,
      check_Brackets ("%{ %}|%ignore a;|%{ %}", 18, " 18 19 > 21 22");  -- with a directive between.
      check_Brackets ("%{ %}|%ignore a;|%{ %}", 21, " 21 22 > 18 19");
      check_Brackets ("%ignore a;",               2, " 0 0 > 0 0");     -- Not another directive,
      check_Brackets ("%{%{%}",                   3, " 1 2 > 5 6");     -- nor code which is but '%{'.

      check_Brackets ("%{ f(x) %}",             5, " 5 5 > 7 7");       -- In the code of a block,
      check_Brackets ("%{ ( /* ) */ ) %}",      4, " 4 4 > 14 14");
      check_Brackets ("%{ /* ( */ %}",          7, " 0 0 > 0 0");       -- Not one in a comment there,
      check_Brackets ("%{ ( %} )",              4, " 4 4 > 0 0");       -- but not out of it,
      check_Brackets ("%{ ( %} )",              9, " 9 9 > 0 0");       -- nor into it,
      check_Brackets ("( %{ ) %}",              6, " 6 6 > 0 0");       -- from either side.
      check_Brackets ("{ %{} %} }",             1, " 1 1 > 10 10");     -- Code which begins with one.
      check_Brackets ("{ %{} %} }",             5, " 5 5 > 0 0");
      check_Brackets ("%{ ( %} %{ ) %}",        4, " 4 4 > 0 0");       -- Not into another block,
      check_Brackets ("%{ ( %} %{ ) %}",       12, " 12 12 > 0 0");
      check_Brackets ("( %{ )",                 1, " 1 1 > 0 0");       -- even one not closed.
      check_Brackets ("{ %{ } %} }",            1, " 1 1 > 11 11");
      check_Brackets ("{ %{ } %} }",           11, " 11 11 > 1 1");
      check_Brackets ("%typemap(in) int { f(); }",  9, " 9 9 > 12 12");     -- After a directive.

      declare
         Text : constant String := "xxa(b)";
      begin
         assert (Image (Brackets_at (Text (3 .. 6), 4)) = " 4 4 > 6 6",   "the brackets of a slice are wrong ... failed !");
         assert (Image (Brackets_at (Text (3 .. 6), 3)) = " 0 0 > 0 0",   "a bracket is ahead of a slice ... failed !");     -- With nothing ahead of it.
         assert (Image (Brackets_at (Text (3 .. 4), 5)) = " 4 4 > 0 0",   "the brackets at the end of a slice are wrong ... failed !");
      end;

      check_Brackets ("", 1, " 0 0 > 0 0");

      declare
         function Images (the_Brackets : in Bracket_Vector) return String
         is
            Result : ada.Strings.unbounded.unbounded_String;
         begin
            for Each of the_Brackets
            loop
               ada.Strings.unbounded.append (Result, Image (Each) & "|");
            end loop;

            return ada.Strings.unbounded.to_String (Result);
         end Images;

         Text : constant String := "f (x) [ %{ { %} }";
         Ada  : constant String := "f (')', ""("") -- (";
         Many : constant String := [1 .. 500 => '('] & [1 .. 500 => ')'];
      begin
         assert (Images (Brackets_of (Text, Spans_of (Text))) = " 3 3 > 5 5| 5 5 > 3 3| 7 7 > 0 0| 9 10 > 14 15| 12 12 > 0 0| 14 15 > 9 10| 17 17 > 0 0|",     -- Each, in order.
                 "the brackets are '" & Images (Brackets_of (Text, Spans_of (Text))) & "' ... failed !");

         assert (Image (Brackets_at (Brackets_of (Ada, Ada_Spans_of (Ada)),  3)) = " 3 3 > 12 12",   "the brackets of Ada are wrong ... failed !");     -- By the spans
         assert (Image (Brackets_at (Brackets_of (Ada, Ada_Spans_of (Ada)), 17)) = " 0 0 > 0 0",     "a bracket in a comment of Ada is one ... failed !");    -- given.

         assert (Images (Brackets_of ("%}", [Span'(Directive, 1, 2)])) = " 1 2 > 0 0|",     -- A '%}' with no '%{', which Spans_of does not give,
                 "a '%}' alone is '" & Images (Brackets_of ("%}", [Span'(Directive, 1, 2)])) & "' ... failed !");
         assert (Images (Brackets_of ("%{%}%}", [Span'(Directive, 1, 2), (Directive, 3, 4), (Directive, 5, 6)])) = " 1 2 > 3 4| 3 4 > 1 2| 5 6 > 0 0|",     -- nor after one is closed.
                 "a second '%}' is '" & Images (Brackets_of ("%{%}%}", [Span'(Directive, 1, 2), (Directive, 3, 4), (Directive, 5, 6)])) & "' ... failed !");

         check_Brackets (Many,    1, " 1 1 > 1000 1000");     -- Among many.
         check_Brackets (Many,  250, " 250 250 > 751 751");
         check_Brackets (Many,  751, " 751 751 > 250 250");
         check_Brackets (Many, 1000, " 1000 1000 > 1 1");
         check_Brackets (Many, 1001, " 1000 1000 > 1 1");
      end;
   end Brackets_Test;



   procedure Outline_Test
   is
      function Image (the_Headings : in heading_Vectors.Vector) return String
      is
         Result : unbounded_String;
      begin
         for Each of the_Headings
         loop
            append (Result, ada.Strings.fixed.Trim (Each.Line'Image, ada.Strings.Left) & ":"
                          & ada.Strings.fixed.Trim (Each.Column'Image, ada.Strings.Left) & " " & Each.Text & "|");
         end loop;

         return to_String (Result);
      end Image;


      procedure check_Outline (Text : in String;   Expected : in String)
      is
         Found : constant String := Image (Outline_of (ada.Strings.fixed.Translate (Text, ada.Strings.maps.to_Mapping ("|", [1 => LF]))));
      begin
         assert (Found = Expected,   "the outline of '" & Text & "' is '" & Found & "', not '" & Expected & "' ... failed !");
      end check_Outline;

   begin
      check_Outline ("%module m|%include ""a.h""  // The header.|  %ignore f;   |",
                     "1:1 %module m|2:1 %include ""a.h""|3:3 %ignore f;|");                  -- Each, less a comment and blanks after.
      check_Outline ("// %ignore x;|/*|%ignore y;|*/|%ignore z;",
                     "5:1 %ignore z;|");                                                    -- None in a comment.
      check_Outline ("%{||  #include ""a.h""|  int x;|%}|%ignore f;",
                     "1:1 %{ #include ""a.h""|6:1 %ignore f;|");                             -- A block, by its first line of code, not by
      check_Outline ("%inline %{|int h (void);|%}",                                         -- its lines, nor by its end.
                     "1:1 %inline %{ int h (void);|");
      check_Outline ("%{ /* The headers. */|#include ""a.h""|%}",
                     "1:1 %{ #include ""a.h""|");                                            -- Past a comment after its '%{',
      check_Outline ("%{ #include ""a.h"" %}",
                     "1:1 %{ #include ""a.h"" %}|");                                         -- or on its line.
      check_Outline ("%{ int x;|int y;|%}",
                     "1:1 %{ int x;|");                                                     -- Not where the code begins on it.
      check_Outline ("%{|%}|%{|int x;|%}",
                     "1:1 %{|3:1 %{ int x;|");                                              -- One with no code, ahead of another.
      check_Outline ("%{ %} %{|int x;|%}",
                     "1:1 %{ %} %{ int x;|");                                               -- The code of the last on the line.
      check_Outline ("%{||",
                     "1:1 %{|");                                                            -- One not closed,
      check_Outline ("%{|int x;",
                     "1:1 %{ int x;|");
      check_Outline ("#define X 1|#ifdef X",
                     "1:1 #define X 1|2:1 #ifdef X|");                                      -- The preprocessor.
      check_Outline ("%rename (g) f;  %ignore h;",
                     "1:1 %rename (g) f;  %ignore h;|");                                     -- Once for a line,
      check_Outline ("f (); %ignore h;",
                     "");                                                                   -- which begins with one.
      check_Outline ([1 => HT] & "%ignore f;" & ada.Characters.latin_1.CR & "|%ignore g;",
                     "1:2 %ignore f;|2:1 %ignore g;|");                                     -- After a tab, less the end of a line of DOS.
      check_Outline ("", "");

      declare
         Text : constant String := "xx%ignore f;" & LF & "%ignore g;";
      begin
         assert (Image (Outline_of (Text (3 .. Text'Last))) = "1:1 %ignore f;|2:1 %ignore g;|",     -- Of a slice.
                 "the outline of a slice is '" & Image (Outline_of (Text (3 .. Text'Last))) & "' ... failed !");
      end;
   end Outline_Test;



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
      Framework.add_test_Routine (T, Brackets_Test    'Access, "Brackets Test");
      Framework.add_test_Routine (T, Outline_Test     'Access, "Outline Test");
      Framework.add_test_Routine (T, Toggled_Test     'Access, "Toggled Test");
   end initialize;


end swig4ada_GUI_Tests.Syntax;
