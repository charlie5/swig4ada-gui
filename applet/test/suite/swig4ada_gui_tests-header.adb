with
     swig4ada_GUI.Header,
     swig4ada_GUI.text_File,

     ada.Characters.latin_1,
     ada.Directories,
     ada.Strings.fixed,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Header
is
   use
        Ahven,
        swig4ada_GUI.Header,

        ada.Characters.latin_1,
        ada.Strings.unbounded;


   Nothing : constant Known_Macros := (others => <>);     -- Which answers no operator, for is_Likely and is_Unseen.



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



   function Image (Odd : in Definition_Map;   Between : in String := " ") return String
   --
   -- Each odd name, or group, with the macros which hide it between brackets, where any does.
   --
   is
      Result : unbounded_String;
   begin
      for Each in Odd.Iterate
      loop
         append (Result,   Definition_Maps.Key (Each)
                         & (if Odd (Each) = "" then "" else "[" & Odd (Each) & "]")
                         & Between);
      end loop;

      return to_String (Result);
   end Image;



   function Image (Tests : in line_Name_Map) return String
   --
   -- The names of each line, after its number.
   --
   is
      Result : unbounded_String;
   begin
      for Each in Tests.Iterate
      loop
         append (Result, line_Name_Maps.Key (Each)'Image & ": " & Image (Tests (Each)) & "|");
      end loop;

      return to_String (Result);
   end Image;



   function Image (Includes : in Include_Vector) return String
   --
   -- Each is as <foo.h> or "foo.h", or the macro of a computed one, with a '?' when it is
   -- doubtful, and the macro which it needs, and a '+' when it is late.
   --
   is
      Result : unbounded_String;
   begin
      for Each of Includes
      loop
         append (Result,   (if    Each.Macro /= "" then Each.Macro
                            elsif Each.is_Quoted   then '"' & Each.Name & '"'
                            else                        '<' & Each.Name & '>')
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
                               & "#include MACRO"            & LF     -- A computed include, whose header Draft finds,
                               & "#include 12"               & LF     -- but not a number,
                               & "#include A B"              & LF     -- nor words.
                               & "#endif").Includes),
             "<stdio.h> ""a b.h"" ""c.h"" MACRO ");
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
                               & "#ifdef __cplusplus"  & LF & "#include ""h.h""" & LF     -- For C++ alone, by its condition (value_Condition).
                               & "#endif"              & LF
                               & "#if !defined (__CYGWIN__) && defined (_WIN32)" & LF & "#include ""i.h""" & LF     -- As php's TSRM.h, whose
                               & "#else"               & LF & "#include ""j.h""" & LF                               -- condition begins with a
                               & "#endif"              & LF                                                         -- '!', but turns on _WIN32,
                               & "#if !defined (N) && !WORKAROUND (M, < 1800)"   & LF & "#include ""k.h""" & LF     -- but not one which calls
                               & "#endif"              & LF                                                         -- a macro, as boost's,
                               & "#if !defined (P) && defined (CFG_GCC)"         & LF & "#include ""l.h""" & LF     -- nor one which tests a
                               & "#else"               & LF & "#include ""m.h""" & LF                               -- macro which may be the
                               & "#endif"              & LF).Includes),                                             -- library's.
             """a.h""?A ""b.h"" ""c.h"" ""d.h""? ""e.h""? ""f.h"" ""g.h""?A ""h.h""? ""i.h""? ""j.h"" ""k.h"" ""l.h"" ""m.h""? ");

      -- None within a part which no reader sees, as the header has defined its macro by then,
      -- outside any part, as boost geometry's promote_integral.hpp does that of its include of
      -- multiprecision's cpp_int.hpp within '#if !defined (BOOST_GEOMETRY_NO_MULTIPRECISION_INTEGER)'.
      --
      check (Image (to_Header (  "#define NO_MP"         & LF
                               & "#if !defined (NO_MP)"  & LF & "#include ""a.h""" & LF     -- Not seen,
                               & "#  ifdef B"            & LF & "#include ""b.h""" & LF     -- nor within it,
                               & "#  endif"              & LF
                               & "#else"                 & LF & "#include ""c.h""" & LF
                               & "#endif"                & LF
                               & "#ifndef NO_MP"         & LF & "#include ""d.h""" & LF
                               & "#endif"                & LF
                               & "#ifdef NO_MP"          & LF & "#include ""e.h""" & LF
                               & "#else"                 & LF & "#include ""f.h""" & LF     -- nor the '#else' of an '#ifdef'.
                               & "#endif"                & LF
                               & "#ifndef G"             & LF & "#define G"        & LF
                               & "#include ""g.h"""      & LF                               -- Not where it is defined within the part,
                               & "#endif"                & LF
                               & "#ifndef H"             & LF & "#define K"        & LF     -- nor within one which may be hidden,
                               & "#endif"                & LF
                               & "#ifndef K"             & LF & "#include ""k.h""" & LF
                               & "#endif"                & LF
                               & "#undef NO_MP"          & LF
                               & "#ifndef NO_MP"         & LF & "#include ""m.h""" & LF     -- nor once it is undefined.
                               & "#endif"                & LF).Includes),
             """c.h"" ""e.h"" ""g.h"" ""k.h"" ""m.h"" ");     -- Its '#else' is sure, as of a macro which the header defines.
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

      declare
         the_Header : constant Item := to_Header (  "#if defined (A) || \"              & LF                                     -- Any of several, over more
                                                  & "    defined B /* or */ || \"       & LF                                     -- than a line, as in mbedtls's
                                                  & "    defined(C)"                    & LF & "#include ""a.h"""       & LF     -- build_info.h,
                                                  & "#else"                             & LF & "#include ""b.h"""       & LF     -- whose '#else' each hides,
                                                  & "#endif"                            & LF
                                                  & "#define B"                         & LF
                                                  & "#if defined (A) || defined (B)"    & LF & "#include ""c.h"""       & LF     -- and of which one is defined,
                                                  & "#endif"                            & LF
                                                  & "#if defined (A) || B"              & LF & "#include ""d.h"""       & LF     -- but not where one is but a
                                                  & "#endif"                            & LF                                     -- value,
                                                  & "#if defined (A) || defined (E) && defined (F)"                              -- nor where one is more than
                                                  & LF & "#include ""e.h"""     & LF                                             -- whether a macro is defined.
                                                  & "#endif");
      begin
         check (Image (the_Header.Includes),   """a.h""?A B C ""b.h"" ""c.h"" ""d.h""? ""e.h""? ");

         assert (hides ("A", the_Header.Includes (2)) and then hides ("C", the_Header.Includes (2)),   "each should hide the '#else' ... failed !");
         assert (Name_Sets."=" (needed_Names (the_Header.Includes (1)), ["A", "B", "C"]),                "any of three should be needed ... failed !");
         assert (the_Header.tested_Names.contains ("C") and then not the_Header.Names.contains ("C"),  "C should be tested, not of the code ... failed !");
      end;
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
      check (Image (the_Header.Macros),        "CPP FOUR G_H MSC ONE THREE TWO ");     -- In any part, as that for C++ alone too,
      check (Image (the_Header.sure_Macros),   "G_H ONE THREE ");

      check (Image (to_Header (  "#if defined (__cplusplus)" & LF                                          -- and those within a part
                               & "#ifndef Q_INLINE"          & LF & "#define Q_INLINE inline" & LF         -- within it, as Qt's qglobal.h
                               & "#endif"                    & LF & "#define Q_FAST"          & LF         -- has them.
                               & "#endif").Macros),
             "Q_FAST Q_INLINE ");

      check (Image (to_Header (  "#ifdef __cplusplus"   & LF & "#define SCOPE extern ""C"""   & LF     -- One which a part for C++ alone and one for C
                               & "#else"                & LF & "#define SCOPE extern"         & LF     -- define, as tcl.h's EXTERN,
                               & "#endif"               & LF
                               & "#ifdef __cplusplus"   & LF & "#define HALF"                 & LF     -- but not one which the first alone does,
                               & "#else"                & LF & "#endif"                       & LF
                               & "#ifdef Z"             & LF                                          -- nor within a doubtful part.
                               & "#ifdef __cplusplus"   & LF & "#define IN_Z extern ""C"""    & LF
                               & "#else"                & LF & "#define IN_Z extern"          & LF & "#endif" & LF
                               & "#endif").sure_Macros),
             "SCOPE ");

      check (Image (to_Header (  "#define A"   & LF & "#define B"   & LF & "#define C" & LF
                               & "#undef A"    & LF                                           -- That which is undefined is not sure,
                               & "#ifdef X"    & LF & "#undef B"    & LF & "#endif"   & LF   -- unless that is on some condition.
                               & "#undef D").sure_Macros),
             "B C ");

      check (Image (to_Header (  "#define A"   & LF & "#define B"   & LF
                               & "#undef A"    & LF                                           -- Those so defined, though undefined after,
                               & "#ifdef X"    & LF & "#define C"   & LF & "#endif").outright_Macros),     -- but not on a condition.
             "A B ");

      check (Image (to_Header (  "#define A"   & LF & "#define B"   & LF
                               & "#undef A"    & LF
                               & "#ifdef X"    & LF & "#undef B"    & LF & "#endif"   & LF   -- Any which is undefined, on a condition too,
                               & "#undef D").undone_Macros),                                  -- or not defined there.
             "A B D ");

      declare
         Item : constant swig4ada_GUI.Header.Item := to_Header (  "#define EXT extern STORAGE"   & LF     -- A macro whose body names another's,
                                                                & "#ifdef BUILD_IT"             & LF
                                                                & "#undef STORAGE"              & LF     -- which it does not undefine where swig4ada
                                                                & "#define STORAGE EXPORT"      & LF     -- sees it,
                                                                & "#endif"                      & LF
                                                                & "EXT int f (void);"           & LF     -- and uses, as tk.h does tcl.h's TCL_STORAGE_CLASS,
                                                                & "int g (DIRECT);"             & LF     -- or one used itself,
                                                                & "#undef STORAGE"              & LF     -- ahead of its own definition;
                                                                & "#define STORAGE IMPORT"      & LF
                                                                & "#undef DIRECT"               & LF
                                                                & "#define OWN 1"               & LF     -- not one which it defined first,
                                                                & "int h (OWN);"                & LF
                                                                & "#undef OWN"                  & LF
                                                                & "#undef AFTER"                & LF     -- nor one which it uses only after,
                                                                & "int k (AFTER);"              & LF
                                                                & "#undef UNUSED"               & LF     -- nor one which it does not use,
                                                                & "int m (TESTED);"             & LF
                                                                & "#ifdef TESTED"               & LF     -- nor one which it tests, as an X-macro,
                                                                & "#endif"                      & LF
                                                                & "#undef TESTED"               & LF
                                                                & "#ifdef Z"                    & LF
                                                                & "#undef EXT"                  & LF     -- nor where swig4ada may not see the '#undef'.
                                                                & "#endif"                      & LF
                                                                & "#define AFTER 2");
      begin
         check (Image (Item.borrowed_Names),   "DIRECT STORAGE ");
      end;

      declare
         Item : constant swig4ada_GUI.Header.Item := to_Header (  "#define A(x) x"               & LF & "#define B (x)"     & LF     -- Not one whose body
                                                                & "#ifdef X"                     & LF                                -- but begins with a '('.
                                                                & "#define C(y) C (y, 0)"        & LF & "#endif"            & LF
                                                                & "#define D(s) puts (""D (s)"")" & LF & "#define E"         & LF
                                                                & "#ifndef DEBUG"                & LF & "#define F(x)   "   & LF     -- As tcl.h's Tcl_DumpActiveMemory.
                                                                & "#endif");
      begin
         check (Image (Item.function_Macros),   "A C D F ");     -- Those with parameters, in any part,
         check (Image (Item.calling_Macros),    "C F ");         -- and those which call the function of their name, but in a string,
      end;                                                      -- or are nothing.

      declare
         function Image (Names : in Name_Set) return String
         is
            Result : unbounded_String;
         begin
            for Each of Names
            loop
               append (Result, Each & " ");
            end loop;

            return to_String (Result);
         end Image;

         Hidden : constant Item := to_Header (  "#ifndef G"                      & LF & "#define G"   & LF & "#endif"   & LF     -- Its own guard does not hide it,
                                              & "#if !defined (A)"               & LF & "#define B"   & LF & "#endif"   & LF     -- but A hides B, as in mbedtls's ctr_drbg.h,
                                              & "#define C"                      & LF
                                              & "#ifndef D"                      & LF & "#define C"   & LF                       -- though not C, defined ahead with none,
                                              &                                         "#define E"   & LF & "#endif"   & LF
                                              & "#define E"                      & LF                                            -- nor E, defined after with none.
                                              & "#ifdef X"                       & LF & "#else"       & LF                       -- X hides Y,
                                              &                                         "#define Y"   & LF & "#endif"   & LF
                                              & "#ifndef Z"                      & LF & "#define W"   & LF & "#endif"   & LF     -- and W is undefined.
                                              & "#undef W"                       & LF
                                              & "#if defined (B)"                & LF & "#include ""b.h"""   & LF & "#endif" & LF     -- That which B makes
                                              & "#if defined (C)"                & LF & "#include ""c.h"""   & LF & "#endif" & LF     -- likely, A hides, but
                                              & "#if defined (B) || defined (C)" & LF & "#include ""bc.h"""  & LF & "#endif" & LF     -- not where another
                                              & "#if defined (B) || defined (Q)" & LF & "#include ""bq.h"""  & LF & "#endif" & LF     -- does so with none.
                                              & "#if !defined (A) && K"          & LF & "#define V"   & LF & "#endif");                -- V is not plain.
      begin
         check (Image (Hidden.sure_Macros),   "B C E G V Y ");

         check (Image (hiding_Names (Hidden, "G")),   "");
         check (Image (hiding_Names (Hidden, "B")),   "A ");
         check (Image (hiding_Names (Hidden, "C")),   "");
         check (Image (hiding_Names (Hidden, "E")),   "");
         check (Image (hiding_Names (Hidden, "Y")),   "X ");
         check (Image (hiding_Names (Hidden, "W")),   "");
         check (Image (hiding_Names (Hidden, "V")),   "");

         assert (    is_Plain (Hidden, "B")
                 and is_Plain (Hidden, "C")
                 and is_Plain (Hidden, "Y")
                 and not is_Plain (Hidden, "V"),   "only V should not be plain ... failed !");

         check (Image (Hidden.Includes),   """b.h"" ""c.h"" ""bc.h"" ""bq.h"" ");

         check (Image (hiding_Names (Hidden.Includes (1))),   "A ");
         check (Image (hiding_Names (Hidden.Includes (2))),   "");
         check (Image (hiding_Names (Hidden.Includes (3))),   "");
         check (Image (hiding_Names (Hidden.Includes (4))),   "A ");
      end;

      declare
         Handing : constant Item := to_Header (  "#ifndef H"          & LF & "#define H"      & LF     -- Those defined ahead of an include,
                                               & "#define A 1"        & LF & "#define B(x) x" & LF     -- each to the first after its latest
                                               & "#include ""x.h"""   & LF & "#define C 3"    & LF     -- definition, but one undefined after,
                                               & "#undef A"           & LF & "#ifdef Z"       & LF     -- or defined after the last, and the
                                               & "#define C 30"       & LF & "#endif"         & LF     -- guard, or a default within '#ifndef'
                                               & "#ifndef E"          & LF & "#define E 5"    & LF     -- of itself.
                                               & "#endif"             & LF & "#include ""y.h""" & LF
                                               & "#define D 4"        & LF & "#endif");
      begin
         assert (    natural (Handing.handed_Macros.length) = 2
                 and Handing.handed_Macros ("B") = 1
                 and Handing.handed_Macros ("C") = 2,   "B and C should be handed to the includes 1 and 2 ... failed !");
      end;
   end sure_Macros_Test;



   procedure value_Conditions_Test
   --
   -- The conditions of the doubtful parts which an include is within, where they turn on more
   -- than whether a macro is defined, with those of the parts ahead of an '#elif' negated;
   -- whether swig4ada is sure to take it for true, by the values of the macros which are
   -- defined, as boost's auto_rec.hpp includes limits/auto_rec_256.hpp within '#if
   -- BOOST_PP_LIMIT_MAG == 256', which its config/limits.hpp defines as 256; and the values of
   -- those which the header defines surely, by their latest definitions outside any doubtful
   -- part.
   --
   is
      the_Header : constant Item := to_Header (  "#if LIMIT == 256"     & LF & "#include ""a_256.h"""   & LF
                                               & "#elif LIMIT == 512"   & LF & "#include ""a_512.h"""   & LF
                                               & "#endif"               & LF
                                               & "#ifdef A"             & LF & "#include ""b.h"""       & LF     -- Not of a macro's definition alone,
                                               & "#endif"               & LF
                                               & "#if X > 1"            & LF
                                               & "#if Y > 1"            & LF & "#include ""c.h"""       & LF     -- but within two doubtful parts, both,
                                               & "#endif"               & LF
                                               & "#endif"               & LF
                                               & "#ifndef G"            & LF
                                               & "#if FOO"              & LF & "#include ""d.h"""       & LF     -- but within a likely one too.
                                               & "#endif"               & LF
                                               & "#endif");
      Values : Definition_Map;
      Mag    : Definition_Map;
      Sure   : constant Item := to_Header (  "#define A 1"     & LF
                                           & "#define F(x) x"  & LF                                            -- Not one with parameters,
                                           & "#ifdef X"        & LF & "#define B 2"   & LF & "#endif" & LF     -- nor one defined where it may not be,
                                           & "#define C 3"     & LF
                                           & "#ifdef Y"        & LF & "#define C 4"   & LF & "#endif" & LF     -- which does not count again so,
                                           & "#define D 5"     & LF & "#undef D"      & LF                     -- nor one undefined,
                                           & "#define E 6"     & LF & "#define E 7");                          -- and of one defined again, the latest.
   begin
      check (to_String (the_Header.Includes (1).value_Condition),   "(LIMIT == 256)");
      check (to_String (the_Header.Includes (2).value_Condition),   "!((LIMIT == 256)) && (LIMIT == 512)");
      check (to_String (the_Header.Includes (3).value_Condition),   "");
      check (to_String (the_Header.Includes (4).value_Condition),   "(X > 1) && (Y > 1)");
      check (to_String (the_Header.Includes (5).value_Condition),   "(FOO)");

      Values.include ("LIMIT", "LIMIT MAG");     -- With the macros which their bodies name.
      Values.include ("MAG",   "MAG 256");
      Mag   .include ("MAG",   "MAG 256");

      assert (    is_Likely (the_Header.Includes (1), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "LIMIT == 256 should be likely ... failed !");
      assert (not is_Likely (the_Header.Includes (2), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "LIMIT == 512 should not be likely ... failed !");
      assert (not is_Likely (the_Header.Includes (3), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "an '#ifdef' should not be likely by value ... failed !");
      assert (not is_Likely (the_Header.Includes (1), Mag,    is_CPP => True, Asking => Nothing, Includer => ""),   "LIMIT may be anything ... failed !");

      Values.include ("X", "X 2");
      Values.include ("Y", "Y 2");

      assert (    is_Likely (the_Header.Includes (4), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "X > 1 && Y > 1 should be likely ... failed !");

      assert (Natural (Sure.sure_Values.Length) = 3,   "three should have sure values ... failed !");
      check (Sure.sure_Values ("A"),   "A 1");
      check (Sure.sure_Values ("C"),   "C 3");
      check (Sure.sure_Values ("E"),   "E 7");
   end value_Conditions_Test;



   procedure given_Macros_Test
   --
   -- The macros which the header has defined ahead of each include, in the parts which it is
   -- within, and those whose definition hides it.
   --
   is
      function Image (the_Header : in Item) return String
      --
      -- Each include is as its name, the definitions of the macros given to it, of those which
      -- the header defines, and of a name of none, which none should be, and, after a '/', its
      -- hiding macros.
      --
      is
         Names  : Name_Set := the_Header.Macros;
         Result : unbounded_String;
      begin
         Names.include ("");

         for Number in the_Header.Includes.first_Index .. the_Header.Includes.last_Index
         loop
            append (Result, the_Header.Includes (Number).Name & ":");

            for Definition of given_Macros (the_Header, Number, Names)
            loop
               append (Result, " " & Definition & ",");
            end loop;

            append (Result, " /" & the_Header.Includes (Number).hiding_Macros & "|");
         end loop;

         return to_String (Result);
      end Image;

   begin
      check (Image (to_Header (  "#ifndef G_H"          & LF & "#define G_H"            & LF
                               & "#define KEPT 1"       & LF
                               & "#  define F(x)  x"    & LF                                                          -- With its parameters, as it is.
                               & "#define (x)"          & LF                                                          -- A define with no name defines none.
                               & "#define GONE"         & LF & "#undef GONE"            & LF                         -- Not one which it has undefined,
                               & "#ifdef X"             & LF & "#define IN_X"           & LF & "#endif"   & LF      -- nor one of a part which has ended,
                               & "#if A"                & LF & "#define IN_A"           & LF                         -- or which an '#else' has.
                               & "#else"                & LF & "#define IN_ELSE"        & LF & "#include ""one.h""" & LF
                               & "#endif"               & LF & "#include ""two.h"""     & LF
                               & "#define LATER"        & LF
                               & "#ifndef H"            & LF & "#include ""three.h"""   & LF
                               & "#else"                & LF & "#include ""four.h"""    & LF & "#endif"   & LF
                               & "#ifdef I"             & LF & "#define IN_I"           & LF
                               & "#elif J"              & LF & "#include ""five.h"""    & LF & "#endif"   & LF      -- Which tests another.
                               & "#ifdef I"             & LF & "#else"                  & LF & "#include ""six.h""" & LF & "#endif" & LF
                               & "#ifdef Z"             & LF & "#undef LATER"           & LF & "#endif"   & LF      -- It may be undefined.
                               & "#if !defined (K)"     & LF & "#include ""seven.h"""   & LF & "#endif"   & LF
                               & "#ifdef __cplusplus"   & LF & "#define CPP"            & LF & "#endif"   & LF
                               & "#include ""eight.h"""     & LF
                               & "#endif")),
               "one.h: F(x)  x, G_H, IN_ELSE, KEPT 1, / G_H |two.h: F(x)  x, G_H, KEPT 1, / G_H |"
             & "three.h: F(x)  x, G_H, KEPT 1, LATER, / G_H H |four.h: F(x)  x, G_H, KEPT 1, LATER, / G_H |"
             & "five.h: F(x)  x, G_H, KEPT 1, LATER, / G_H |six.h: F(x)  x, G_H, KEPT 1, LATER, / G_H I |"
             & "seven.h: F(x)  x, G_H, KEPT 1, / G_H K |eight.h: F(x)  x, G_H, KEPT 1, / G_H |");

      check (Image (to_Header (  "#define ONE 1"        & LF & "#include ""a.h"""       & LF
                               & "#define ONE 2"        & LF & "#include ""b.h"""       & LF     -- As it is defined again,
                               & "#undef ONE"           & LF & "#include ""c.h"""       & LF
                               & "#define ONE 3"        & LF & "#include ""d.h""")),            -- and after it is undefined.
             "a.h: ONE 1, /|b.h: ONE 2, /|c.h: /|d.h: ONE 3, /|");

      check (Image (to_Header (  "#ifndef IN"           & LF & "#define IN"             & LF     -- Defined after it either way, as cogl.h has it,
                               & "#define ALSO"         & LF & "#endif"                 & LF     -- but not another of its part;
                               & "#ifdef ON_ELSE"       & LF & "#else"                  & LF     -- so too in the '#else' of '#ifdef',
                               & "#define ON_ELSE"      & LF & "#endif"                 & LF
                               & "#ifndef ELSED"        & LF & "#define ELSED"          & LF     -- but not in a part which an '#else'
                               & "#else"                & LF & "#endif"                 & LF     -- follows,
                               & "#ifdef SET"           & LF & "#define SET"            & LF     -- nor where it is defined already.
                               & "#endif"               & LF
                               & "#ifndef TWICE"        & LF & "#define TWICE 1"        & LF     -- The latest, as it may be defined again,
                               & "#undef TWICE"         & LF & "#define TWICE 2"        & LF
                               & "#endif"               & LF
                               & "#ifdef X"             & LF & "#ifndef NEST"           & LF     -- in the part around it.
                               & "#define NEST"         & LF & "#endif"                 & LF
                               & "#include ""a.h"""     & LF & "#endif"                 & LF
                               & "#include ""b.h""")),
             "a.h: IN, NEST, ON_ELSE, TWICE 2, /|b.h: IN, ON_ELSE, TWICE 2, /|");

      check (Image (to_Header (  "#if WORKAROUND (MSVC, <= 1600)" & LF & "#define HELPER() static int h;" & LF     -- In each part of an '#if' with an
                               & "#else"                          & LF & "#define HELPER()"               & LF     -- '#else', as the part which is taken
                               & "#endif"                         & LF                                             -- for seen defines it,
                               & "#ifndef W"                      & LF & "#define FIRST 1"                & LF     -- which may be the first,
                               & "#elif V"                        & LF & "#define FIRST 2"                & LF
                               & "#else"                          & LF & "#define FIRST 3"                & LF & "#endif" & LF
                               & "#ifdef X"                       & LF & "#define NOT_ALL"                & LF     -- but not where a part does not,
                               & "#elif Y"                        & LF & "#define ALL_BUT"                & LF
                               & "#else"                          & LF & "#define NOT_ALL"                & LF & "#define ALL_BUT" & LF & "#endif" & LF
                               & "#ifdef X"                       & LF & "#define GONE_AGAIN"             & LF     -- nor where one undefines it,
                               & "#else"                          & LF & "#define GONE_AGAIN"             & LF & "#undef GONE_AGAIN" & LF & "#endif" & LF
                               & "#ifdef X"                       & LF & "#define NO_ELSE"                & LF     -- nor without an '#else'.
                               & "#elif Y"                        & LF & "#define NO_ELSE"                & LF & "#endif" & LF
                               & "#include ""a.h""")),
             "a.h: FIRST 1, HELPER(), /|");

      check (Image (to_Header (  "#ifdef __cplusplus"         & LF & "#define SCOPE extern ""C"""  & LF     -- So too of a part for C++ alone and one for C,
                               & "#else"                      & LF & "#define SCOPE extern"        & LF     -- as the one for C defines it,
                               & "#endif"                     & LF
                               & "#ifndef __cplusplus"        & LF & "#define BEGIN"               & LF     -- in either order,
                               & "#else"                      & LF & "#define BEGIN extern ""C"" {" & LF & "#endif" & LF
                               & "#ifndef NESTED"             & LF & "#ifdef __cplusplus"          & LF     -- and within an '#ifndef' of itself, as itclInt.h's
                               & "#define NESTED extern ""C""" & LF & "#else"                      & LF     -- MODULE_SCOPE;
                               & "#define NESTED extern"      & LF & "#endif"                      & LF & "#endif" & LF
                               & "#ifdef __cplusplus"         & LF & "#define HALF"                & LF     -- but not one of the first alone,
                               & "#else"                      & LF & "#endif"                      & LF
                               & "#if __cplusplus >= 201402L" & LF & "#define MIXED 1"             & LF     -- nor where an '#elif' follows it,
                               & "#elif defined (_MSC_VER)"   & LF & "#define MIXED 2"             & LF     -- which is for C but in name.
                               & "#else"                      & LF & "#define MIXED 3"             & LF & "#endif" & LF
                               & "#include ""a.h""")),
             "a.h: BEGIN, NESTED extern, SCOPE extern, /|");

      declare
         the_Header : constant Item := to_Header (  "#define ONE 1"     & LF
                                                  & "#ifndef XG_H"      & LF & "#include ""a.h""" & LF & "#endif");
      begin
         assert (given_Macros (the_Header, 1, Names => ["TWO", "THREE"]).is_Empty,     -- Only those of the Names.
                 "given_Macros gives a macro which is not of the Names ... failed !");

         assert (        hides ("XG_H", the_Header.Includes (1))
                 and not hides ("G_H",  the_Header.Includes (1)),                       -- A whole name.
                 "hides ... failed !");
      end;
   end given_Macros_Test;



   procedure deciding_Names_Test
   --
   -- Those of the conditions of parts which have more than includes.
   --
   is
   begin
      check (Image (to_Header (  "#ifndef D_H"          & LF & "#define D_H"            & LF                         -- Of a define,
                               & "#ifndef INC_ONLY"     & LF & "#include ""x.h"""       & LF & "#endif"   & LF      -- not but an include,
                               & "#ifdef OUTER"         & LF & "#ifdef INNER"           & LF & "int f (void);" & LF  -- of each part around,
                               &                               "#endif"                 & LF & "#endif"   & LF
                               & "#if A"                & LF & "#include ""y.h"""       & LF                         -- of an '#elif' and the '#if' before,
                               & "#elif B"              & LF & "#error ""no"""          & LF & "#endif"   & LF
                               & "#if C"                & LF & "int g (void);"          & LF                         -- but not of an '#elif' after,
                               & "#elif E"              & LF & "#include ""z.h"""       & LF & "#endif"   & LF
                               & "#if F"                & LF & "int h (void);"          & LF                         -- unless it has more,
                               & "#elif G"              & LF & "int i (void);"          & LF & "#endif"   & LF
                               & "#ifdef DEF_ONLY"      & LF & "#define X 1"            & LF & "#endif"   & LF      -- of but a define,
                               & "#ifdef __cplusplus"   & LF & "extern ""C"" {"         & LF & "#endif"   & LF      -- of code which is not read,
                               & "#  "                  & LF                                                          -- nor a directive of nothing.
                               & "#if NOTHING"          & LF & "#  "                    & LF & "#endif"   & LF
                               & "#endif").deciding_Names),
             "A B C DEF_ONLY D_H F G INNER OUTER __cplusplus ");
   end deciding_Names_Test;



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



   procedure in_Declaration_Test
   --
   -- An include within the braces of a declaration is a part of it, but not one within those
   -- of 'extern "C"' or a namespace. Those of the body of a '#define' do not count, and each
   -- part of an '#if' begins with the braces which it began with.
   --
   is
      the_Header : constant Item := to_Header (  "}"                                       & LF                                          -- A brace which closes none is passed over.
                                               & "#include ""top.h"""                      & LF
                                               & "extern ""C"" {"                          & LF & "#include ""c.h"""     & LF & "}" & LF
                                               & "namespace a { inline namespace b {"      & LF & "#include ""ns.h"""    & LF & "} }" & LF
                                               & "namespace n {"                           & LF & "struct T {"           & LF & "#include ""t.inc""" & LF & "}; }" & LF
                                               & "namespace fs = std::filesystem;"         & LF
                                               & "enum E {"                                & LF & "#include ""e.inc"""   & LF & "  LAST };" & LF
                                               & "#if X"                                   & LF & "struct S : B {"
                                               & LF & "#else"                              & LF & "struct S {"           & LF & "#endif" & LF
                                               & "#include ""s.inc"""                      & LF & "};" & LF
                                               & "#define OPEN {"                          & LF
                                               & "#include ""after.h"""                    & LF
                                               & "class C { void f () { int a[] = {1, 2}; }" & LF & "#define END_C }"     & LF
                                               & "#include ""c.inc"""                      & LF & "};" & LF
                                               & "#if Y"                                   & LF & "struct U {"           & LF
                                               & "#elif Z"                                 & LF & "#include ""z.h"""     & LF            -- Each other begins as it did,
                                               & "#else"                                   & LF & "#endif"               & LF            -- and it ends by its first part.
                                               & "#include ""u.inc"""                      & LF & "};" & LF
                                               & "#include ""end.h""");
      Result : unbounded_String;
   begin
      for Each of the_Header.Includes
      loop
         append (Result, Each.Name & (if Each.in_Declaration then "{" else "") & " ");
      end loop;

      check (to_String (Result),   "top.h c.h ns.h t.inc{ e.inc{ s.inc{ after.h c.inc{ z.h u.inc{ end.h ");
   end in_Declaration_Test;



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
      check ("int C::*p;",                                                             True);
      check ("C::~C ();",                                                              True);
      check ("#include <vector>",                                                      True);
      check ("",                                                                       False);
      check ("struct foo { int class; };",                                             False);
      check ("#include <stdio.h>",                                                     False);
      check ("/* class Foo */ int f (void);",                                          False);
      check ("// class Foo \" & LF & " class Bar;",                                    False);
      check ("const char *s = ""class Foo;"";",                                        False);
      check ("#error don't include this, class Foo" & LF & "int f (void);",            False);
      check ("#ifdef __cplusplus" & LF & "extern ""C"" { class Foo;" & LF & "#endif",  False);
      check ("bool f (const char *p, uint8_t *&cim);",                                 True);      -- A reference to a pointer,
      check ("int f (int **&p);",                                                      True);
      check ("int f (int n) { return n * &g == 0; }",                                  False);     -- not a product of an address,
      check ("#define M(n) ((n) * &g)",                                                False);     -- nor in a macro.
      check ("#define CHECK(m) __asm__ volatile ("""" ::""r"" (m))",                   False);     -- Nor the operands of an 'asm',
      check ("void f (void) { __asm__ volatile (""mf"" ::: ""memory""); }",            False);     -- whose literals are passed over.
      check ("#define c_class class" & LF & "MODULE_SCOPE int f (void);",              False);     -- The end of a macro's body is not
   end CPP_Test;                                                                                    -- ahead of the code which follows it.



   procedure Names_Test
   is
      the_Header : constant Item := to_Header (  "#if INT_MAX > 1"                           & LF
                                               & "#define FOO_API"                           & LF
                                               & "#define FOO_SIZE BUFSIZ"                   & LF
                                               & "#define FOO_MAX(a, b, unused) ((a) > (b) ? FOO_A : b)" & LF
                                               & "#endif"                                    & LF
                                               & "FOO_API FILE *f (std::string s, ::std ::vector<int> v);");
   begin
      check (Image (the_Header.tested_Names),     "1 INT_MAX ");
      check (Image (the_Header.empty_Macros),     "FOO_API ");
      check (Image (the_Header.standard_Names),   "string vector ");

      assert (the_Header.Names.contains ("FILE"),         "'FILE' is used ... failed !");
      assert (the_Header.Names.contains ("BUFSIZ"),       "'BUFSIZ' is used ... failed !");
      assert (not the_Header.Names.contains ("INT_MAX"),  "'INT_MAX' is not in the code ... failed !");

      assert (    the_Header.Names.contains ("FOO_A"),         "'FOO_A' is used by a macro ... failed !");
      assert (not the_Header.Names.contains ("FOO_SIZE"),      "a macro is not used by its own definition ... failed !");
      assert (not the_Header.Names.contains ("FOO_MAX"),       "a macro of parameters is not used by its own definition ... failed !");
      assert (not the_Header.Names.contains ("unused"),        "a parameter is not used by its declaration ... failed !");

      check (Image (to_Header (  "#define REF(x) BODY x"   & LF       -- Those which are only in the bodies of macros,
                               & "#define LATER(x) CODE x" & LF       -- not one which the code has after,
                               & "CODE int c;"             & LF
                               & "AHEAD int a;"            & LF       -- nor before.
                               & "#define AGAIN(x) AHEAD x").body_Names),
             "BODY x ");

      check (Image (to_Header (  "#ifndef UNIT"                   & LF     -- Not those of a macro which the code expands,
                               & "#  define UNIT(T, B) DECL(T, B)" & LF     -- as clang's DeclNodes.inc, but its parameters,
                               & "#endif"                         & LF
                               & "#define INNER(x) DEEP x"        & LF     -- nor those of one which such a body names,
                               & "#define OUTER(x) INNER (x)"     & LF
                               & "#define IDLE(x) UNUSED x"       & LF     -- but those of one which it does not.
                               & "UNIT (Unit, Decl)"              & LF
                               & "OUTER (y)"                      & LF).body_Names),
             "B T UNUSED x ");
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



   procedure odd_Names_Test
   --
   -- The names where only a macro may be, as those which a library defines as attributes.
   --
   is
      Odd : constant String :=   "int a (void) G_GNUC_PURE;"                                  & LF     -- After the ')' of parameters, where the
                               & "int b (const char *k, ...) SENTINEL PRINTF (1, 2) LAST;"    & LF     -- declaration ends after it: the last of
                               & "int c (void) __attribute__ ((pure)) CONST_F;"               & LF     -- several, after an attribute, or 'const',
                               & "int w (void) const W_ATTR;"                                  & LF
                               & "void (*d) (int) CB_ATTR;"                                    & LF     -- or the ')' of a pointer to a function.
                               & "__BEGIN_DECLS"                                               & LF     -- Ahead of a keyword which begins a declaration,
                               & "struct sgrp { char *n; };"                                   & LF
                               & "H5_DLLVAR bool e;"                                           & LF
                               & "GPR_INLINE inline uint8_t low (uint8_t x);"                  & LF     -- or of a specifier, where a type and a name follow,
                               & "NS_API static ns::T g (void);"                               & LF
                               & "S_API static int s (void);"                                  & LF
                               & "UPB_INLINE size_t f (void);"                                 & LF     -- Of three names in a row, or two ahead
                               & "CURL_EXTERN CURL *g (void);"                                 & LF     -- of a '*', or after a type or a '*', a
                               & "UPB_API const upb_Def *g2 (void);"                           & LF     -- (a 'const' between them passed over)
                               & "int ZEXPORT h (void);"                                       & LF     -- group, of which one is,
                               & "char * G_X i (void);"                                        & LF
                               & "void j (string_view s S_ATTR, T& arg A_ATTR);"               & LF
                               & "GLIBMM_API std::string k (void);"                            & LF     -- whose type may have scopes,
                               & "EXPORT ns::T const *l (void);"                               & LF
                               & "class H5CPP_DLL D : public B { };"                           & LF     -- and between 'class' and its name,
                               & "struct DEPRECATED (""x"") TC { int y; };"                     & LF     -- or a '(' after it.
                               & "#ifdef A"                                                    & LF     -- Where the parts of an '#if' open more
                               & "int s (int a,"                                               & LF     -- than they close, from the next
                               & "#else"                                                       & LF     -- declaration on.
                               & "int s (long a,"                                              & LF
                               & "#endif"                                                      & LF
                               & "int b);"                                                     & LF
                               & "int t (void) T_ATTR;";

      Plain : constant String :=   "struct S s;"                                               & LF     -- None in a declaration of C,
                                 & "unsigned long n;"                                          & LF
                                 & "const T *p;"                                               & LF
                                 & "typedef void (*fn) (int);"                                 & LF
                                 & "static const int v = (int) W;"                             & LF     -- nor after a cast in a value,
                                 & "int m (int a) { if (a) b = 1; return c; }"                 & LF     -- nor in the body of a function,
                                 & "int m2 (void) { CHECK (x) done; }"                         & LF
                                 & "M (x) Type f2 ();"                                         & LF     -- nor after a macro without a ';',
                                 & "class P { OBJECT (P, base) P () : base () { } };"          & LF
                                 & "class Q { ASSERT (X, YOU MADE A MISTAKE) };"                & LF     -- nor in a macro's arguments,
                                 & "M (sqrt, the root) M (exp, the exponential)"               & LF
                                 & "typedef M (x, y) R;"                                       & LF     -- nor after 'typedef', nor in the body
                                 & "bool operator== (const S& o) const { return a.f (o) && d_ == o.d_; }"   & LF     -- of an operator,
                                 & "T operator() (int i) { return g (i) && h_ == i; }"         & LF
                                 & "iterator constexpr operator- (int d) const noexcept;"      & LF     -- nor ahead of a specifier, where but
                                 & "Container constexpr Map::begin ();"                        & LF     -- a name follows it,
                                 & "struct B { uint8_t flags : 3; Foo bar { 1 }; };"            & LF     -- nor ahead of a ':' or '{' but after a tag,
                                 & "struct S2 typedef T2;"                                     & LF     -- nor ahead of a keyword after a type.
                                 & "ns::T3 extern t3;"                                         & LF
                                 & "std::size_t Foo::count;"                                   & LF     -- nor of the scopes of a definition.
                                 & "Foo::Bar Foo::baz (int);"                                  & LF
                                 & "int u (int a) const noexcept { if (a) x = 1; return y; }"  & LF
                                 & "static T const *tc;"                                       & LF
                                 & "T const *tc2;"                                             & LF
                                 & "#define X(a) a b c"                                        & LF     -- nor of a macro,
                                 & "class E final : public F { int o () const { if (p) q (); return 0; } };" & LF
                                 & "enum G : unsigned int { H };"                              & LF
                                 & "extern ""C"" { int r (void); }";

      Hidden : constant String :=   "#ifndef H_H"                         & LF     -- Each with the macros which hide it where it is,
                                  & "#define H_H"                         & LF
                                  & "#ifndef UINTPTR_MAX"                 & LF
                                  & "Error, UINTPTR_MAX is undefined"     & LF     -- though it is taken for odd only after its part,
                                  & "#endif"                              & LF
                                  & "typedef int k;"                      & LF
                                  & "int q (void) Q_ATTR;"                & LF
                                  & "#ifndef V"                           & LF     -- and with none where it is so in several parts
                                  & "int r (void) R_ATTR;"                & LF     -- which others hide.
                                  & "#endif"                              & LF
                                  & "int r2 (void) R_ATTR;"               & LF
                                  & "#ifdef _MSC_VER"                     & LF     -- With those which a doubtful part needs,
                                  & "unsigned __int64 m;"                 & LF
                                  & "#endif"                              & LF
                                  & "#if defined (A) || defined (B)"      & LF     -- any of them.
                                  & "int z (void) Z_ATTR;"                & LF
                                  & "#else"                               & LF     -- Those of each part of an '#if',
                                  & "int z (int) Y_ATTR;"                 & LF
                                  & "#endif"                              & LF
                                  & "#ifndef G1"                          & LF     -- and none of a group across parts.
                                  & "GA GB"                               & LF
                                  & "#endif"                              & LF
                                  & "GC f10 (void);"                      & LF
                                  & "#endif";

      Qt : constant String :=   "class C : public QObject"                  & LF     -- Within a class, a name alone on its line at the
                              & "{"                                         & LF     -- start of the declaration of a member, as Qt's
                              & "    Q_OBJECT"                              & LF     -- Q_OBJECT, after which a member begins, so that
                              & "    Q_PROPERTY (QString name READ name)"   & LF     -- this is called,
                              & "public Q_SLOTS:"                           & LF     -- and a name between an access specifier and its
                              & "    void run ();"                          & LF     -- ':', or alone ahead of a ':'.
                              & "Q_SIGNALS:"                                & LF
                              & "    void done ();"                         & LF
                              & "};";

      not_Qt : constant String :=   "class D {"                             & LF     -- Not a keyword alone on its line,
                                  & "    int"                               & LF
                                  & "    count;"                            & LF
                                  & "    uint8_t flags : 3;"                & LF     -- nor a name ahead of a bit field's ':',
                                  & "    enum E : int { A };"               & LF
                                  & "  public:"                             & LF     -- nor the access specifier itself,
                                  & "    T get () const;"                   & LF
                                  & "};"                                    & LF
                                  & "gboolean"                              & LF     -- nor a name alone outside a class.
                                  & "g_f (void);";
   begin
      check (Image (to_Header (Odd)   .odd_Names),               "CB_ATTR CONST_F DEPRECATED GPR_INLINE G_GNUC_PURE H5CPP_DLL H5_DLLVAR LAST NS_API S_API T_ATTR W_ATTR __BEGIN_DECLS ");
      check (Image (to_Header (Odd)   .odd_Groups, Between => "; "),   "CURL_EXTERN CURL; EXPORT T; GLIBMM_API string k; G_X i; UPB_API upb_Def; UPB_INLINE size_t f; ZEXPORT h; arg A_ATTR; string_view s S_ATTR; ");
      check (Image (to_Header (Plain) .odd_Names),               "");
      check (Image (to_Header (Plain) .odd_Groups),              "");
      check (Image (to_Header (Qt)    .odd_Names),               "Q_OBJECT Q_SIGNALS Q_SLOTS ");
      check (Image (to_Header (Qt)    .called_Names),            "Q_PROPERTY ");
      check (Image (to_Header (not_Qt).odd_Names),               "");
      check (Image (to_Header (not_Qt).called_Names),            "");

      check (Image (to_Header (Hidden).odd_Names),               "Q_ATTR[ H_H] R_ATTR Y_ATTR[ H_H A B] Z_ATTR[ H_H | A B] undefined[ H_H UINTPTR_MAX] ");
      check (Image (to_Header (Hidden).odd_Groups, Between => "; "),   "GA GB GC; GB GC f10; UINTPTR_MAX is undefined[ H_H UINTPTR_MAX]; __int64 m[ H_H | _MSC_VER]; ");

      assert (    may_See ("",                    Ahead => Names_of (""),      Defined => Names_of (""))
              and may_See (" H_H | A B | C",      Ahead => Names_of ("C"),     Defined => Names_of ("B"))
              and not may_See (" H_H UINTPTR_MAX", Ahead => Names_of ("UINTPTR_MAX"), Defined => Names_of (""))
              and not may_See (" H_H | A B | C",  Ahead => Names_of (""),      Defined => Names_of ("A B")),
              "swig4ada sees a part where nothing hides it and it has what it needs ... failed !");

      assert (to_Header ("int m (int a) {" & LF & "#include ""part.h""" & LF & "}").Includes (1).in_Declaration,     -- The body of a function is of a declaration.
              "the include is within a declaration ... failed !");
   end odd_Names_Test;



   procedure called_Names_Test
   --
   -- The names of macros which are used as declarations, or the start of one.
   --
   is
      Called : constant String :=   "G_DEFINE_AUTOPTR_CLEANUP_FUNC (Thing, thing_free)"     & LF     -- At the start of a declaration,
                                  & "int i;"                                                & LF
                                  & "SPA_DEFINE (pw, struct pw, {"                          & LF     -- with braces in its arguments, which have no member,
                                  & "   spa_clear (*thing, f);"                             & LF
                                  & "})"                                                    & LF
                                  & "TAGGED (C)"                                            & LF     -- after another's ')', where the start
                                  & "struct S { int s; };"                                  & LF     -- of a declaration follows its own,
                                  & "M (x) Type f2 ();"                                     & LF     -- ahead of a declaration,
                                  & "typedef M2 (x, y) R;"                                  & LF     -- or after the keywords which begin
                                  & "extern EXPORT (int) g (void);"                         & LF     -- one, but not a function after it,
                                  & "static inline STATIC_TYPE (int) f4 (void) { return 0; }"   & LF
                                  & "G_BEGIN_DECLS"                                         & LF     -- After a name, where the start of a
                                  & "AVAIL"                                                 & LF     -- declaration follows its ')',
                                  & "G_DECLARE_FINAL_TYPE (A, a, M, O, P)"                  & LF
                                  & "AVAIL"                                                 & LF
                                  & "G_DECLARE_DERIVABLE (B, b, M, O, P)"                   & LF
                                  & "AVAIL GType h (void);"                                 & LF     -- not a function, as h,
                                  & "AVAIL POINTED (D)"                                     & LF
                                  & "GtkWidget *e (void);"                                  & LF
                                  & "AVAIL FUND (E)"                                        & LF
                                  & "int f3 (void);"                                        & LF
                                  & "extern ""C"" {"                                        & LF
                                  & "AVAIL BRACED (F)"                                      & LF
                                  & "}"                                                     & LF
                                  & "WRAP (extern INNER (int) v)"                           & LF     -- not one within another's arguments,
                                  & "AVAIL OUTER (A, T b (c))"                              & LF
                                  & "struct S3 { int s; };"                                 & LF
                                  & "AVAIL BRACING (pw, {"                                  & LF     -- nor one whose ')' braces in its
                                  & "   x;"                                                 & LF     -- arguments hide, after a name.
                                  & "})"                                                    & LF
                                  & "int i2;"                                               & LF
                                  & "WHOLE (T)"                                             & LF
                                  & "struct S4 { int s; };"                                 & LF
                                  & "#ifdef X"                                              & LF
                                  & "AVAIL LAST (z)"                                        & LF     -- which may end the header.
                                  & "#endif"                                                & LF
                                  & "enum Ops { None = 0, Lower = 1, MARK_BITS (Lower) };"  & LF     -- Where an enumerator begins,
                                  & "struct R { enum class Q { ENUM_FIRST (1), P }; };"     & LF     -- first too,
                                  & "POPPING"                                               & LF     -- After a name, where a 'using'
                                  & "NS_BEGIN (n)"                                          & LF     -- follows its ')'.
                                  & "using T = int;"                                        & LF
                                  & "absl::StatusOr<STACK_OF (X509) *> roots ();"           & LF     -- Where the arguments of a template
                                  & "std::vector<PTR_OF (Q, (R)) *> ptrs;"                  & LF     -- begin, where a '*' follows,
                                  & "T f5 (int) ATTR (1, 2);"                               & LF     -- After the ')' of parameters, where the
                                  & "void (*fp) (int, ...) FMT (2, 3);"                     & LF     -- declaration ends after its own.
                                  & "class V {"                                             & LF     -- After the parameters of a template,
                                  & "  template <typename T>"                               & LF     -- in a class too, where the start of
                                  & "  REQUIRES (((Concept<T>)), (V &)) operator*= (T t);"  & LF     -- a declaration follows its ')'.
                                  & "  template <class T, class = W<T>> TYPED (x) int f9 ();" & LF
                                  & "};"                                                    & LF
                                  & "class Q {"                                             & LF     -- At the start of a member, where its ')'
                                  & "private:"                                              & LF     -- is followed by what can not follow
                                  & "  PRIV (Q)"                                            & LF     -- a constructor's.
                                  & "  const int *p;"                                       & LF
                                  & "  COPY (Q)"                                            & LF
                                  & "public:"                                               & LF
                                  & "  int q;"                                              & LF
                                  & "  PAIR1 (Q) PAIR2 (Q)"                                 & LF
                                  & "  ~Q ();"                                              & LF
                                  & "  TYPE2 (Q) QString s;"                                & LF
                                  & "  PRIV2 (Q) QScopedPointer<P> d_ptr;"                  & LF     -- a template's,
                                  & "  LAST2 (Q)"                                           & LF
                                  & "};"                                                    & LF
                                  & "G_END_DECLS";

      Plain : constant String :=   "typedef GType (*F) (void);"                             & LF     -- None which is a type,
                                 & "T (*fp) (int);"                                         & LF
                                 & "T (&rf) (int);"                                         & LF
                                 & "class C {"                                              & LF     -- nor a constructor,
                                 & "  C (int);"                                             & LF
                                 & "  C (int, int) ATTR7;"                                  & LF
                                 & "  C (long) : c (1) {}"                                  & LF
                                 & "  C (const C &) = delete;"                              & LF
                                 & "  C (short) noexcept;"                                  & LF
                                 & "public:"                                                & LF
                                 & "  C (char) {}"                                          & LF
                                 & "  explicit C (float) {"                                 & LF     -- nor within its body, which is a function's,
                                 & "    BODY1 (x)"                                          & LF
                                 & "    BODY2 (y)"                                          & LF
                                 & "  }"                                                    & LF
                                 & "};"                                                     & LF
                                 & "struct E {"                                             & LF
                                 & "  E () {"                                               & LF
                                 & "    BODY3 (x)"                                          & LF
                                 & "    BODY4 (y)"                                          & LF
                                 & "  }"                                                    & LF
                                 & "};"                                                     & LF
                                 & "int m (int a) { CHECK (x); return a; }"                 & LF     -- nor within a function,
                                 & "GType t_get_type (void) G_GNUC_CONST;"                  & LF     -- nor a function,
                                 & "bool constexpr pow2 (T x) { return x; }"                & LF
                                 & "shared_ptr<T> inline exch (T p);"                       & LF
                                 & "template <class T> inline T (max) () { return 0; }"     & LF
                                 & "T g (int) const;"                                       & LF
                                 & "T k (int) { return 0; }"                                & LF
                                 & "T f (int) ATTR2 (1, 2) ATTR3;"                          & LF     -- nor arguments after parameters, with more after them,
                                 & "T DEPR (7.1, ""Use g"") f6 (T *p, int n);"               & LF     -- nor a function after a macro, as its
                                 & "T DEPR (x) f7 (y);"                                     & LF     -- parameters declare, or those ahead
                                 & "T f8 (T) ATTR4 (1);"                                    & LF     -- of it do not,
                                 & "enum V { W = SHIFT (2), X = (Y) (3) };"                 & LF     -- nor a value of an enumerator,
                                 & "std::function<Status (int)> cb;"                        & LF     -- nor the type of a function.
                                 & "std::function<Status (*) (int)> pcb;"                   & LF
                                 & "move_only_function<R (Args...) &> mf;"                  & LF
                                 & "std::map<K, Status (int)> m;"                           & LF
                                 & "class U {"                                              & LF     -- Nor a constructor of a template,
                                 & "  template <class X> U (X x) noexcept;"                 & LF
                                 & "  template <class X> U (X x) ATTR5 : u (x) {}"          & LF
                                 & "  template <class X> U (X x, int) ATTR6;"               & LF
                                 & "  template <class X> U (X *x) {}"                       & LF
                                 & "};"                                                     & LF
                                 & "template <typename X> U (X) -> U<X>;"                   & LF     -- nor a guide.
                                 & "void n (void);";
   begin
      check (Image (to_Header (Called).called_Names),   "ATTR BRACED COPY ENUM_FIRST EXPORT FMT FUND G_DECLARE_DERIVABLE G_DECLARE_FINAL_TYPE G_DEFINE_AUTOPTR_CLEANUP_FUNC LAST[ | X] LAST2 M M2 MARK_BITS NS_BEGIN OUTER PAIR1 PAIR2 POINTED PRIV PRIV2 PTR_OF REQUIRES SPA_DEFINE STACK_OF STATIC_TYPE TAGGED TYPE2 TYPED WHOLE WRAP ");
      check (Image (to_Header (Called).odd_Names),      "AVAIL POPPING ");     -- Ahead of those after a name, in several parts.
      check (Image (to_Header (Plain) .called_Names),   "");

      declare     -- And of the macros, the calls which their bodies begin with, as thrust's THRUST_COMP_DEPR_IMPL does _CCCL_PRAGMA.
         Heads : constant swig4ada_GUI.Header.Item := to_Header (  "#define A(x) B (x, 1)"       & LF
                                                                 & "#if X"                       & LF
                                                                 & "#define A(x)  C(x)"          & LF     -- In each part.
                                                                 & "#else"                       & LF
                                                                 & "#define A(x) B (x)"          & LF     -- Once.
                                                                 & "#endif"                      & LF
                                                                 & "#define P(f) f (1)"          & LF     -- Not a parameter,
                                                                 & "#define K(t) sizeof (t)"     & LF     -- a keyword,
                                                                 & "#define N(t) D + E (t)"      & LF     -- a name which no call begins with,
                                                                 & "#define V B (1)"             & LF     -- nor of a macro without parameters.
                                                                 & "#define Q(x) ""B"" (x)");
      begin
         check (Heads.called_Heads.Length'Image,         " 1");
         check (to_String (Heads.called_Heads ("A")),    " B C");
      end;
   end called_Names_Test;



   procedure attribute_Names_Test
   --
   -- A name between the name of an alias and its '=', where only an attribute may be, is one of
   -- the attribute_Names, with "(...)" where it has arguments, as thrust's 'using
   -- first_argument_type _CCCL_ALIAS_ATTRIBUTE (CCCL_DEPRECATED) = T;'.
   --
   is
      Text : constant String :=   "struct S"                                          & LF
                                & "{"                                                 & LF
                                & "   using first ATTR_OF (DEPRECATED (1)) = int;"    & LF     -- Its arguments too,
                                & "   using second = int;"                            & LF     -- but none,
                                & "   using Base::f;"                                 & LF     -- nor a member,
                                & "   using typename Base::type;"                     & LF
                                & "};"                                                & LF
                                & "using namespace std;"                              & LF     -- nor a namespace,
                                & "using third PLAIN = S;"                            & LF     -- and a name alone,
                                & "template <class T> using fourth A = T;"            & LF
                                & "#ifdef _MSC_VER"                                   & LF     -- in a part too.
                                & "using fifth MS = S;"                               & LF
                                & "#endif"                                            & LF
                                & "void f () { using sixth BODY = int; }"             & LF;     -- But not in the body of a function.
   begin
      check (Image (to_Header (Text).attribute_Names),   "A ATTR_OF(...) MS[ | _MSC_VER] PLAIN ");
   end attribute_Names_Test;



   procedure declaring_Definition_Test
   --
   -- The definition of a macro of gcc's, less what swig4ada may do without, where that leaves
   -- but the keywords of a declaration.
   --
   is
      Macros : Definition_Map;
   begin
      Macros.insert ("__wur",                            "__wur __attribute_warn_unused_result__");
      Macros.insert ("__attribute_warn_unused_result__", "__attribute_warn_unused_result__ __attribute__ ((__warn_unused_result__))");
      Macros.insert ("__LEAF",                           "__LEAF , __leaf__");
      Macros.insert ("_GLIB_EXTERN",                     "_GLIB_EXTERN __attribute__((visibility(""default""))) extern");
      Macros.insert ("G_DEPRECATED_FOR",                 "G_DEPRECATED_FOR(f) __attribute__((__deprecated__(""Use '"" #f ""' instead"")))");
      Macros.insert ("SELF",                             "SELF SELF");
      Macros.insert ("PACKED",                           "PACKED __attribute__ ((__packed__))");
      Macros.insert ("ALIGNED",                          "ALIGNED(n) __attribute__ ((aligned (n)))");
      Macros.insert ("_CCCL_INLINE_VAR",                 "_CCCL_INLINE_VAR inline");
      Macros.insert ("QT_ANNOTATE_ACCESS_SPECIFIER",     "QT_ANNOTATE_ACCESS_SPECIFIER(x) ");

      check (declaring_Definition ("G_GNUC_PURE __attribute__((__pure__))", Macros),                    "G_GNUC_PURE");          -- An attribute,
      check (declaring_Definition ("__THROW __attribute__ ((__nothrow__ __LEAF))", Macros),             "__THROW");
      check (declaring_Definition ("__nonnull(params) __attribute__ ((__nonnull__ params))", Macros),  "__nonnull(params)");
      check (declaring_Definition ("NODISCARD [[nodiscard]]", Macros),                                 "NODISCARD");
      check (declaring_Definition ("G_GNUC_BEGIN_IGNORE_DEPRECATIONS _Pragma (""GCC diagnostic push"")", Macros),
                                   "G_GNUC_BEGIN_IGNORE_DEPRECATIONS");                                                       -- a pragma,
      check (declaring_Definition ("__BEGIN_DECLS", Macros),                                           "__BEGIN_DECLS");        -- nothing,
      check (declaring_Definition ("G_GNUC_EXTENSION __extension__", Macros),                          "G_GNUC_EXTENSION");     -- an extension of GNU C,
      check (declaring_Definition ("G_STATIC_ASSERT(e) _Static_assert ((e), ""x"")", Macros),          "G_STATIC_ASSERT(e)");   -- a static assertion,
      check (declaring_Definition ("CHECK(e) static_assert (e)", Macros),                              "CHECK(e)");
      check (declaring_Definition ("WUR __wur", Macros),                                               "WUR");                  -- or a macro of such.
      check (declaring_Definition ("GLIB_DEPRECATED_IN_2_26_FOR(f) G_DEPRECATED_FOR(f) _GLIB_EXTERN", Macros),
                                   "GLIB_DEPRECATED_IN_2_26_FOR(f) extern");                                                  -- The keywords of a declaration
      check (declaring_Definition ("H5_DLLVAR extern", Macros),                                        "H5_DLLVAR extern");     -- are kept,
      check (declaring_Definition ("__extern_inline extern __inline __attribute__ ((__gnu_inline__))", Macros),
                                   "__extern_inline extern inline");                                                          -- '__inline' as 'inline',
      check (declaring_Definition ("__BEGIN_DECLS extern ""C"" {", Macros),                            "__BEGIN_DECLS extern ""C"" {");
      check (declaring_Definition ("__END_DECLS }", Macros),                                           "__END_DECLS }");
      check (declaring_Definition ("__THROW noexcept (true)", Macros),                                 "__THROW noexcept (true)");
      check (declaring_Definition ("_CCCL_GLOBAL_CONSTANT _CCCL_INLINE_VAR constexpr", Macros),       "_CCCL_GLOBAL_CONSTANT inline constexpr");
      check (declaring_Definition ("NS_BEGIN namespace cuda { inline namespace _CCCL_INLINE_VAR {", Macros),
                                   "NS_BEGIN namespace cuda { inline namespace _CCCL_INLINE_VAR {");                          -- that of a namespace,
      check (declaring_Definition ("NS_END } }", Macros),                                              "NS_END } }");           -- whose name is kept
      check (declaring_Definition ("NS_AB namespace a::b {", Macros),                                  "NS_AB namespace a::b {");     -- as it is,
      check (declaring_Definition ("NS_OF(v) namespace NS_NAME (v, 2) {", Macros),                    "NS_OF(v) namespace NS_NAME (v, 2) {");
      check (declaring_Definition ("PROTOBUF_FINAL final", Macros),                                    "PROTOBUF_FINAL final");     -- protobuf's,
      check (declaring_Definition ("PROTOBUF_OVERRIDE override", Macros),                              "PROTOBUF_OVERRIDE override");
      check (declaring_Definition ("PROTOBUF_VIRTUAL virtual", Macros),                                "PROTOBUF_VIRTUAL virtual");
      check (declaring_Definition ("Q_SIGNALS public QT_ANNOTATE_ACCESS_SPECIFIER(qt_signal)", Macros),
             "Q_SIGNALS public");                                                                                                           -- Qt's access specifiers,
      check (declaring_Definition ("Q_PUBLIC public:", Macros),                                        "Q_PUBLIC public:");     -- with a ':' too,
      check (declaring_Definition ("Q_SCOPE public::x", Macros),                                       "");                     -- but not a scope.

      -- An attribute of the layout of a structure is kept, as swig4ada reads it,
      --
      check (declaring_Definition ("PACKED __attribute__ ((__packed__))", Macros),                     "PACKED __attribute__ ((__packed__))");
      check (declaring_Definition ("ALIGNED(n) __attribute__ ((aligned (n)))", Macros),               "ALIGNED(n) __attribute__ ((aligned (n)))");
      check (declaring_Definition ("EXPORT_PACKED __attribute__((visibility(""default""))) PACKED extern", Macros),     -- by a macro too,
                                                                                                        "EXPORT_PACKED __attribute__ ((__packed__)) extern");
      check (declaring_Definition ("BY_ALIGNED(n) ALIGNED (n)", Macros),                               "");     -- but not by one of parameters,
      check (declaring_Definition ("WIDE __attribute__ ((mode (TI)))", Macros),                        "");     -- nor one which swig4ada does not read,
      check (declaring_Definition ("CPP_ALIGNED [[gnu::aligned (8)]]", Macros),                        "");     -- nor another than '__attribute__',
      check (declaring_Definition ("TRUE 1", Macros),                                                   "");     -- nor one of a value,
      check (declaring_Definition ("bool _Bool", Macros),                                               "");     -- nor of a type,
      check (declaring_Definition ("G_STATIC_ASSERT_EXPR(e) ((void) sizeof (char[(e) ? 1 : -1]))", Macros),
                                                                                                        "");     -- nor more,
      check (declaring_Definition ("BAD_ASSERT _Static_assert", Macros),                                "");
      check (declaring_Definition ("EXPR(e) __extension__ ({ e; })", Macros),                          "");
      check (declaring_Definition ("F(x) x", Macros),                                                   "");
      check (declaring_Definition ("NOEXCEPT_IF(c) noexcept (c)", Macros),                              "");
      check (declaring_Definition ("NS_ALIAS namespace fs = std::filesystem;", Macros),                "");     -- as the alias of a namespace,
      check (declaring_Definition ("C_ONLY ""C""", Macros),                                             "");     -- a string without 'extern',
      check (declaring_Definition ("USES_F G_DEPRECATED_FOR", Macros),                                  "");     -- or a macro of parameters without them,
      check (declaring_Definition ("LOOP SELF", Macros),                                                "");     -- or one which names itself.
   end declaring_Definition_Test;



   procedure bare_Test
   is
   begin
      assert (    to_Header ("#include ""a.h""" & LF & "// None; here").is_Bare,   "nothing is declared ... failed !");
      assert (not to_Header ("#include ""a.h""" & LF & "int f (void);").is_Bare,   "'f' is declared ... failed !");

      assert (    to_Header (  "// Undoes def.inc."    & LF                  -- One which but undefines macros,
                             & "#ifdef UPB_A"          & LF
                             & "#  undef UPB_A"        & LF
                             & "#endif"                & LF
                             & "#undef UPB_B"          & LF
                             & "#pragma warning pop").is_Undoing,      "it but undefines macros ... failed !");

      assert (not to_Header ("#undef A" & LF & "#define A 1")      .is_Undoing,   "it defines one ... failed !");     -- not one which defines
      assert (not to_Header ("#undef A" & LF & "int f (void);")    .is_Undoing,   "it declares ... failed !");        -- or declares something,
      assert (not to_Header ("#undef A" & LF & "#include ""a.h""") .is_Undoing,   "it includes ... failed !");        -- or includes another,
      assert (not to_Header ("// None")                            .is_Undoing,   "it is empty ... failed !");        -- nor one with nothing.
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

      check (Image (to_Header (  "#if !defined (NO_EXC)"   & LF & "#define RETHROW throw;"              & LF     -- Not one which swig4ada may see
                               & "#else"                   & LF & "#define RETHROW"                     & LF     -- defined as something, as boost's
                               & "#endif"                  & LF                                              -- BOOST_RETHROW,
                               & "#ifdef _WIN32"           & LF & "#define API __declspec (dllexport)"  & LF     -- but one which is so only where
                               & "#else"                   & LF & "#define API"                         & LF     -- it may not,
                               & "#endif"                  & LF
                               & "#ifdef NO_CONST"         & LF & "#define const"                       & LF     -- and not a keyword, as tcl.h's 'const'.
                               & "#endif").empty_Macros),
             "API ");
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



   procedure Seen_Test
   --
   -- A part which swig4ada does not see is made blank. Each text has a '$' for each line end,
   -- and the result is the words of the lines left, but for those of a directive.
   --
   is
      e_Acute : constant String := Character'Val (16#C3#) & Character'Val (16#A9#);     -- Of UTF-8.


      function Seen (Text     : in String;
                     is_CPP   : in Boolean  := False;
                     Names    : in String   := "";     -- Those which may be defined ahead, each followed by a blank.
                     Whole    : in Boolean  := True;
                     Version  : in Positive := 199711;
                     C        : in Natural  := 0;
                     Platform : in Boolean  := False) return String     -- Whether swig4ada defines some of its macros of the platform.
      is
         Ahead  : Known_Macros := (is_Whole => Whole, CPP_Version => Version, C_Version => C, others => <>);
         Lines  : String       := Text;
         Result : unbounded_String;
         First  : Positive     := Names'First;
      begin
         if Platform
         then
            Ahead.Predefined.include ("__SIZEOF_LONG__",         "__SIZEOF_LONG__ 8");
            Ahead.Predefined.include ("__linux__",               "__linux__ 1");
            Ahead.Predefined.include ("__BYTE_ORDER__",          "__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__");
            Ahead.Predefined.include ("__ORDER_LITTLE_ENDIAN__", "__ORDER_LITTLE_ENDIAN__ 1234");
         end if;

         for Each in Names'Range
         loop
            if Names (Each) = ' '
            then
               Ahead.Names.include (Names (First .. Each - 1));
               First := Each + 1;
            end if;
         end loop;

         for Each of Lines
         loop
            if Each = '$'
            then
               Each := LF;
            end if;
         end loop;

         declare
            Seen_Text : constant String  := as_Seen (Lines, is_CPP, Ahead);
            Start     :          Positive := Seen_Text'First;
         begin
            assert (Seen_Text'Length = without_Comments (Lines)'Length,   "the lines should keep their places ... failed !");

            for Each in Seen_Text'Range
            loop
               if Each = Seen_Text'Last or else Seen_Text (Each + 1) = LF
               then
                  declare
                     Line : constant String := ada.Strings.fixed.trim (Seen_Text (Start .. Each), ada.Strings.Both);
                  begin
                     if Line /= "" and then Line (Line'First) /= '#'
                     then
                        append (Result, (if Result = "" then "" else " ") & Line);
                     end if;
                  end;

                  Start := Each + 2;
               end if;
            end loop;
         end;

         return to_String (Result);
      end Seen;

   begin
      check (Seen ("#ifdef _WIN32$w$#else$e$#endif"),                       "e");          -- A macro which nothing defines ahead is not defined,
      check (Seen ("#ifdef _WIN32$w$#else$e$#endif", Whole => False),       "w e");        -- unless those ahead may not be whole,
      check (Seen ("#ifdef _WIN32$w$#else$e$#endif", Names => "_WIN32 "),   "w e");        -- or one of them may define it.
      check (Seen ("#ifndef X$n$#endif$o"),                                 "n o");
      check (Seen ("#ifndef V$n$#else$e$#endif", Names => "V "),            "n e");
      check (Seen ("#if defined (A) || \$    defined (B)$a$#endif"),                  "");      -- A condition over lines is read whole,
      check (Seen ("#if defined (A) || \$    defined (B)$a$#endif", Names => "B "),   "a");
      check (Seen ("#if 0 || \$    1$a$#else$b$#endif"),                            "a");
      check (Seen ("  #  ifdef X$w$#endif"),                                "");
      check (Seen ("#if 0$z$#endif$o"),                                     "o");
      check (Seen ("#if defined (X) || defined Y$a$#elif 1$b$#else$c$#endif"), "b");       -- Only the first part which is seen.
      check (Seen ("#ifdef X$a$#elifdef Y$b$#elifndef Z$c$#else$d$#endif"), "c");
      check (Seen ("#if 1$a$#elif 0$b$#else$c$#endif"),                     "a");
      check (Seen ("#if 0$#else$#define D$#endif$#ifdef D$d$#else$n$#endif", Whole => False), "d");
      check (Seen ("#endif$a$#else$b"),                                     "a b");        -- Of no '#if'.

      check (Seen ("#ifdef __cplusplus$p$#else$c$#endif"),                  "c");          -- Of swig4ada's own macros,
      check (Seen ("#ifdef __cplusplus$p$#else$c$#endif", is_CPP => True),  "p");
      check (Seen ("#if __cplusplus >= 201103L$e$#endif", is_CPP => True),  "");           -- of their values,
      check (Seen ("#if __cplusplus >= 201103L$e$#endif", is_CPP => True,
                                                          Version => 201103), "e");
      check (Seen ("#if __STDC_VERSION__ >= 201112L$c$#endif$#ifdef __STDC_VERSION__$d$#endif"),           "");
      check (Seen ("#if __STDC_VERSION__ >= 201112L$c$#endif$#ifdef __STDC_VERSION__$d$#endif", C => 201112), "c d");
      check (Seen ("#if __STDC_VERSION__ >= 199901L$c$#endif$#ifdef __STDC_VERSION__$d$#endif", C => 199409), "d");
      check (Seen ("#if __STDC_VERSION__ >= 199901L$c$#endif$#ifdef __STDC_VERSION__$d$#endif", C => 199901,
                                                                                                is_CPP => True), "");
      check (Seen ("#if true$t$#endif", is_CPP => True),                    "t");
      check (Seen ("#if true$t$#endif"),                                    "");
      check (Seen ("#ifndef SWIG$h$#endif$#if SWIG && __STDC__ == 1$s$#endif$#ifdef SWIGADA$a$#endif"), "s a");
      check (Seen ("#ifndef SWIGADA$n$#endif$#ifndef SWIG_VERSION$v$#endif$#ifndef SWIGWORDSIZE64$w$#endif"), "");
      check (Seen ("#ifndef SWIGAda$m$#endif"),                             "");           -- As swig4ada defines it too, where it was taken for one which may be.
      check (Seen ("#if __STDC__ == 1$s$#else$n$#endif"),                   "s");
      check (Seen ("#ifdef __STDC__$s$#else$n$#endif"),                     "s");
      check (Seen ("#ifdef SWIG_OTHER$o$#endif"),                           "o");          -- and of those of its library.

      check (Seen ("#if __SIZEOF_LONG__ == 8$l$#else$s$#endif"),                   "s");   -- Its macros of the platform, where it is given '-platform-macros',
      check (Seen ("#if __SIZEOF_LONG__ == 8$l$#else$s$#endif", Platform => True), "l");
      check (Seen ("#ifdef __linux__$x$#endif$#ifdef _WIN32$w$#endif", Platform => True), "x");
      check (Seen ("#ifndef __linux__$n$#endif", Platform => True),                                   "");
      check (Seen ("#if __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__$b$#else$l$#endif"),                   "b");     -- of their values,
      check (Seen ("#if __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__$b$#else$l$#endif", Platform => True), "l");
      check (Seen ("#undef __linux__$#ifdef __linux__$x$#endif", Platform => True),                   "");      -- but where a header undefines one,
      check (Seen ("#define __SIZEOF_LONG__ 4$#if __SIZEOF_LONG__ == 8$l$#endif", Platform => True),  "");      -- or defines it itself.

      check (Seen ("#define D$#ifdef D$d$#else$n$#endif"),                  "d");          -- The header's own macros.
      check (Seen ("#define D$#undef D$#ifdef D$d$#endif"),                 "");
      check (Seen ("#define D$#if 0$#undef D$#endif$#ifdef D$d$#else$n$#endif"),            "d");
      check (Seen ("#define D$#if defined D && defined (SWIG)$d$#else$n$#endif"),           "d");
      check (Seen ("#undef D$#ifdef D$d$#endif",  Whole => False),          "");
      check (Seen ("#ifdef M$#define D$#endif$#ifdef D$d$#endif", Names => "M "),           "d");
      check (Seen ("#ifdef M$#define D$#endif$#ifndef D$n$#endif", Names => "M "),          "n");
      check (Seen ("#ifdef X$#define D$#endif$#ifdef D$d$#endif"),          "");
      check (Seen ("#define D$#ifdef M$#undef D$#endif$#ifdef D$d$#endif", Names => "M "),  "d");
      check (Seen ("#define D$#ifdef M$#define D 2$#endif$#ifndef D$n$#endif", Names => "M "), "");
      check (Seen ("#ifdef M$#undef D$#endif$#ifdef D$d$#endif", Names => "M "),            "");

      check (Seen ("#define V 2$#if V > 1$v$#endif$#if V > 2$w$#endif"),   "v");          -- Their values, where they are sure to be seen,
      check (Seen ("#define L __cplusplus$#if L < 201703L$e$#endif", is_CPP => True),        "e");
      check (Seen ("#define L __cplusplus$#if L < 201703L$e$#endif", is_CPP => True,
                                                                     Version => 201703),     "");
      check (Seen ("#if defined (_MSVC_LANG)$#define G _MSVC_LANG$#elif defined (__cplusplus)$#define G __cplusplus$#endif"
                 & "$#if !defined (G) || G < 201402L$e$#endif", is_CPP => True, Version => 201402), "");
      check (Seen ("#define A B + 1$#define B 2 * C$#define C 3$#if 0 || (A) == 7$a$#else$b$#endif"), "a");     -- within each other,
      check (Seen ("#define A B$#define B A$#if A$a$#else$b$#endif"),       "a b");        -- but for one being expanded,
      check (Seen ("#define D E$#if defined (D) && defined D$d$#endif"),   "d");          -- or after 'defined'.
      check (Seen ("#ifdef M$#define V 1$#endif$#if V > 0$v$#else$n$#endif", Names => "M "), "v n");     -- Not where they may not be seen,
      check (Seen ("#define V 0$#ifdef M$#define V 2$#endif$#if V$v$#else$n$#endif", Names => "M "), "v n");
      check (Seen ("#define V 1$#undef V$#if V$v$#else$n$#endif"),         "n");          -- or have been undefined,
      check (Seen ("#define V 1$#ifdef M$#undef V$#endif$#if V$v$#else$n$#endif", Names => "M "), "v n");
      check (Seen ("#define F(x) 1$#if F$f$#else$n$#endif"),               "f n");        -- nor of a macro of parameters.

      check (Seen ("#ifdef X$#ifdef Y$a$#else$b$#endif$c$#else$e$#endif"),  "e");          -- Within a part which is not seen, none is,
      check (Seen ("#ifdef M$#if 0$a$#else$b$#endif$#endif", Names => "M "), "b");         -- and within one which may be, the rest are read.

      check (Seen ("#if __GNUC__ * 100 + __GNUC_MINOR__ >= 402$g$#endif"),  "");           -- Values,
      check (Seen ("#if 10 / 3 == 3 && 10 % 3 == 1 && -1 < 0 && !0 && ~0 == -1 && 2 - 1 == 1 && +1$m$#endif"), "m");
      check (Seen ("#if !1 || 1 / 2$m$#endif"),                             "");
      check (Seen ("#if 017 == 15 && 0x10 == 16 && 10UL == 10 && 0 == 0x0$n$#endif"), "n");
      check (Seen ("#if 0x10 != 16 || 0X1f != 31$h$#endif"),                "");
      check (Seen ("#if 1 != 2 && 1 <= 1 && 2 > 1 && 1 >= 1 && 0 < 1$c$#endif"), "c");
      check (Seen ("#if 1 == 2 || 2 <= 1 || 1 > 2 || 0 >= 1 || 1 < 0 || 1 != 1$c$#endif"), "");
      check (Seen ("#if (1 + 2) * 3 == 9 && 1 + 2 * 3 == 7$p$#endif"),      "p");          -- by precedence,
      check (Seen ("#if 1 || 0 && 0$p$#endif$#if 2 == 2 < 3$q$#else$r$#endif"), "p r");
      check (Seen ("#if 1 | 2 || 1$b$#else$e$#endif"),                      "b");
      check (Seen ("#if 0" & HT & "|| 0$z$#endif"),                         "");
      check (Seen ("#if V > 2$v$#endif",       Names => "V "),              "v");          -- which may not be known,
      check (Seen ("#if V > 2 && 0$v$#endif",  Names => "V "),              "");
      check (Seen ("#if 0 || V > 2$v$#endif",  Names => "V "),              "v");
      check (Seen ("#if V || 1$v$#endif$#if !V$n$#else$e$#endif", Names => "V "), "v n e");
      check (Seen ("#if 1 && V$v$#else$e$#endif",     Names => "V "),       "v e");
      check (Seen ("#if 1 + V > 5$v$#else$e$#endif",  Names => "V "),       "v e");
      check (Seen ("#if 1 / 0$d$#endif"),                                   "d");          -- as of a division by zero,
      check (Seen ("#if 2305843009213693952 + 2305843009213693952 < 0$o$#endif"), "o");    -- or which would be too large.
      check (Seen ("#if 2305843009213693952 * 2 < 0$o$#endif"),             "o");
      check (Seen ("#if 2305843009213693952 * 2305843009213693952 < 0$o$#endif"), "o");
      check (Seen ("#if 9223372036854775807 < 0$o$#endif"),                 "o");
      check (Seen ("#if (1 << 62) > 0$o$#endif$#if (2305843009213693952 << 1) > 0$p$#endif"), "o p");
      check (Seen ("#if 0 && 1 / 0$z$#endif$#if 1 || 1 / 0$o$#endif"),     "o");          -- An operand which decides needs no other.

      check (Seen ("#if (6 & 3) == 2 && (4 | 1) == 5 && (6 ^ 3) == 5 && (-1 & 7) == 7$b$#endif"), "b");     -- Bits,
      check (Seen ("#if (6 & 3) != 2$a$#endif$#if (4 | 1) != 5$o$#endif$#if (6 ^ 3) != 5$x$#endif"), "");
      check (Seen ("#if (1 << 4) == 16 && (-16 >> 2) == -4 && (1 << -1) == 0 && (4 >> -1) == 8$s$#endif"), "s");     -- and shifts, as gcc's,
      check (Seen ("#if (1 >> 70) == 0 && (-1 >> 70) == -1 && (0 << 70) == 0$s$#endif"), "s");     -- by any count,
      check (Seen ("#if (1000 << 61) > 0$o$#endif"),                        "o");          -- but one which would be too large.

      check (Seen ("#if 1 ? 1 : 0$t$#else$e$#endif"),                       "t");          -- The conditional operator,
      check (Seen ("#if 0 ? 1 : 0$t$#else$e$#endif"),                       "e");
      check (Seen ("#if 1 ? 0 ? 1 : 2 : 3$t$#else$e$#endif"),               "t");
      check (Seen ("#if (defined X ? X : 0) < 201112$t$#else$e$#endif"),    "t");
      check (Seen ("#if V ? 2 : 2$t$#else$e$#endif",  Names => "V "),       "t");          -- whose operands decide where it does not,
      check (Seen ("#if V ? 1 : 0$t$#else$e$#endif",  Names => "V "),       "t e");
      check (Seen ("#if 1 ? 2$t$#endif$#if 1 ? 2 : $u$#endif"),             "t u");
      check (Seen ("#if (0, 1)$t$#else$e$#endif$#if 1, 0$o$#endif"),        "t");          -- and the comma operator.

      check (Seen ("#if 'A' == 65 && '\n' == 10 && '\0' == 0 && '\'' == 39 && '\e' == 27$c$#endif"), "c");     -- Characters,
      check (Seen ("#if '\377' < 0 && '\xff' == -1 && '\101' == 'A' && '\x41' == 65$c$#endif"), "c");          -- which have a sign,
      check (Seen ("#if 'ab' == 24930 && 'abcde' == 1650680933$c$#endif"),  "c");                               -- of several bytes,
      check (Seen ("#if '\377\377\377\377' == -1 && '\1011' == 16689$c$#endif"), "c");                          -- an escape of up to three figures,
      check (Seen ("#if '" & e_Acute & "' == 50089$c$#endif"),              "c");                               -- as of one of UTF-8,
      check (Seen ("#if L'\xff' == 255 && u8'a' == 97 && U'\U0001F600' == 128512$c$#endif"),   "c");          -- and of a prefix,
      check (Seen ("#if u8'a' != 97$c$#endif$#if u'\U0001F600' == 62976$d$#endif"),   "d");     -- of its own bits,
      check (Seen ("#if u'" & e_Acute & "' == 233 && L'" & e_Acute & "' == 233 && u'\u00e9' == 233$c$#endif"), "c");
      check (Seen ("#if '\u00e9' == 50089 && '\u00e9a' == 12822881$c$#endif"), "c");          -- a universal name as its bytes of UTF-8.
      check (Seen ("#if ''$c$#endif"),                                      "c");          -- What is no character is not read.

      check (Seen ("#if ""a""$s$#else$e$#endif"),                           "e");          -- What swig4ada can not work out is false:
      check (Seen ("#if __has_include (<a.h>)$h$#else$e$#endif"),           "e");          -- a string, or a macro of parameters which is not defined,
      check (Seen ("#if __has_include (<a.h>)$h$#else$e$#endif", Whole => False), "h e");
      check (Seen ("#if F (1, (2))$f$#else$e$#endif", Names => "F "),       "f e");        -- else its value is not known.
      check (Seen ("#define F(x) x$#if F ((1)) || 1$f$#else$e$#endif"),     "f");

      check (Seen ("#if 1e3 == 0$x$#endif$#if (0$y$#endif$#if 0 2$z$#endif"), "x y z");     -- What is not read here is kept.
      check (Seen ("#if$x$#endif$#if defined$y$#endif$#if defined (X$z$#endif$#if defined +$w$#endif"), "x y z w");
      check (Seen ("#if F (1$f$#endif", Names => "F "),                     "f");

      check (Seen ("#ifdef _WIN32 /* a */$w$#endif$/*$#ifdef X$*/$c"),      "c");          -- Comments are passed over,
      check (Seen ("#if defined (A) \$  || 1$x$#endif"),                    "x");          -- and lines are joined by '\'.
   end Seen_Test;



   procedure seen_Errors_Test
   --
   -- Those which swig4ada is sure to see.
   --
   is
      Text : constant String :=   "#error a"                         & LF
                                & "#if 0"                            & LF     -- Not one which it does not see,
                                & "#error b"                         & LF
                                & "#endif"                           & LF
                                & "#ifdef M"                         & LF     -- nor which it may not,
                                & "#error c"                         & LF
                                & "#endif"                           & LF
                                & "#if __cplusplus < 201703L"        & LF
                                & "#  error d"                       & LF
                                & "#endif"                           & LF
                                & "/* #error e */"                   & LF     -- nor in a comment.
                                & "int f; // #error g"               & LF
                                & "  #  error h";

      Ahead : Known_Macros := (is_Whole => True, others => <>);
   begin
      Ahead.Names.include ("M");

      check (seen_Errors (Text, is_CPP => False, Ahead => Ahead)'Image, " 3");     -- '__cplusplus' is 0 in C.
      check (seen_Errors (Text, is_CPP => True,  Ahead => Ahead)'Image, " 3");

      Ahead.CPP_Version := 201703;
      check (seen_Errors (Text, is_CPP => True,  Ahead => Ahead)'Image, " 2");

      check (to_Header (Text).has_Errors'Image,                                                  "TRUE");      -- Whether it has one,
      check (to_Header ("int error;" & LF & "/* #error */" & LF & "// #error").has_Errors'Image,   "FALSE");     -- not where it has but the word.

      declare
         Erring : constant String :=   "#ifndef G_H"                                         & LF     -- Not its guard,
                                     & "#define G_H"                                         & LF
                                     & "#if !defined (A_IN) && !defined B_IN"                & LF     -- but those which are negated,
                                     & "#error ""only a.h"""                                 & LF
                                     & "#endif"                                              & LF
                                     & "#ifdef C_IN"                                         & LF     -- or asserted, in an '#else',
                                     & "#elif defined (D_IN) && !defined(E_NOT)"             & LF
                                     & "#else"                                               & LF
                                     & "#  error ""c"""                                      & LF
                                     & "#endif"                                              & LF
                                     & "#if V < 3 || defined (W_NOT)"                        & LF     -- not a value, nor one which
                                     & "#error ""v"""                                        & LF     -- hides it,
                                     & "#endif"                                              & LF
                                     & "#ifndef X_NOT"                                       & LF     -- nor where it has no '#error',
                                     & "int x;"                                              & LF
                                     & "#endif"                                              & LF
                                     & "#if !undefined_NOT || !defined_NOT || !defined(Z_IN)" & LF     -- nor a word which but
                                     & "#error ""z"""                                        & LF     -- has 'defined' in it.
                                     & "#endif"                                              & LF
                                     & "#if __has_include (<t.h>) && T_SIZE == 8"            & LF
                                     & "#elif __has_builtin (u)"                             & LF
                                     & "#else"                                               & LF
                                     & "#error ""t"""                                        & LF
                                     & "#endif"                                              & LF
                                     & "#ifdef Y_ELSE"                                       & LF
                                     & "int y;"                                              & LF
                                     & "#endif"                                              & LF
                                     & "#endif";
      begin
         check (Image (to_Header (Erring).erring_Names), "A_IN B_IN C_IN D_IN Z_IN ");

         -- Of each, by its line, every name which the parts around it test, of a value too, but
         -- 'defined', a number, and an operator of gcc's, with what it asks of.
         --
         check (Image (to_Header (Erring).erring_Tests),   " 4: A_IN B_IN G_H | 9: C_IN D_IN E_NOT G_H | 12: G_H V W_NOT |"
                                                         & " 18: G_H Z_IN defined_NOT undefined_NOT | 23: G_H T_SIZE |");
      end;

      declare
         Two : constant String :=   "#ifdef A_SET"          & LF     -- Those of the '#error's which
                                  & "#error ""a"""          & LF     -- swig4ada is sure to see.
                                  & "#endif"                & LF
                                  & "/* A comment"          & LF
                                  & "   of lines. */"       & LF
                                  & "#if B_SIZE == 8"       & LF
                                  & "#else"                 & LF
                                  & "#error ""b"""          & LF
                                  & "#endif";
         Whole : constant Known_Macros := (is_Whole => True, others => <>);
      begin
         check (Image (seen_Error_Tests (Two, is_CPP => False, Ahead => Whole, Tests => to_Header (Two).erring_Tests)),   "B_SIZE ");
      end;
   end seen_Errors_Test;



   procedure layout_Tests_Test
   --
   -- The names which the conditions of the parts within the braces of a structure, a union or
   -- a class test, as glibc's ieee754.h lays out its bit fields by '__BYTE_ORDER', and each two
   -- which such a condition compares with each other.
   --
   is
      Text : constant String :=   "struct S"                          & LF
                                & "{"                                 & LF
                                & "#if A_ORDER == A_LITTLE"           & LF     -- Of each, of a value too,
                                & "   int a;"                         & LF
                                & "#elif defined (B_FLAG)"            & LF     -- and of an '#elif', but 'defined',
                                & "   int b;"                         & LF
                                & "#endif"                            & LF
                                & "#if G_SIZE == 8"                   & LF     -- and a number.
                                & "   int g;"                         & LF
                                & "#elif (H_ONE!=H_TWO) && 0x1==I_ONE" & LF     -- Each two of a comparison of names,
                                & "   int h;"                         & LF
                                & "#endif"                            & LF
                                & "#if J_LEFT  ==  J_RIGHT"           & LF     -- by '!=' or '==', with blanks or none.
                                & "   int g;"                         & LF
                                & "#endif"                            & LF
                                & "   void f ()"                      & LF
                                & "   {"                              & LF
                                & "#ifdef C_BODY"                     & LF     -- Not of the body of a function,
                                & "      return;"                     & LF
                                & "#endif"                            & LF
                                & "   }"                              & LF
                                & "};"                                & LF
                                & "#if D_OUT"                         & LF     -- nor outside a structure,
                                & "int d;"                            & LF
                                & "#endif"                            & LF
                                & "union U"                           & LF
                                & "{"                                 & LF
                                & "#ifndef E_UNION"                   & LF     -- but within a union.
                                & "   int e;"                         & LF
                                & "#endif"                            & LF
                                & "};"                                & LF
                                & "enum K"                            & LF
                                & "{"                                 & LF
                                & "#ifdef F_ENUM"                     & LF     -- Nor of an enumeration.
                                & "   k,"                             & LF
                                & "#endif"                            & LF
                                & "};";
   begin
      check (Image (to_Header (Text).layout_Tests),   "A_LITTLE A_ORDER B_FLAG E_UNION G_SIZE H_ONE H_TWO I_ONE J_LEFT J_RIGHT ");
      check (Image (to_Header (Text).layout_Pairs),   "A_ORDER A_LITTLE H_ONE H_TWO J_LEFT J_RIGHT ");
   end layout_Tests_Test;



   procedure language_Includes_Test
   --
   -- An include within a part for C++ alone is doubtful, with the condition of that part, so
   -- that it is likely in C++, as Qt's qglobal.h includes qflags.h and the like within '#if
   -- defined(__cplusplus)', and with those of the parts around it; but an include of C++ there
   -- does not make the header one of C++.
   --
   is
      the_Header : constant Item := to_Header (  "#ifdef __cplusplus"                                  & LF & "#include ""a.hpp"""   & LF
                                               & "#endif"                                              & LF
                                               & "#if defined(__cplusplus) && __cplusplus > 201703L"   & LF
                                               & "#  if defined(__GNUC__) && __GNUC__ < 10"            & LF & "#define H 0"          & LF
                                               & "#  else"                                             & LF & "#include ""b.h"""     & LF
                                               & "#  endif"                                            & LF
                                               & "#endif"                                              & LF
                                               & "#if __cplusplus >= 201103L"                          & LF & "#include <string>"    & LF
                                               & "#endif"                                              & LF
                                               & "#ifdef __cplusplus"                                  & LF
                                               & "#  if X > 1"                                         & LF & "#include ""c.h"""     & LF
                                               & "#  endif"                                            & LF
                                               & "#endif");
      None : Definition_Map;
   begin
      assert (Natural (the_Header.Includes.Length) = 4,   "each include should be kept ... failed !");
      assert ((for all Each of the_Header.Includes => Each.is_Doubtful),   "each should be doubtful ... failed !");
      check (to_String (the_Header.Includes (1).value_Condition),   "defined (__cplusplus)");
      check (to_String (the_Header.Includes (2).value_Condition),   "(defined(__cplusplus) && __cplusplus > 201703L)");     -- As its '#else' is bare.
      check (to_String (the_Header.Includes (4).value_Condition),   "defined (__cplusplus) && (X > 1)");

      assert (    is_Likely (the_Header.Includes (1), None, is_CPP => True, Asking => Nothing, Includer => ""),    "a.hpp should be likely in C++ ... failed !");
      assert (not is_Likely (the_Header.Includes (1), None, is_CPP => False, Asking => Nothing, Includer => ""),   "but not in C ... failed !");
      assert (not is_Likely (the_Header.Includes (2), None, is_CPP => True, Asking => Nothing, Includer => ""),    "nor b.h, at swig4ada's own standard ... failed !");
      assert (not is_Likely (the_Header.Includes (4), None, is_CPP => True, Asking => Nothing, Includer => ""),    "nor c.h, where X may be anything ... failed !");
      assert (not the_Header.is_CPP,                                            "<string> there should not make it C++ ... failed !");
   end language_Includes_Test;



   procedure prior_Conditions_Test
   --
   -- The condition under which an include is within a part which is taken for one that
   -- swig4ada sees after others of its '#if', and whether swig4ada is sure to take it for
   -- false, by the values of the macros which are defined, as boost parser's tuple.hpp
   -- includes boost/hana.hpp in the '#else' of '#if BOOST_PARSER_USE_STD_TUPLE', which its
   -- config.hpp defines as 1.
   --
   is
      the_Header : constant Item := to_Header (  "#if STD_TUPLE"        & LF & "#include <tuple>"       & LF
                                               & "#else"                & LF & "#include ""hana.h"""    & LF
                                               & "#endif"               & LF
                                               & "#if LIMIT == 256"     & LF
                                               & "#else"                & LF
                                               & "#  ifdef A"           & LF
                                               & "#  else"              & LF & "#include ""b.h"""       & LF     -- Within two such parts, both.
                                               & "#  endif"             & LF
                                               & "#endif"               & LF
                                               & "#include ""c.h"""     & LF
                                               & "#ifndef G"            & LF & "#include ""g.h"""       & LF     -- Not one which has no part ahead.
                                               & "#endif");
      Values : Definition_Map;
   begin
      check (to_String (the_Header.Includes (1).prior_Condition),   "");
      check (to_String (the_Header.Includes (2).prior_Condition),   "!((STD_TUPLE))");
      check (to_String (the_Header.Includes (3).prior_Condition),   "!((LIMIT == 256)) && !(defined (A))");
      check (to_String (the_Header.Includes (4).prior_Condition),   "");
      check (to_String (the_Header.Includes (5).prior_Condition),   "");

      assert (not is_Unseen (the_Header.Includes (2), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "hana.h should be seen where STD_TUPLE may be anything ... failed !");

      Values.include ("STD_TUPLE", "STD_TUPLE 1");
      assert (    is_Unseen (the_Header.Includes (2), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "hana.h should not be seen where STD_TUPLE is 1 ... failed !");

      Values.include ("STD_TUPLE", "STD_TUPLE 0");
      assert (not is_Unseen (the_Header.Includes (2), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "hana.h should be seen where STD_TUPLE is 0 ... failed !");

      Values.include ("A", "A");
      assert (    is_Unseen (the_Header.Includes (3), Values, is_CPP => True, Asking => Nothing, Includer => ""),   "b.h should not be seen where A is defined ... failed !");
   end prior_Conditions_Test;



   procedure call_Tests_Test
   --
   -- Of each name which a condition calls with arguments, as boost asio's config.hpp calls the
   -- KERNEL_VERSION of <linux/version.h>, the names which such conditions test.
   --
   is
      Text : constant String :=   "#if LINUX_VERSION_CODE >= KERNEL_VERSION(2,5,45)"         & LF     -- Of a call, with the names of its condition,
                                & "#endif"                                                   & LF
                                & "#if FOO_CHECK (1, 2) || KERNEL_VERSION (3, 0, 0) > OTHER" & LF     -- each once,
                                & "#elif BAR (x)"                                            & LF     -- of an '#elif' too,
                                & "#endif"                                                   & LF
                                & "#if defined (A) && __has_include (<b/c.h>)"               & LF     -- but not 'defined' nor gcc's operators,
                                & "#endif"                                                   & LF
                                & "#if __has_builtin (__builtin_d) && E"                     & LF     -- nor what they ask of,
                                & "#endif"                                                   & LF
                                & "#define M(x) x"                                           & LF     -- nor outside a condition.
                                & "int f (int x) { return M (x); }";

      the_Header : constant Item := to_Header (Text);
      Result     : unbounded_String;
   begin
      for Each in the_Header.call_Tests.Iterate
      loop
         append (Result, Names_Maps.Key (Each) & "=" & Names_Maps.Element (Each) & "|");
      end loop;

      check (to_String (Result),   "BAR=BAR x |FOO_CHECK=FOO_CHECK KERNEL_VERSION OTHER |KERNEL_VERSION=KERNEL_VERSION LINUX_VERSION_CODE FOO_CHECK OTHER |");
   end call_Tests_Test;



   procedure clearing_Macros_Test
   --
   -- The fewest of the macros which clear an '#error', as those of the platform which gcc
   -- defines clear Qt's "Unable to determine byte order!", with those which their bodies name.
   --
   is
      Macros      : Definition_Map;
      Ahead       : constant Known_Macros := (is_Whole => True, others => <>);

      Text        : constant String :=   "#if defined (__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__" & LF & "#define LITTLE" & LF
                                       & "#elif defined (__BYTE_ORDER__) && __BYTE_ORDER__ == __ORDER_BIG_ENDIAN__"  & LF & "#define BIG"    & LF
                                       & "#else"                                                                      & LF & "#error ""Unable to determine byte order!""" & LF
                                       & "#endif"                                                                     & LF
                                       & "#ifdef __linux__"                                                           & LF & "int f (void);" & LF & "#endif" & LF
                                       & "#ifndef __GNUC__"                                                           & LF & "#error ""not gcc""" & LF & "#endif";

      every_Macro : Name_Set;


      function Image (Names : in Name_Set) return String
      is
         Result : unbounded_String;
      begin
         for Each of Names
         loop
            append (Result, Each & "|");
         end loop;

         return to_String (Result);
      end Image;

   begin
      Macros.include ("__BYTE_ORDER__",          "__BYTE_ORDER__ __ORDER_LITTLE_ENDIAN__");
      Macros.include ("__ORDER_LITTLE_ENDIAN__", "__ORDER_LITTLE_ENDIAN__ 1234");
      Macros.include ("__ORDER_BIG_ENDIAN__",    "__ORDER_BIG_ENDIAN__ 4321");
      Macros.include ("__linux__",               "__linux__ 1");

      for Each in Macros.iterate
      loop
         every_Macro.include (Definition_Maps.Key (Each));
      end loop;

      check (Image (with_Bodies (Name_Sets.to_Set ("__BYTE_ORDER__"), Macros)),   "__BYTE_ORDER__|__ORDER_LITTLE_ENDIAN__|");     -- With what its body names,
      check (Image (with_Bodies (Name_Sets.to_Set ("__linux__"),      Macros)),   "__linux__|");                                  -- where it names any.

      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => every_Macro, Given => Name_Sets.empty_Set)),
             "__BYTE_ORDER__|");                                                    -- Not those which it needs not, nor one which is not of the Macros.
      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => every_Macro, Given => Name_Sets.to_Set ("__BYTE_ORDER__"))),
             "");                                                                   -- None where the Given clear it already,
      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => Name_Sets.to_Set ("__linux__"), Given => Name_Sets.empty_Set)),
             "");                                                                   -- nor where they do not.
      check (Image (clearing_Macros ("#if !defined (__BYTE_ORDER__) || !defined (__linux__)" & LF & "#error ""both""" & LF & "#endif", False, Ahead, Macros,
                                     Candidates => Name_Sets.to_Set ("__linux__"), Given => Name_Sets.to_Set ("__BYTE_ORDER__"))),
             "__linux__|");                                                         -- Where they do with the Given.

      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => every_Macro, Given => Name_Sets.empty_Set, At_Line => 6)),
             "__BYTE_ORDER__|");                                                    -- Those of the '#error' of a line,
      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => every_Macro, Given => Name_Sets.empty_Set, At_Line => 12)),
             "");                                                                   -- none where they do not clear it,
      check (Image (clearing_Macros (Text, False, (others => <>), Macros, Candidates => every_Macro, Given => Name_Sets.empty_Set, At_Line => 6)),
             "__BYTE_ORDER__|");                                                    -- whether or not the Ahead are whole,
      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => every_Macro, Given => Name_Sets.empty_Set, At_Line => 9)),
             "");                                                                   -- nor where swig4ada does not see the line already,
      check (Image (clearing_Macros (Text, False, Ahead, Macros, Candidates => every_Macro, Given => Name_Sets.empty_Set, At_Line => 99)),
             "");                                                                   -- nor past the end.
   end clearing_Macros_Test;



   procedure Pasted_Test
   --
   -- with_Pasted takes the names which a '##' of a body begins, where they are at most 64, but
   -- those of a table which a number indexes in any case, and so those which a word of a body
   -- begins that a macro pastes, as boost's 'BOOST_PP_CAT (BOOST_PP_REPEAT_CHECK_, ...)'.
   --
   is
      Macros : Definition_Map;
   begin
      Macros.include ("P_CAT",       "P_CAT(a,b) P_CAT_I(a, b)");
      Macros.include ("P_CAT_I",     "P_CAT_I(a,b) a ## b");
      Macros.include ("P_WHILE",     "P_WHILE(n) P_WHILE_ ## n");
      Macros.include ("P_SIZE",      "P_SIZE(s) P_CAT (P_SIZE_, P_SIZE_0 s)");
      Macros.include ("P_WORDS",     "P_WORDS(w) P_WORD_ ## w");

      for Each in 0 .. 99
      loop
         declare
            Number : constant String := ada.Strings.fixed.trim (Each'Image, ada.Strings.Left);
         begin
            Macros.include ("P_WHILE_" & Number, "P_WHILE_" & Number & "(x) x");
            Macros.include ("P_WORD_A" & Number, "P_WORD_A" & Number & " 1");     -- Not a table of numbers.
         end;
      end loop;

      Macros.include ("P_SIZE_0",    "P_SIZE_0(_) P_SIZE_1");
      Macros.include ("P_SIZE_1",    "P_SIZE_1 1");
      Macros.include ("P_SIZE_NIL",  "P_SIZE_NIL 2");
      Macros.include ("P_CHECK",     "P_CHECK(n) P_CAT (P_WORD_, n)");     -- A family of more than 64 by a call.
      Macros.include ("P_BARE",      "P_BARE(n) P_CAT (__, n)");           -- Not one of no letter.
      Macros.include ("__P_ONE",     "__P_ONE 1");

      declare
         Result : constant Name_Set := with_Pasted (Name_Sets.to_Set ("P_WHILE"), Macros);
      begin
         assert (Natural (Result.Length) = 101,   "a table of 100 should be pasted ... failed !" & Result.Length'Image);
      end;

      check (Image (with_Pasted (Name_Sets.to_Set ("P_SIZE"),  Macros)),   "P_CAT P_CAT_I P_SIZE P_SIZE_0 P_SIZE_1 P_SIZE_NIL ");     -- The word which P_CAT pastes,
      check (Image (with_Pasted (Name_Sets.to_Set ("P_WORDS"), Macros)),   "P_WORDS ");                                                -- but not a family of more than 64 by a '##',

      check (Image (with_Pasted (Name_Sets.to_Set ("P_BARE"),  Macros)),   "P_BARE P_CAT P_CAT_I ");

      declare
         Result : constant Name_Set := with_Pasted (Name_Sets.to_Set ("P_CHECK"), Macros);
      begin
         assert (Natural (Result.Length) = 103,   "a family of 100 should be pasted by a call ... failed !" & Result.Length'Image);     -- though by a call.
      end;
   end Pasted_Test;



   procedure unseen_Parts_Test
   --
   -- Of each line, the part which swig4ada does not see that it is within, or may not see.
   --
   is
      Text   : constant String :=   "int a;"                    & LF     --  1
                                  & "#ifdef _WIN32"             & LF
                                  & "int w;"                    & LF
                                  & "#  if X \"                 & LF
                                  & "     || Y"                 & LF     --  5
                                  & "int x;"                    & LF
                                  & "#  endif"                  & LF
                                  & "#elif defined (B) \" & CR  & LF     -- Which goes on to the next line, as does one of a CR too.
                                  & "   && 1"                   & LF
                                  & "int b;"                    & LF     -- 10
                                  & "#else"                     & LF
                                  & "int p;"                    & LF
                                  & "#endif"                    & LF
                                  & "/* a"                      & LF
                                  & "   b */"                   & LF     -- 15
                                  & "#if 0"                     & LF
                                  & "/* c */ int c;"            & LF
                                  & "#endif"                    & LF
                                  & "#define V (1 << 62)"       & LF     -- Whose value is not worked out, as it is too large.
                                  & "#if V > 1"                 & LF     -- 20
                                  & "int v;"                    & LF
                                  & "#endif"                    & LF;
      Unseen : constant Unseen_Lines := unseen_Parts (Text, is_CPP => False, Ahead => (is_Whole => True, others => <>));


      function Image (Lines : in Unseen_Lines) return String
      is
         Result : unbounded_String;
      begin
         for Each in Lines'Range
         loop
            if Lines (Each).Part /= 0
            then
               append (Result, ada.Strings.fixed.trim (Each'Image, ada.Strings.Left) & ":" & ada.Strings.fixed.trim (Lines (Each).Part  'Image, ada.Strings.Left)
                                                                             & "/" & ada.Strings.fixed.trim (Lines (Each).Opened'Image, ada.Strings.Left) & " ");
            end if;
         end loop;

         return to_String (Result);
      end Image;

   begin
      check (Unseen'Length'Image, " 23");
      check (Image (Unseen), "3:2/2 4:2/2 5:2/2 6:2/2 7:2/2 10:8/2 17:16/16 ");     -- Not the directives of the part, nor a line which goes on from one of them,
                                                                                    -- nor a part which may be seen,
      check (Image (doubtful_Parts (Text, is_CPP => False, Ahead => (is_Whole => True, others => <>))),
             "3:2/2 4:2/2 5:2/2 6:2/2 7:2/2 10:8/2 17:16/16 21:20/20 ");                  -- but for doubtful_Parts.
   end unseen_Parts_Test;



   procedure defined_Names_Test
   is
   begin
      check (Image (defined_Names (  "#define A 1"           & LF
                                   & "#  define B(x) x"      & LF
                                   & "# define" & HT & "C"   & LF
                                   & "%define D %enddef"     & LF
                                   & "#undef E"              & LF
                                   & "#definex F"            & LF
                                   & "#define"               & LF
                                   & "int G;"                & LF
                                   & "// #define H"          & LF     -- Not of a line of a directive,
                                   & "/*"                    & LF     -- though within a comment, it is.
                                   & "#define I"             & LF
                                   & "*/")),
             "A B C D I ");
   end defined_Names_Test;



   procedure is_Guarded_Test
   is
      Guard : constant String := "#ifndef G_H" & LF & "#define G_H" & LF & "int g;" & LF & "#endif" & LF;
   begin
      assert (    is_Guarded (Guard),                                                    "an '#ifndef' guard should be one ... failed !");
      assert (    is_Guarded ("/* G */" & LF & Guard & "// end" & LF),                    "with comments around ... failed !");
      assert (    is_Guarded ("#pragma once" & LF & "int g;"),                            "'#pragma once' should be one ... failed !");
      assert (    is_Guarded ("#if ! defined ( G_H )" & LF & "# define G_H 1" & LF
                              & "#if X" & LF & "int x;" & LF & "#endif" & LF & "#endif"),  "an '#if !defined', with a part within ... failed !");
      assert (    is_Guarded (  "#if !defined (IN) && !defined (BUILD)" & LF & "#error ""in""" & LF & "#endif" & LF     -- As GTK 3's.
                              & Guard),                                                    "an '#error' ahead of it should not count ... failed !");
      assert (not is_Guarded ("#ifndef IN" & LF & "#error ""in""" & LF & "#endif" & LF & "int g;"),     -- As NVTX's nvtxImpl*_v3.h.
                                                                                           "an '#ifndef' of an '#error' should not be one ... failed !");
      assert (not is_Guarded (Guard & "#define AFTER"),                                    "nor one with a directive after its end ... failed !");
      assert (not is_Guarded ("#ifndef G_H" & LF & "#define G_HX" & LF & "#endif"),        "nor one which defines another ... failed !");
      assert (not is_Guarded ("#ifndef G_H" & LF & "#define G_H" & LF & "#else" & LF & "int h;" & LF & "#endif"),
                                                                                           "nor one with an '#else' ... failed !");
      assert (not is_Guarded ("int g;"),                                                   "nor a header without one ... failed !");
   end is_Guarded_Test;



   procedure own_Undefined_Test
   --
   -- A macro which swig4ada defines of itself is not defined where the macros ahead undefine it.
   --
   is
      Text  : constant String :=   "#ifdef SWIG" & LF & "#error ""ifdef""" & LF & "#endif" & LF
                                 & "#if SWIG"    & LF & "#error ""if"""    & LF & "#endif" & LF
                                 & "#ifndef SWIG" & LF & "int f (void);" & LF & "#endif";
      Unset : Known_Macros;
   begin
      assert (seen_Errors (Text, is_CPP => False, Ahead => Unset) = 2,   "swig4ada should see both, as it defines SWIG ... failed !");
      assert (ada.Strings.fixed.Index (as_Seen (Text, is_CPP => False, Ahead => Unset), "int f") = 0,   "and not the function ... failed !");

      Unset.Undefined.include ("SWIG");

      assert (seen_Errors (Text, is_CPP => False, Ahead => Unset) = 0,   "but neither where it is undefined ahead ... failed !");
      assert (ada.Strings.fixed.Index (as_Seen (Text, is_CPP => False, Ahead => Unset), "int f") /= 0,   "and the function ... failed !");
      assert (is_Own ("SWIG") and then not is_Own ("SWIGX"),   "SWIG should be swig4ada's own ... failed !");
   end own_Undefined_Test;



   function test_Library (Names       : in Name_Set;
                          CPP_Version : in Positive;
                          Folders     : in Name_Set) return Library_Map
   --
   -- Stands in for Compiler.library_Macros: <iterator> is of the library, and defines
   -- __cpp_lib_concepts from C++20, and __cpp_lib_ranges, as do <ranges>, but none where a folder
   -- of '-I' has it; and <vector> defines its guard, _GLIBCXX_VECTOR, as swig4ada does since
   -- 47c0f533.
   --
   is
      Result : Library_Map;
      Macros : Definition_Map;
      Guard  : Definition_Map;
   begin
      Guard.insert ("_GLIBCXX_VECTOR", "_GLIBCXX_VECTOR 1");

      if CPP_Version >= 202002
      then
         Macros.insert ("__cpp_lib_concepts", "__cpp_lib_concepts 202002L");
      end if;

      Macros.insert ("__cpp_lib_ranges", "__cpp_lib_ranges 202110L");

      for Each of Names
      loop
         if Each in "iterator" | "ranges"
         then
            Result.insert (Each, (if Folders.contains ("/own") then Definition_Maps.empty_Map else Macros));

         elsif Each = "vector"
         then
            Result.insert (Each, Guard);
         end if;
      end loop;

      return Result;
   end test_Library;



   procedure Library_Test
   --
   -- Where swig4ada is given '-compiler-macros', in C++, an '#include' of a header of the
   -- compiler's C++ library which it sees defines the macros which g++ has once it has read that
   -- header, as swig4ada does since a8b67151, but those which are defined already, and
   -- '__has_include' of such a header is true. A function stands in for Compiler.library_Macros.
   --
   is
      Text : constant String :=   "#include <iterator>"                                             & LF
                                & "#if defined (__cpp_lib_concepts) && __cpp_lib_concepts >= 202002L" & LF
                                & "int with_concepts;"                                              & LF
                                & "#else"                                                           & LF
                                & "int without_concepts;"                                           & LF
                                & "#endif"                                                          & LF
                                & "#if __has_include (<iterator>)"                                  & LF
                                & "int has_iterator;"                                               & LF
                                & "#endif"                                                          & LF
                                & "#if __has_include (<elsewhere.h>)"                               & LF
                                & "int has_elsewhere;"                                              & LF
                                & "#endif";
      Ahead : Known_Macros := (is_Whole => True, CPP_Version => 202002, Library => test_Library'Access, others => <>);


      function sees (Name : in String;   Text   : in String       := Library_Test.Text;
                                         is_CPP : in Boolean      := True;
                                         Known  : in Known_Macros := Ahead) return Boolean
      is (ada.Strings.fixed.Index (as_Seen (Text, is_CPP, Known), Name) /= 0);

   begin
      assert (not sees ("with_concepts") and then sees ("without_concepts"),   "without __GNUC__, swig4ada should define none ... failed !");
      assert (not sees ("has_iterator"),                                       "nor take <iterator> for one which is there ... failed !");

      Ahead.Predefined.insert ("__GNUC__", "__GNUC__ 16");     -- As '-compiler-macros' defines it.
      Ahead.Names     .insert ("__GNUC__");

      assert (sees ("with_concepts") and then not sees ("without_concepts"),   "with it, <iterator> should define __cpp_lib_concepts ... failed !");
      assert (sees ("has_iterator") and then not sees ("has_elsewhere"),       "and be there, unlike elsewhere.h ... failed !");
      assert (not sees ("with_concepts", is_CPP => False),                     "but not in C ... failed !");

      declare
         Older : Known_Macros := Ahead;
      begin
         Older.Predefined.insert ("__cpp_lib_concepts", "__cpp_lib_concepts 201907L");     -- As swig4ada leaves one which is defined already.
         assert (not sees ("with_concepts", Known => Older),                   "one defined already should be left as it was ... failed !");

         Older := Ahead;
         Older.CPP_Version := 201703;
         assert (not sees ("with_concepts", Known => Older),                   "the macros should be those of the standard ... failed !");

         Older := Ahead;
         Older.Folders.insert ("/own");
         assert (not sees ("with_concepts", Known => Older),                   "nor where a folder of -I has the header ... failed !");

         Older := Ahead;
         Older.Taken_away.insert ("__cpp_lib_concepts");     -- As '-U__cpp_lib_concepts' takes it away, since swig4ada fb7e21e0.
         assert (not sees ("with_concepts", Known => Older),                   "nor one which '-U' takes away ... failed !");
         assert (Image (library_Names (to_Header (Text), Text, Older)) = "__cpp_lib_ranges ",
                 "which the includes then do not define for the headers after it ... failed !");
      end;

      assert (not sees ("with_concepts", "#if 0" & LF & "#include <iterator>" & LF & "#endif" & LF
                                       & "#ifdef __cpp_lib_concepts"         & LF & "int with_concepts;" & LF & "#endif"),
              "an include which swig4ada does not see should define none ... failed !");
      assert (not sees ("with_concepts", "#include ""iterator""" & LF
                                       & "#ifdef __cpp_lib_concepts"         & LF & "int with_concepts;" & LF & "#endif"),
              "nor a quoted one ... failed !");
      assert (sees ("with_concepts", "#define LIST <ranges>"   & LF & "#include LIST" & LF
                                   & "#ifdef __cpp_lib_concepts"             & LF & "int with_concepts;" & LF & "#endif"),
              "but a computed one should ... failed !");
      assert (sees ("with_vector", "#include <vector>"          & LF
                                 & "#ifdef _GLIBCXX_VECTOR"       & LF & "int with_vector;" & LF & "#endif"),
              "and one of the library's own, as the guard of <vector>, which a header may test ... failed !");

      declare
         Maybe : Known_Macros := Ahead;
      begin
         Maybe.Names.insert ("MAYBE");

         declare
            Lines : constant Unseen_Lines := doubtful_Parts ("#ifdef MAYBE"              & LF & "#include <iterator>" & LF & "#endif" & LF
                                                             & "#ifdef __cpp_lib_concepts" & LF & "int maybe;"          & LF & "#endif",
                                                             is_CPP => True,
                                                             Ahead  => Maybe);
         begin
            assert (Lines (5).Part = 4 and then unseen_Parts (  "#ifdef MAYBE"              & LF & "#include <iterator>" & LF & "#endif" & LF
                                                              & "#ifdef __cpp_lib_concepts" & LF & "int maybe;"          & LF & "#endif",
                                                              is_CPP => True,
                                                              Ahead  => Maybe) (5).Part = 0,
                    "one which may be seen should leave the macros doubtful ... failed !");
         end;
      end;

      assert (Image (library_Names (to_Header (Text), Text, Ahead)) = "__cpp_lib_concepts __cpp_lib_ranges ",   "its includes may define those of <iterator> for the headers after it ... failed !");
      Ahead.Library := null;
      assert (library_Names (to_Header (Text), Text, Ahead).is_Empty,                                    "and none without the library ... failed !");
   end Library_Test;



   old_Tool : Boolean := False;     -- Whether test_Queries stands in for a swig4ada which knows not the operators,
   Asked    : Name_Set;             -- and the questions which it was asked.


   function test_Queries (Questions : in Name_Set;   is_CPP : in Boolean;   Version : in Natural) return Answer_Map
   --
   -- Stands in for Compiler.query_Answers: swig4ada knows the operators, but where old_Tool, and
   -- has '[[nodiscard]]' in C++ from C++17, of 201907 from C++20, and '__builtin_expect'.
   --
   is
      Result : Answer_Map;
   begin
      for Each of Questions
      loop
         Asked.include (Each);

         Result.insert (Each, (if    Each = "defined (__has_include)"           then (if old_Tool then 0 else 1)
                               elsif Each = "__has_cpp_attribute (nodiscard)"  then (if    not is_CPP or else Version < 201703 then 0
                                                                                     elsif Version >= 202002                  then 201907
                                                                                     else                                          201603)
                               elsif Each = "__has_builtin (__builtin_expect)" then 1
                               else                                                 0));
      end loop;

      return Result;
   end test_Queries;



   procedure Queries_Test
   --
   -- The operators by which a header asks the compiler what it has are defined, as swig4ada
   -- defines them since 54040ba4: those of the standards always, gcc's own where '__GNUC__' is;
   -- and each gives what swig4ada answers, as a function which stands in for
   -- Compiler.query_Answers tells; '__has_include' whether a file of the name is beside the
   -- header or in the folders of '-I'. A function stands in for Compiler.library_Macros too.
   --
   is
      Text : constant String :=   "#ifdef __has_include"                                & LF
                                & "int has_include;"                                    & LF
                                & "#endif"                                              & LF
                                & "#if defined (__has_builtin)"                         & LF
                                & "int has_builtin;"                                    & LF
                                & "#endif"                                              & LF
                                & "#if __has_cpp_attribute (nodiscard) >= 201907L"      & LF
                                & "int nodiscard_20;"                                   & LF
                                & "#elif __has_cpp_attribute (nodiscard)"               & LF
                                & "int nodiscard_17;"                                   & LF
                                & "#endif"                                              & LF
                                & "#if __has_builtin (__builtin_expect)"                & LF
                                & "int has_expect;"                                     & LF
                                & "#endif"                                              & LF
                                & "#if __has_attribute (x, y)"                          & LF
                                & "int malformed;"                                      & LF
                                & "#endif"                                              & LF
                                & "#ifdef __has_embed"                                  & LF
                                & "int has_embed;"                                      & LF
                                & "#endif"                                              & LF
                                & "#if __has_cpp_attribute (gnu :: cold)"               & LF
                                & "int cold;"                                           & LF
                                & "#endif";
      Ahead : Known_Macros := (is_Whole => True, CPP_Version => 202002, Queries => test_Queries'Access, others => <>);


      function sees (Name : in String;   Text   : in String       := Queries_Test.Text;
                                         is_CPP : in Boolean      := True;
                                         Known  : in Known_Macros := Ahead) return Boolean
      is (ada.Strings.fixed.Index (as_Seen (Text, is_CPP, Known), "int " & Name & ";") /= 0);     -- Not the name in a condition.


      function may_See (Name : in String;   Text  : in String;
                                            Known : in Known_Macros := Ahead) return Boolean
      --
      -- Whether the part of the line which has the Name may be seen, and may not.
      --
      is
         Line : constant Positive := ada.Strings.fixed.Count (Text (Text'First .. ada.Strings.fixed.Index (Text, "int " & Name & ";")), [1 => LF]) + 1;
      begin
         return         unseen_Parts   (Text, is_CPP => True, Ahead => Known) (Line).Part =  0
                and then doubtful_Parts (Text, is_CPP => True, Ahead => Known) (Line).Part /= 0;
      end may_See;

   begin
      declare
         None : Known_Macros := Ahead;
      begin
         None.Queries := null;
         assert (not sees ("has_include", Known => None),                       "without the queries, the operators should be undefined ... failed !");

         old_Tool := True;
         assert (not sees ("has_include"),                                       "as of a swig4ada which knows them not ... failed !");
         old_Tool := False;
      end;

      assert (sees ("has_include") and then not sees ("has_builtin"),           "__has_include should be defined, and gcc's own not without __GNUC__ ... failed !");
      assert (sees ("nodiscard_20") and then not sees ("nodiscard_17"),         "__has_cpp_attribute should give swig4ada's answer ... failed !");
      assert (not sees ("has_expect"),                                          "and __has_builtin none without __GNUC__ ... failed !");
      assert (Asked.contains ("__has_cpp_attribute (gnu::cold)"),               "a question should be asked without its blanks ... failed !");

      Ahead.Predefined.insert ("__GNUC__", "__GNUC__ 16");     -- As '-compiler-macros' defines it.
      Ahead.Names     .insert ("__GNUC__");

      assert (sees ("has_builtin") and then sees ("has_expect"),                "with __GNUC__, gcc's own should be defined ... failed !");
      assert (not sees ("malformed") and then not sees ("has_embed"),           "but not a question of another form, nor __has_embed ... failed !");
      assert (not sees ("cold"),                                                "and give 0 where swig4ada does ... failed !");

      declare
         Older : Known_Macros := Ahead;
      begin
         Older.CPP_Version := 201703;
         assert (sees ("nodiscard_17", Known => Older) and then not sees ("nodiscard_20", Known => Older),   "the answer should be of the standard ... failed !");
      end;

      assert (not sees ("undone", "#undef __has_include" & LF & "#ifdef __has_include" & LF & "int undone;" & LF & "#endif"),
              "an #undef should take an operator away ... failed !");
      assert (sees ("expanded", "#define ATTR nodiscard" & LF & "#if __has_cpp_attribute (ATTR)" & LF & "int expanded;" & LF & "#endif"),
              "a macro which the header defines should be expanded in a question ... failed !");

      declare
         Maybe : Known_Macros := Ahead;
      begin
         Maybe.Names.insert ("MAYBE");
         assert (may_See ("maybe", "#if __has_cpp_attribute (MAYBE)" & LF & "int maybe;" & LF & "#endif", Known => Maybe),
                 "and one which may be defined should leave the answer unknown ... failed !");
      end;

      make_scratch_Folder;
      swig4ada_GUI.text_File.save (scratch_Folder & "/near.h", "" & LF);

      declare
         Includes : constant String :=   "#if __has_include (""near.h"")"    & LF
                                       & "int has_near;"                     & LF
                                       & "#endif"                            & LF
                                       & "#if __has_include (<far.h>)"       & LF
                                       & "int has_far;"                      & LF
                                       & "#endif"                            & LF
                                       & "#if __has_include_next (<near.h>)" & LF
                                       & "int next_near;"                    & LF
                                       & "#endif";
         Home     : constant Known_Macros := at_Home (Ahead, scratch_Folder & "/a.h");
         Given    :          Known_Macros := Ahead;
      begin
         assert (sees ("has_near", Includes, Known => Home) and then not sees ("has_far", Includes, Known => Home),   "__has_include should find a file beside the header ... failed !");
         assert (may_See ("next_near", Includes, Known => Home),                                                       "and __has_include_next leave one found unknown ... failed !");
         assert (may_See ("has_far", Includes),                                                                         "where its folder is not known, one not found should be unknown ... failed !");

         Given.Folders.insert (scratch_Folder);
         Given.Home := to_unbounded_String ("/");
         assert (sees ("has_near", Includes, Known => Given) and then not sees ("has_far", Includes, Known => Given),  "a folder of -I should be looked in ... failed !");
      end;

      declare
         Library : Known_Macros := at_Home (Ahead, scratch_Folder & "/a.h");
         Quoted  : constant String := "#include ""iterator""" & LF & "#ifdef __cpp_lib_concepts" & LF & "int with_concepts;" & LF & "#endif";
      begin
         Library.Library := test_Library'Access;
         assert (sees ("has_quoted", "#if __has_include (""iterator"")" & LF & "int has_quoted;" & LF & "#endif", Known => Library),
                 "a quoted name of the C++ library should be there ... failed !");
         assert (sees ("with_concepts", Quoted, Known => Library),   "and its include define its macros where no file of it is beside the header ... failed !");

         swig4ada_GUI.text_File.save (scratch_Folder & "/iterator", "" & LF);
         assert (not sees ("with_concepts", Quoted, Known => Library),   "but not where one is ... failed !");

         assert (asks_Home (to_Header (Quoted), Library) and then not asks_Home (to_Header (Quoted), Ahead),
                 "a header which includes a quoted name should ask its folder where the library is on ... failed !");
      end;

      assert (asks_Home (to_Header ("#if __has_include (<x.h>)" & LF & "#endif"),      Ahead)
              and then asks_Home (to_Header ("#if __has_include_next (<x.h>)" & LF & "#endif"), Ahead)
              and then not asks_Home (to_Header ("#if __has_cpp_attribute (nodiscard)" & LF & "#endif" & LF & "#include <x.h>"), Ahead),
              "only one which asks __has_include or __has_include_next should ... failed !");

      rid_scratch_Folder;
   end Queries_Test;



   procedure Operators_Weighed_Test
   --
   -- An include within a part whose condition asks the compiler what it has, by an operator,
   -- is likely, or unseen, as swig4ada answers it, where the Asking have what answers it, at the
   -- Home of the includer (is_Likely, is_Unseen): leancrypto's lc_kyber.h includes each of its
   -- variants within '#if __has_include("lc_kyber_1024.h")'. A function stands in for
   -- Compiler.query_Answers.
   --
   is
      the_Header : constant Item := to_Header (  "#if __has_include (""near.h"")"                 & LF & "#include ""near.h"""      & LF     -- 1
                                               & "#endif"                                         & LF
                                               & "#if __has_include (""far.h"")"                  & LF & "#include ""far.h"""       & LF     -- 2
                                               & "#else"                                          & LF & "#include ""instead.h"""   & LF     -- 3
                                               & "#endif"                                         & LF
                                               & "#if __has_include (""near.h"")"                 & LF & "#include ""x.h"""         & LF     -- 4
                                               & "#else"                                          & LF & "#include ""fallback.h"""  & LF     -- 5
                                               & "#endif"                                         & LF
                                               & "#if __has_include (<iterator>)"                 & LF & "#include ""ranges.h"""    & LF     -- 6
                                               & "#endif"                                         & LF
                                               & "#if defined (A) && __has_include (""near.h"")"  & LF & "#include ""a.h"""         & LF     -- 7
                                               & "#endif"                                         & LF
                                               & "#if __has_include (<lib/y.h>)"                  & LF & "#include <lib/y.h>"       & LF     -- 8
                                               & "#endif");
      Values   : Definition_Map;
      Asking   : Known_Macros    := (CPP_Version => 202002, Queries => test_Queries'Access, others => <>);
      Includer : constant String := scratch_Folder & "/a.h";


      function Likely (Number : in Positive;   Known : in Known_Macros := Asking;   From : in String := Includer) return Boolean
      is (is_Likely (the_Header.Includes (Number), Values, is_CPP => True, Asking => Known, Includer => From));

      function Unseen (Number : in Positive;   Known : in Known_Macros := Asking;   From : in String := Includer) return Boolean
      is (is_Unseen (the_Header.Includes (Number), Values, is_CPP => True, Asking => Known, Includer => From));

   begin
      make_scratch_Folder;
      swig4ada_GUI.text_File.save (scratch_Folder & "/near.h", "" & LF);
      ada.Directories.create_Path (scratch_Folder & "/inc/lib");
      swig4ada_GUI.text_File.save (scratch_Folder & "/inc/lib/y.h", "" & LF);

      assert (    Likely (1),                         "near.h, beside the includer, should be likely ... failed !");
      assert (not Likely (2),                         "far.h, which is nowhere, should not be ... failed !");
      check  (to_String (the_Header.Includes (3).prior_Condition), "!((__has_include (""far.h"")))");     -- Which an '#else' has alone, as it is taken for seen.
      assert (not Unseen (3),                         "nor should its #else be unseen ... failed !");
      assert (    Unseen (5),                         "but that of near.h should be ... failed !");
      assert (not Likely (7),                         "a part which needs A too should not be likely ... failed !");

      assert (not Likely (1, Known => Nothing),       "without what answers it, near.h should not be likely ... failed !");
      assert (not Unseen (5, Known => Nothing),       "nor the #else unseen ... failed !");
      assert (not Likely (1, From  => ""),            "nor with no includer, whose folder is not known ... failed !");

      Asking.Library := test_Library'Access;
      assert (not Likely (6),                         "<iterator> should not be found without __GNUC__ ... failed !");
      Asking.Predefined.include ("__GNUC__", "__GNUC__ 16");     -- As '-compiler-macros' defines it.
      assert (    Likely (6),                         "but with it, as a header of the C++ library ... failed !");

      assert (not Likely (8),                         "lib/y.h should not be found without its folder ... failed !");
      Asking.Folders.include (scratch_Folder & "/inc");
      assert (    Likely (8),                         "but in that of '-I' ... failed !");
   end Operators_Weighed_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Header Tests");

      Framework.add_test_Routine (T, Includes_Test         'Access, "Includes Test");
      Framework.add_test_Routine (T, doubtful_Includes_Test'Access, "doubtful Includes Test");
      Framework.add_test_Routine (T, late_Includes_Test    'Access, "late Includes Test");
      Framework.add_test_Routine (T, in_Declaration_Test   'Access, "in Declaration Test");
      Framework.add_test_Routine (T, CPP_Test              'Access, "C++ Test");
      Framework.add_test_Routine (T, Names_Test            'Access, "Names Test");
      Framework.add_test_Routine (T, Structures_Test       'Access, "Structures Test");
      Framework.add_test_Routine (T, Enumerations_Test     'Access, "Enumerations Test");
      Framework.add_test_Routine (T, needed_Macros_Test    'Access, "needed Macros Test");
      Framework.add_test_Routine (T, sure_Macros_Test      'Access, "sure Macros Test");
      Framework.add_test_Routine (T, value_Conditions_Test 'Access, "value Conditions Test");
      Framework.add_test_Routine (T, given_Macros_Test     'Access, "given Macros Test");
      Framework.add_test_Routine (T, deciding_Names_Test   'Access, "deciding Names Test");
      Framework.add_test_Routine (T, bare_Test             'Access, "bare Test");
      Framework.add_test_Routine (T, Macros_Test           'Access, "Macros Test");
      Framework.add_test_Routine (T, Comments_Test         'Access, "Comments Test");
      Framework.add_test_Routine (T, Seen_Test             'Access, "Seen Test");
      Framework.add_test_Routine (T, defined_Names_Test    'Access, "defined Names Test");
      Framework.add_test_Routine (T, is_Guarded_Test       'Access, "is Guarded Test");
      Framework.add_test_Routine (T, own_Undefined_Test    'Access, "own Undefined Test");
      Framework.add_test_Routine (T, unseen_Parts_Test     'Access, "unseen Parts Test");
      Framework.add_test_Routine (T, seen_Errors_Test      'Access, "seen Errors Test");
      Framework.add_test_Routine (T, clearing_Macros_Test  'Access, "clearing Macros Test");
      Framework.add_test_Routine (T, Pasted_Test           'Access, "Pasted Test");
      Framework.add_test_Routine (T, layout_Tests_Test     'Access, "layout Tests Test");
      Framework.add_test_Routine (T, call_Tests_Test       'Access, "call Tests Test");
      Framework.add_test_Routine (T, language_Includes_Test 'Access, "language Includes Test");
      Framework.add_test_Routine (T, prior_Conditions_Test 'Access, "prior Conditions Test");
      Framework.add_test_Routine (T, odd_Names_Test        'Access, "odd Names Test");
      Framework.add_test_Routine (T, called_Names_Test     'Access, "called Names Test");
      Framework.add_test_Routine (T, attribute_Names_Test  'Access, "attribute Names Test");
      Framework.add_test_Routine (T, declaring_Definition_Test'Access, "declaring Definition Test");
      Framework.add_test_Routine (T, Library_Test          'Access, "Library Test");
      Framework.add_test_Routine (T, Queries_Test          'Access, "Queries Test");
      Framework.add_test_Routine (T, Operators_Weighed_Test'Access, "Operators Weighed Test");
   end initialize;


end swig4ada_GUI_Tests.Header;
