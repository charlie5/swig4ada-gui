with
     swig4ada_GUI.Coverage,
     swig4ada_GUI.Declaration,
     swig4ada_GUI.Directive,
     swig4ada_GUI.Header,
     swig4ada_GUI.Macro,

     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Coverage
is
   use
        Ahven,
        swig4ada_GUI.Coverage,
        ada.Strings.unbounded;

   LF : constant String := [1 => ada.Characters.latin_1.LF];


   procedure check (Actual : in String;   Expected : in String)
   is
   begin
      assert (Actual = Expected,   "'" & Actual & "' should be '" & Expected & "' ... failed !");
   end check;



   procedure Binding_Test
   --
   -- A function is bound by a call of the wrapper, a variable by an import of a spec, and a
   -- constant by a declaration of one.
   --
   is
      use swig4ada_GUI.Declaration;

      Wrapper : constant String :=   "/* Calls each function of the header: gone is not, nor is the_gone (). */"         & LF
                                   & "// Nor line_gone ()."                                                                 & LF
                                   & "  SWIG_Error (""string_gone (\"" in a string"");"                                    & LF
                                   & "  c = '\''; d = '('; #error don't (one) on a line"                                   & LF
                                   & "  after_quote (1);"                                                                   & LF
                                   & "  SWIG_Error (""say \"" after_escape (x)"");"                                         & LF
                                   & "  tabbed" & ada.Characters.latin_1.HT & "(1);"                                        & LF
                                   & "  _private (2);"                                                                      & LF
                                   & "  result = (struct fann *)fann_create_standard(arg1,arg2);"                         & LF
                                   & "  result = (int)geo::make(arg1);"                                                     & LF
                                   & "  outer::inner::deep (arg1);"                                                         & LF
                                   & "  plain ();"                                                                          & LF
                                   & "  ::global(1);"                                                                       & LF
                                   & "  xfree(p); arg1->scale(2); obj.size ();"                                             & LF
                                   & "  tail (";

      Spec    : constant String :=   "package m is"                                                                         & LF
                                   & "   LIMIT : constant  := 10;"                                                          & LF
                                   & "   the_null : constant  := 0;"                                                        & LF
                                   & "   FLAC_a_VERSION : aliased constant interfaces.c.strings.chars_ptr := x;"            & LF
                                   & "   cv : constant := 4;"                                                               & LF
                                   & "   procedure f (x : in constant_Thing);"                                              & LF
                                   & "   pragma import (C, sqlite3_version, ""sqlite3_version"");"                          & LF
                                   & "   pragma Import (CPP, nk, ""_ZN2ns2nkE"");"                                          & LF
                                   & "   pragma import (C, cvar,"                                                           & LF
                                   & "                  ""cvar"");"                                                       & LF
                                   & "   pragma Import (C, nothing);"                                                       & LF
                                   & "   held : aliased C.int"                                                              & LF     -- Imported by an aspect,
                                   & "     with Import, Convention => CPP, External_Name => ""_ZN2ns4heldE"";"              & LF
                                   & "   sent : aliased C.int with Export, Convention => C, External_Name => ""sent"";"     & LF     -- not exported.
                                   & "   pragma Import (CPP, title, ""_Z5titleB5cxx11"");"                                  & LF     -- With an ABI tag, of a 'std::string',
                                   & "   pragma Import (CPP, name, ""_ZN2ns4nameB5cxx11E"");"                               & LF     -- of a scope too,
                                   & "   pragma Import (CPP, two, ""_ZN2ns3twoB1aB1bE"");"                                  & LF     -- of two tags,
                                   & "   pragma Import (CPP, fn, ""_Z2fnB5cxx11v"");"                                       & LF     -- but not of a function,
                                   & "   pragma Import (CPP, bad, ""_Z3badB9cxx"");"                                        & LF     -- nor one cut short.
                                   & "   type anonymous_enum_1 is (   GMP_ERROR_NONE,"                                      & LF     -- Of an enumeration with no name,
                                   & "   GMP_ERROR_ONE," & ada.Characters.latin_1.HT                                       & LF
                                   & "   the_end);"                                                                         & LF
                                   & "   for anonymous_enum_1 use (   in_clause => 0);"                                     & LF
                                   & "   type Item (union_Variant : Item_variant := Item_variant'First) is"                & LF
                                   & "   type arr is array (1 .. 2) of element;"                                            & LF
                                   & "   TYPE Upper IS (upper_literal);"                                                    & LF
                                   & "   type none is ();"                                                                  & LF
                                   & "   function one return Integer is (only_one);"                                        & LF
                                   & "end m;"                                                                               & LF;

      Other   : constant String :=   "package m.other is"                                                                   & LF
                                   & "   pragma import (C, total, ""total"");"                                              & LF
                                   & "   pragma import (C, unended, ""unended"")";

      the_Binding : constant Binding := to_Binding (Wrapper, [Spec, Other]);


      procedure check (Name : in String;   Kind     : in swig4ada_GUI.Declaration.Kind;
                                           Expected : in Boolean)
      is
      begin
         assert (is_Bound (the_Binding, Name, Kind) = Expected,   Name & " is" & (if Expected then " not" else "") & " bound ... failed !");
      end check;

   begin
      check ("fann_create_standard", Functions, True);
      check ("fann_create",          Functions, False);     -- Of a name which but begins another.
      check ("geo::make",            Functions, True);
      check ("make",                 Functions, False);     -- Of another scope.
      check ("inner::deep",          Functions, True);      -- With an outer scope which the header did not show,
      check ("outer::inner::deep",   Functions, True);
      check ("deep",                 Functions, False);     -- but not with none.
      check ("plain",                Functions, True);
      check ("global",               Functions, True);
      check ("tail",                 Functions, True);
      check ("gone",                 Functions, False);     -- Not called,
      check ("the_gone",             Functions, False);     -- nor in comments,
      check ("line_gone",            Functions, False);
      check ("string_gone",          Functions, False);     -- nor in strings, or a character,
      check ("SWIG_Error",           Functions, True);
      check ("one",                  Functions, False);
      check ("after_quote",          Functions, True);
      check ("after_escape",         Functions, False);     -- which an escaped quote does not end.
      check ("tabbed",               Functions, True);
      check ("_private",             Functions, True);
      check ("private",              Functions, False);
      check ("free",                 Functions, False);     -- nor but within a word,
      check ("scale",                Functions, False);     -- nor of a member.
      check ("size",                 Functions, False);
      check ("LIMIT",                Functions, False);

      check ("LIMIT",                Constants, True);
      check ("null",                 Constants, True);      -- As swig4ada names it the_null,
      check ("FLAC__VERSION",        Constants, True);      -- and FLAC_a_VERSION.
      check ("cv",                   Variables, True);      -- What swig4ada makes a constant.
      check ("f",                    Constants, False);
      check ("x",                    Constants, False);
      check ("sqlite3_version",      Variables, True);
      check ("sqlite3_version",      Constants, True);
      check ("ns::nk",               Variables, True);      -- By its symbol,
      check ("nk",                   Variables, False);
      check ("other::nk",            Variables, False);
      check ("ns::cvar",             Variables, True);      -- or by its name alone, as of 'extern "C"'.
      check ("ns::held",             Variables, True);      -- By an aspect.
      check ("sent",                 Variables, False);
      check ("title",                Variables, True);      -- Less its ABI tag,
      check ("ns::name",             Variables, True);
      check ("name",                 Variables, False);
      check ("ns::two",              Variables, True);
      check ("fn",                   Variables, False);
      check ("bad",                  Variables, False);
      check ("total",                Variables, True);      -- Of any spec.
      check ("nothing",              Variables, False);
      check ("unended",              Variables, False);
      check ("plain",                Variables, False);

      check ("GMP_ERROR_NONE",       Constants, True);      -- The literals of an enumeration,
      check ("GMP_ERROR_ONE",        Constants, True);
      check ("end",                  Constants, True);      -- as swig4ada names them,
      check ("upper_literal",        Constants, True);      -- of any case,
      check ("in_clause",            Constants, False);     -- but not of a representation clause,
      check ("union_Variant",        Constants, False);     -- a discriminant,
      check ("element",              Constants, False);     -- or an array,
      check ("only_one",             Constants, False);     -- nor of an expression function.

      check ("anything",             Structures,   True);
      check ("anything",             Enumerations, True);
   end Binding_Test;



   procedure Comment_Test
   --
   -- With '-comments' or '-doxygen', swig4ada writes the comments of a header in the specs,
   -- ahead of a declaration, and within an enumeration, after its '(' and between its literals,
   -- where one may have a ',', a ')' or the words of a declaration.
   --
   is
      use swig4ada_GUI.Declaration;

      Spec : constant String :=   "package m is"                                                          & LF
                                & "   --  Which way (up, or down)."                                       & LF
                                & "   --"                                                                 & LF
                                & "   type anonymous_enum_1 is (--  the least, as (it) was"               & LF
                                & "   LOW,"                                                               & LF
                                & "   --  the most); pragma Import (C, ghost, ""ghost"");"                & LF
                                & "   HIGH);"                                                             & LF
                                & "   --  GHOST : constant := 1;"                                         & LF
                                & "   --"                                                                 & LF
                                & "   Z_OK : constant := 0;"                                              & LF
                                & "   SEP : constant String := ""--"";   pragma Import (C, after, ""after"");" & LF
                                & "end m;"                                                                & LF;

      the_Binding : constant Binding := to_Binding ("", [Spec]);


      procedure check (Name : in String;   Kind     : in swig4ada_GUI.Declaration.Kind;
                                           Expected : in Boolean)
      is
      begin
         assert (is_Bound (the_Binding, Name, Kind) = Expected,   Name & " is" & (if Expected then " not" else "") & " bound ... failed !");
      end check;

   begin
      check ("LOW",   Constants, True);      -- The literals of an enumeration, with comments around them,
      check ("HIGH",  Constants, True);
      check ("Z_OK",  Constants, True);
      check ("GHOST", Constants, False);     -- but not the words of a comment,
      check ("ghost", Variables, False);
      check ("after", Variables, True);      -- of which a '--' within a string begins none.
   end Comment_Test;



   function Image (Unbounds : in Unbound_Vectors.Vector) return String
   is
      Result : unbounded_String;
   begin
      for Each of Unbounds
      loop
         append (Result,   to_String (Each.Header) & ":" & to_String (Each.Name) & ":" & Each.Line'Image
                         & " " & Each.Why'Image
                         & (if Each.Why = by_Message then Each.Message.Line'Image else "")
                         & (if Each.Why = by_Condition then " " & to_String (Each.Part) & (if Each.Opened = "" then "" else " " & to_String (Each.Opened))
                                                       else "")
                         & "/");
      end loop;

      return to_String (Result);
   end Image;



   procedure Unbound_Test
   --
   -- Of a header in C, what is not bound, and why.
   --
   is
      use swig4ada_GUI;

      Text      : constant String :=   "#define LIMIT 10"            & LF     --  1
                                     & "#ifndef NAME"                & LF     --  2
                                     & "#define NAME ""x"""          & LF     --  3
                                     & "int bound_f (void);"         & LF     --  4
                                     & "int ignored_f (void);"       & LF     --  5
                                     & "int warned_f (int a,"        & LF     --  6
                                     & "              int b);"       & LF     --  7
                                     & "int silent_f (void);"        & LF     --  8
                                     & "extern int count;"           & LF     --  9
                                     & "extern int watched;"         & LF     -- 10
                                     & "#define RENAMED 3"           & LF     -- 11
                                     & "int global_f (void);"        & LF     -- 12
                                     & "int other_f (void);"         & LF     -- 13
                                     & "int named_f (void);"         & LF     -- 14
                                     & "int hidden_f (void);"        & LF     -- 15
                                     & "extern int renamed_v;"       & LF     -- 16
                                     & "#ifdef MAYBE"                & LF     -- 17
                                     & "int maybe_f (void);"         & LF     -- 18
                                     & "#else"                       & LF     -- 19
                                     & "int other_side (void);"      & LF     -- 20
                                     & "#  ifdef IN"                 & LF     -- 21
                                     & "int within (void);"          & LF     -- 22
                                     & "#  endif"                    & LF     -- 23
                                     & "#endif"                      & LF     -- 24
                                     & "#ifdef MAYBE"                & LF     -- 25
                                     & "int told_f (void);"          & LF     -- 26
                                     & "#endif"                      & LF     -- 27
                                     & "   #ifdef MAYBE   "          & LF     -- 28
                                     & "int spaced_f (void);"        & LF     -- 29
                                     & "#endif"                      & LF;    -- 30

      the_Interface : constant String :=   "%module m"                   & LF
                                     & "%ignore ignored_f;"          & LF
                                     & "%warnfilter(861) watched;"   & LF
                                     & "%rename (renamed) RENAMED;"  & LF
                                     & "%rename (rv) renamed_v;"     & LF
                                     & "%feature(""x"") silent_f;"   & LF     -- Which leaves nothing out,
                                     & "%newobject named_f;"         & LF
                                     & "%ignore ::global_f;"         & LF     -- but one of the global scope does,
                                     & "%ignore ns::other_f;"        & LF     -- as does one with a scope which the header does not show.
                                     & "%include ""m.h"""            & LF;

      Messages  : constant told_Vectors.Vector := [(Line => 7,  Text => to_unbounded_String ("m.h:7: Warning 861: Unable to bind the function 'warned_f'.")),
                                                   (Line => 3,  Text => to_unbounded_String ("m.h:3: Warning 863: The value of 'NAME' could not be worked out.")),
                                                   (Line => 14, Text => to_unbounded_String ("m.h:14: Warning 864: Bound in part.")),
                                                   (Line => 26, Text => to_unbounded_String ("m.h:26: Warning 861: Unable to bind the function 'told_f'."))];

      Ahead     : Header.Known_Macros := (is_Whole => True, others => <>);     -- Of which MAYBE may be defined, so its parts may be seen.

      the_Binding : constant Binding := to_Binding ("  result = bound_f();",
                                                    ["package m is" & LF & "   LIMIT : constant := 10;" & LF & "   pragma import (C, count, ""count"");" & LF & "end m;"]);

   begin
      Ahead.Names.include ("MAYBE");

      declare
         Content : constant Declaration.Content := Declaration.Contents (Text, is_CPP => False, Ahead => Ahead);
      begin
         check (Image (Unbound_in ("m.h", Text, Content, Declaration.Uses (Text), Header.doubtful_Parts (Text, is_CPP => False, Ahead => Ahead),
                                   Messages, Directive.Names_in (the_Interface), Macro.Name_Maps.Empty_Map, the_Binding)),
                  "m.h:ignored_f: 5 BY_DIRECTIVE/m.h:warned_f: 6 BY_MESSAGE 7/m.h:silent_f: 8 UNTOLD/m.h:global_f: 12 BY_DIRECTIVE/"
                & "m.h:other_f: 13 BY_DIRECTIVE/m.h:named_f: 14 BY_MESSAGE 14/m.h:hidden_f: 15 UNTOLD/"
                & "m.h:maybe_f: 18 BY_CONDITION '#ifdef MAYBE' of line 17/"                                    -- Not that within a part which is not seen,
                & "m.h:other_side: 20 BY_CONDITION '#else' of line 19 '#ifdef MAYBE' of line 17/"
                & "m.h:told_f: 26 BY_MESSAGE 26/"                                                              -- and a message comes first.
                & "m.h:spaced_f: 29 BY_CONDITION '#ifdef MAYBE' of line 28/"                                   -- The directive less its blanks.
                & "m.h:watched: 10 BY_DIRECTIVE/m.h:renamed_v: 16 BY_DIRECTIVE/m.h:NAME: 3 BY_MESSAGE 3/");     -- At its '#define'.

         assert (checked_Count (Content) = 18,   "of" & checked_Count (Content)'Image & " checked ... failed !");
      end;
   end Unbound_Test;



   procedure CPP_Test
   --
   -- Of a header in C++, whose names have scopes, and of a declaration which a macro makes.
   --
   is
      use swig4ada_GUI;

      Text     : constant String :=   "namespace geo"                    & LF     --  1
                                    & "{"                                & LF     --  2
                                    & "   int make (int);"               & LF     --  3
                                    & "   int keep (int);"               & LF     --  4
                                    & "}"                                & LF     --  5
                                    & "#define DECLARE(name) int name ()" & LF    --  6
                                    & "DECLARE (made);"                  & LF;    --  7

      Content  : constant Declaration.Content  := Declaration.Contents (Text, is_CPP => True);
      the_Uses : constant Declaration.Use_Vector := Declaration.Uses (Text);
      Empty    : constant Binding := to_Binding ("", []);


      function Unbound_of (the_Interface : in String) return String
      is (Image (Unbound_in ("/usr/include/g.h", Text, Content, the_Uses, [1 .. 7 => (others => 0)], [], Directive.Names_in (the_Interface), Macro.Name_Maps.Empty_Map, Empty)));


      Renamings : Macro.Name_Maps.Map;     -- As where a macro renames the last part of a name.

      Renamed : constant Binding := to_Binding ("  result = geo::make_2(arg1);", []);


      function renamed_Unbound_of (the_Interface : in String) return String
      is (Image (Unbound_in ("g.h", Text, Content, the_Uses, [1 .. 7 => (others => 0)], [], Directive.Names_in (the_Interface), Renamings, Renamed)));

   begin
      check (Unbound_of ("%ignore make;"),               "/usr/include/g.h:geo::make: 3 BY_DIRECTIVE//usr/include/g.h:geo::keep: 4 UNTOLD/");     -- Of any scope,
      check (Unbound_of ("%ignore geo::make;"),          "/usr/include/g.h:geo::make: 3 BY_DIRECTIVE//usr/include/g.h:geo::keep: 4 UNTOLD/");
      check (Unbound_of ("%ignore other::make;"),        "/usr/include/g.h:geo::make: 3 UNTOLD//usr/include/g.h:geo::keep: 4 UNTOLD/");     -- not of another.
      check (Unbound_of ("%ignore x::geo::make;"),       "/usr/include/g.h:geo::make: 3 BY_DIRECTIVE//usr/include/g.h:geo::keep: 4 UNTOLD/");

      Renamings.insert ("make", "make_2");
      Renamings.insert ("keep", "keep_2");

      check (renamed_Unbound_of (""),                    "g.h:geo::keep: 4 UNTOLD/");               -- By the name which swig4ada sees,
      check (renamed_Unbound_of ("%ignore geo::keep;"),  "g.h:geo::keep: 4 UNTOLD/");               -- which a directive is to name,
      check (renamed_Unbound_of ("%ignore geo::keep_2;"), "g.h:geo::keep: 4 BY_DIRECTIVE/");        -- but the declared name is told.
   end CPP_Test;



   procedure Renamed_Test
   --
   -- Of the names which a macro renames, as ICU's 'u_errorName' is 'u_errorName_78'.
   --
   is
      use swig4ada_GUI;

      Text      : constant String :=   "#define LIMIT 10"       & LF     -- 1
                                     & "int u_get (int a);"     & LF     -- 2
                                     & "int u_put (int a);"     & LF     -- 3
                                     & "int u_gone (int a);"    & LF     -- 4
                                     & "extern int u_count;"    & LF     -- 5
                                     & "extern int u_other;"    & LF;    -- 6

      Content   : constant Declaration.Content := Declaration.Contents (Text, is_CPP => False);
      Renamings :          Macro.Name_Maps.Map;

      the_Binding : constant Binding := to_Binding ("  result = u_get_78(arg1);",
                                                    ["package m is" & LF & "   LIMIT : constant := 10;" & LF & "   pragma import (C, u_count_78, ""u_count_78"");" & LF & "end m;"]);
   begin
      Renamings.insert ("u_get",   "u_get_78");
      Renamings.insert ("u_put",   "u_put_78");
      Renamings.insert ("u_gone",  "u_gone_78");
      Renamings.insert ("u_count", "u_count_78");
      Renamings.insert ("u_other", "u_other_78");
      Renamings.insert ("LIMIT",   "MAX");     -- Which is not a constant's, as that is itself a macro.

      check (Image (Unbound_in ("m.h", Text, Content, Declaration.Uses (Text), [1 .. 6 => (others => 0)], [],
                                Directive.Names_in ("%ignore u_put_78;" & LF & "%ignore u_gone;" & LF & "%warnfilter(861) u_other_78;"),
                                Renamings, the_Binding)),
             "m.h:u_put: 3 BY_DIRECTIVE/m.h:u_gone: 4 UNTOLD/m.h:u_other: 6 BY_DIRECTIVE/");
   end Renamed_Test;



   procedure Report_Test
   is
      function "+" (Text : in String) return unbounded_String renames to_unbounded_String;

      Warned   : constant Told := (Line => 6, Text => +"/usr/include/m.h:6: Warning 861: Unable to bind the function 'warned_f'.");
      Unbounds : constant Unbound_Vectors.Vector := [(Header => +"m.h",              Name => +"ignored_f", Line => 4, Why => by_Directive, others  => <>),
                                                     (Header => +"/usr/include/m.h", Name => +"warned_f",  Line => 5, Why => by_Message,   Message => Warned, others => <>),
                                                     (Header => +"m.h",              Name => +"silent_f",  Line => 7, Why => Untold,       others  => <>),
                                                     (Header => +"m.h",              Name => +"NAME",      Line => 2, Why => by_Message,
                                                      Message => (Line => 2, Text => +"m.h:2: Some other kind: of message."), others => <>),
                                                     (Header => +"m.h",              Name => +"err",       Line => 3, Why => by_Message,
                                                      Message => (Line => 3, Text => +"m.h:3: Error: Syntax error."), others => <>),
                                                     (Header => +"z.h",              Name => +"gz64",      Line => 9, Why => by_Condition,
                                                      Part   => +"'#ifdef Z_LARGE64' of line 8",                  others => <>),
                                                     (Header => +"z.h",              Name => +"other",     Line => 7, Why => by_Condition,
                                                      Part   => +"'#else' of line 6",   Opened => +"'#if A' of line 4", others => <>)];
   begin
      check (Report (Unbounds, Checked => 20),
               "/usr/include/m.h:5: warned_f is not bound, as the run's Warning 861 at line 6 tells." & LF
             & "m.h:7: silent_f is not bound, though nothing tells why." & LF
             & "m.h:2: NAME is not bound, as the run's message tells." & LF
             & "m.h:3: err is not bound, as the run's Error tells." & LF
             & "z.h:9: gz64 is not bound: it is within a part which swig4ada may not see, that of '#ifdef Z_LARGE64' of line 8." & LF
             & "z.h:7: other is not bound: it is within a part which swig4ada may not see, that of '#else' of line 6, after '#if A' of line 4." & LF
             & "The binding lacks 7 of the 20 functions, variables and constants which the headers that the file binds declare: "
             & "1 which its directives leave out, 3 whose declarations a message of the run is about, 2 within parts which swig4ada may not see, "
             & "and 1 of which nothing tells." & LF);

      check (Report (Unbounds, Checked => 20, Most => 2),
               "/usr/include/m.h:5: warned_f is not bound, as the run's Warning 861 at line 6 tells." & LF
             & "m.h:7: silent_f is not bound, though nothing tells why." & LF
             & "The binding lacks 7 of the 20 functions, variables and constants which the headers that the file binds declare: "
             & "1 which its directives leave out, 3 whose declarations a message of the run is about, 2 within parts which swig4ada may not see, "
             & "and 1 of which nothing tells. The first 2 of those which no directive leaves out are listed." & LF);

      check (Report (Unbounds, Checked => 20, Most => 6),     -- All of them.
               "/usr/include/m.h:5: warned_f is not bound, as the run's Warning 861 at line 6 tells." & LF
             & "m.h:7: silent_f is not bound, though nothing tells why." & LF
             & "m.h:2: NAME is not bound, as the run's message tells." & LF
             & "m.h:3: err is not bound, as the run's Error tells." & LF
             & "z.h:9: gz64 is not bound: it is within a part which swig4ada may not see, that of '#ifdef Z_LARGE64' of line 8." & LF
             & "z.h:7: other is not bound: it is within a part which swig4ada may not see, that of '#else' of line 6, after '#if A' of line 4." & LF
             & "The binding lacks 7 of the 20 functions, variables and constants which the headers that the file binds declare: "
             & "1 which its directives leave out, 3 whose declarations a message of the run is about, 2 within parts which swig4ada may not see, "
             & "and 1 of which nothing tells." & LF);

      check (Report ([Unbounds (1)], Checked => 9),
             "The binding lacks 1 of the 9 functions, variables and constants which the headers that the file binds declare: 1 which its directives leave out." & LF);

      check (Report ([Unbounds (3), Unbounds (1), Unbounds (2), Unbounds (6)], Checked => 9),
               "m.h:7: silent_f is not bound, though nothing tells why." & LF
             & "/usr/include/m.h:5: warned_f is not bound, as the run's Warning 861 at line 6 tells." & LF
             & "z.h:9: gz64 is not bound: it is within a part which swig4ada may not see, that of '#ifdef Z_LARGE64' of line 8." & LF
             & "The binding lacks 4 of the 9 functions, variables and constants which the headers that the file binds declare: "
             & "1 which its directives leave out, 1 whose declaration a message of the run is about, 1 within a part which swig4ada may not see, "
             & "and 1 of which nothing tells." & LF);

      check (Report ([], Checked => 9), "");

      check (Note (Unbounds, Checked => 20), "The binding lacks 7 of the 20 functions, variables and constants which its headers declare.");
      check (Note ([],       Checked => 20), "The binding has all the 20 functions, variables and constants which its headers declare.");
      check (Note ([],       Checked => 0),  "");

      check (unbound_Name ("m.h:7: silent_f is not bound, though nothing tells why."),                                        "silent_f");
      check (unbound_Name ("z.h:9: gz64 is not bound: it is within a part which swig4ada may not see, that of ..."),          "gz64");
      check (unbound_Name ("/usr/include/g.h:3: geo::make is not bound, as the run's Warning 861 tells."),                    "geo::make");
      check (unbound_Name ("m.h:7: two words is not bound, though ..."),                                                      "");
      check (unbound_Name ("silent_f is not bound, though ..."),                                                              "");
      check (unbound_Name ("m.h:7: Warning 861: Unable to bind the function 'silent_f'."),                                    "");
   end Report_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Coverage Tests");

      Framework.add_test_Routine (T, Binding_Test'Access, "Binding Test");
      Framework.add_test_Routine (T, Comment_Test'Access, "Comment Test");
      Framework.add_test_Routine (T, Unbound_Test'Access, "Unbound Test");
      Framework.add_test_Routine (T, CPP_Test    'Access, "C++ Test");
      Framework.add_test_Routine (T, Renamed_Test'Access, "Renamed Test");
      Framework.add_test_Routine (T, Report_Test 'Access, "Report Test");
   end initialize;


end swig4ada_GUI_Tests.Coverage;
