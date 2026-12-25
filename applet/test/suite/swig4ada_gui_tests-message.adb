with
     swig4ada_GUI.Message,
     ada.Characters.latin_1,
     ada.Strings.unbounded;


package body swig4ada_GUI_Tests.Message
is
   use
        Ahven,
        swig4ada_GUI.Message,
        ada.Strings.unbounded;


   procedure check (Text : in String;   Filename : in String;
                                        Line     : in Natural;
                                        Length   : in Natural)
   is
      the_Place : constant Place := Place_of (Text);
   begin
      assert (the_Place.Filename = Filename,   "'" & Text & "' has file '" & to_String (the_Place.Filename) & "' ... failed !");
      assert (the_Place.Line     = Line,       "'" & Text & "' has line"   & the_Place.Line'Image           & " ... failed !");
      assert (the_Place.Length   = Length,     "'" & Text & "' has length" & the_Place.Length'Image         & " ... failed !");
   end check;



   procedure Place_Test
   --
   -- The messages are as swig4ada gives them.
   --
   is
   begin
      check ("m.i:4: Error: Syntax error in input(1).",                   "m.i",           Line => 4,  Length => 5);
      check ("../in c/h.h:12: Error: Syntax error in input(3).",          "../in c/h.h",   Line => 12, Length => 14);
      check ("/a/w.i:7: Error: Unterminated %{ ... %} block",             "/a/w.i",        Line => 7,  Length => 8);
      check ("m.i:3: Warning 302: Redefinition of identifier 'f',",       "m.i",           Line => 3,  Length => 5);
      check ("m.i:EOF: Error: Missing '}'.",                              "m.i",           Line => 0,  Length => 7);
   end Place_Test;



   procedure first_Place_Test
   is
   begin
      check ("m.i:3: Warning 509: shadowed by h.h:9: f (int)",   "m.i",     Line => 3,   Length => 5);
      check ("a:b.i:3: Error: A colon in the name.",             "a:b.i",   Line => 3,   Length => 7);
   end first_Place_Test;



   procedure column_Place_Test
   --
   -- The messages are as gcc and GNAT give them, which Compile shows.
   --
   is
   begin
      check ("w_wrap.cxx:1234:45: error: 'x' was not declared",   "w_wrap.cxx",         Line => 1234,   Length => 18);
      check ("foo-bar.ads:12:05: error: ""Bar"" not declared",      "foo-bar.ads",        Line => 12,     Length => 17);
      check ("/usr/include/h.h:9:6: note: declared here",          "/usr/include/h.h",   Line => 9,      Length => 20);
      check ("a:b.i:3:7: A colon in the name.",                     "a:b.i",              Line => 3,      Length => 9);
   end column_Place_Test;



   procedure no_Place_Test
   is
      procedure check_None (Text : in String)
      is
      begin
         check (Text, Filename => "", Line => 0, Length => 0);
      end check_None;

   begin
      check_None ("");
      check_None ("Parsing C headers.");
      check_None ("Processing module: 'foo'");
      check_None ("Unable to find file 'nofile.i'.");
      check_None (":3: Error: No name.");
      check_None ("m.i:12");
      check_None ("m.i:99999999999999999999: Error: More than any Integer.");
   end no_Place_Test;



   procedure Progress_Test
   --
   -- The lines are as swig4ada gives them.
   --
   is
      procedure check (Text : in String;   Expected : in Boolean)
      is
      begin
         assert (is_Progress (Text) = Expected,   "'" & Text & "' is progress: " & Boolean'Image (not Expected) & " ... failed !");
      end check;

   begin
      check ("",                                        True);
      check ("   ",                                     True);
      check ("Parsing C headers.",                      True);
      check ("Processing module: 'json_c'",             True);
      check ("Binding function: 'new_Value'",           True);
      check ("Pruning out unknown C types.",            True);
      check ("Pruning out C variables.",                True);
      check ("Pruning out C functions.",                True);
      check ("Transforming the main module.",           True);
      check ("Creating source for the main module.",    True);
      check ("Creating package 'json_c.Value'",         True);
      check ("Creating package body 'json_c.Value'",    True);     -- Of '-thicken'.
      check ("Ada binding generated.",                  True);

      check ("json.i:27: Error: Unable to find 'json/version.h'",                   False);
      check ("/usr/include/json/value.h:230: Warning 314: null is a ada keyword",   False);
      check ("m.i:3: Warning 861: Binding function: 'f'",                           False);
      check ("Unable to find file 'missing.i'.",                                    False);     -- Errors with no place.
      check ("swig error : Unrecognized option -nosuchoption",                      False);
      check ("Unable to write package file: 'a.ads'",                               False);
      check ("      ""Meant for C++17"". Use the -cpperraswarn option to continue.",  False);     -- The second line of an error.
      check ("Unable to remember the options: No such folder.",                     False);     -- Of the window itself.
      check ("Ada binding generated. And more.",                                    False);
   end Progress_Test;



   procedure Key_Test
   is
      procedure check (Text : in String;   Expected : in String)
      is
      begin
         assert (Key_of (Text) = Expected,   "'" & Text & "' has key '" & Key_of (Text) & "' ... failed !");
      end check;

   begin
      check ("m.i:3: Warning 861: Unable to bind the function 'f'.",   "m.i: Warning 861: Unable to bind the function 'f'.");
      check ("../h.h:12: Warning 862: Its layout may not match.",      "../h.h: Warning 862: Its layout may not match.");
      check ("m.i:EOF: Error: Missing '}'.",                           "m.i: Error: Missing '}'.");
      check ("w_wrap.cxx:1234:45: error: 'x' was not declared",        "w_wrap.cxx: error: 'x' was not declared");     -- A compiler's column.
      check ("Unable to find file 'missing.i'.",                       "Unable to find file 'missing.i'.");            -- No place.
      check ("",                                                       "");
   end Key_Test;



   LF : constant String := [1 => ada.Characters.latin_1.LF];

   Before : constant String :=   "Processing module: 'm'"                                                  & LF
                               & "h.h:5: Warning 861: Unable to bind the type 'kind_t', which is not known." & LF
                               & "h.h:5: Warning 861: Unable to bind the function 'use_kind'."               & LF
                               & "m.i:3: Warning 864: Bound in part."                                       & LF
                               & "m.i:4: Warning 864: Bound in part."                                       & LF
                               & "h.h:9: Warning 861: Unable to bind the function 'f'."                      & LF
                               & "Ada binding generated."                                                   & LF;

   After  : constant String :=   "Processing module: 'm'"                                                  & LF     -- 1
                               & "m.i:5: Warning 864: Bound in part."                                       & LF     -- 2, moved by an edit.
                               & "h.h:5: Warning 861: Unable to bind the function 'use_kind'."               & LF     -- 3
                               & "Binding function: 'g'"                                                   & LF     -- 4
                               & ""                                                                        & LF     -- 5
                               & "m.i:9: Warning 864: Bound in part."                                       & LF     -- 6
                               & "m.i:12: Warning 864: Bound in part."                                      & LF     -- 7, one more than before.
                               & "h.h:20: Warning 862: Its layout may not match."                            & LF     -- 8
                               & "Ada binding generated.";                                                          -- No line end, as the last of a run may have none.


   procedure compared_Test
   is
      use type line_Vectors.Vector;

      the_Comparison : constant Comparison := compared (After, Tally_of (Before));
   begin
      assert (the_Comparison.is_Compared,               "Not compared ... failed !");
      assert (the_Comparison.Count = 5,                 "Count is" & the_Comparison.Count'Image & " ... failed !");
      assert (the_Comparison.Gone  = 2,                 "Gone is"  & the_Comparison.Gone 'Image & " ... failed !");
      assert (the_Comparison.Fresh = [7, 8],            "Fresh is not [7, 8] ... failed !");

      assert (Note (the_Comparison) = "5 warnings: 2 of the run before are gone, and 2 are new, in bold",
              "Note is '" & Note (the_Comparison) & "' ... failed !");
   end compared_Test;



   procedure first_compared_Test
   --
   -- With no run before, none is new nor gone.
   --
   is
      the_Comparison : constant Comparison := compared (After, no_Tally);
      Last           : constant Comparison := compared ("m.i:3: Warning 864: Bound in part.", no_Tally);     -- A last line with no line end.
   begin
      assert (Last.Count = 1,                           "Last count is" & Last.Count'Image & " ... failed !");

      assert (not the_Comparison.is_Compared,           "Compared ... failed !");
      assert (the_Comparison.Count = 5,                 "Count is" & the_Comparison.Count'Image & " ... failed !");
      assert (the_Comparison.Gone  = 0,                 "Gone is"  & the_Comparison.Gone 'Image & " ... failed !");
      assert (the_Comparison.Fresh.is_Empty,            "Some are fresh ... failed !");
      assert (Note (the_Comparison) = "5 warnings",     "Note is '" & Note (the_Comparison) & "' ... failed !");
   end first_compared_Test;



   procedure same_compared_Test
   is
      Same : constant Comparison := compared (Before, Tally_of (Before));
      None : constant Comparison := compared ("Ada binding generated.", Tally_of (Before));
   begin
      assert (Note (Same) = "5 warnings, the same as the run before",         "Note is '" & Note (Same) & "' ... failed !");
      assert (Note (None) = "no warnings: the 5 of the run before are gone",  "Note is '" & Note (None) & "' ... failed !");
      assert (None.Count = 0 and None.Gone = 5 and None.Fresh.is_Empty,      "None has some ... failed !");
   end same_compared_Test;



   procedure Image_Test
   --
   -- A Tally is the same once kept, and one of no warnings is known.
   --
   is
      the_Tally : constant Tally := Tally_of (Before);
      None      : constant Tally := Tally_of ("Ada binding generated.");
   begin
      assert (to_Tally (Image (the_Tally)) = the_Tally,   "the tally is not that of its image ... failed !");
      assert (to_Tally (Image (None))      = None,        "no warnings are not those of their image ... failed !");
      assert (to_Tally ("")               /= no_Tally,    "no warnings are taken for no run ... failed !");
   end Image_Test;



   procedure Note_Test
   --
   -- Of one, and of none.
   --
   is
      procedure check (the_Comparison : in Comparison;   Expected : in String)
      is
      begin
         assert (Note (the_Comparison) = Expected,   "Note is '" & Note (the_Comparison) & "' ... failed !");
      end check;

   begin
      check ((True,  1, 1, [3]),     "1 warning: 1 of the run before is gone, and 1 is new, in bold");
      check ((True,  0, 1, []),      "no warnings: the one of the run before is gone");
      check ((True,  2, 0, [2]),     "2 warnings: 1 is new, in bold");
      check ((True,  2, 3, []),      "2 warnings: 3 of the run before are gone");
      check ((True,  0, 0, []),      "no warnings, the same as the run before");
      check ((False, 0, 0, []),      "no warnings");
      check ((False, 1, 0, []),      "1 warning");
   end Note_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Message Tests");

      Framework.add_test_Routine (T, Place_Test         'Access, "Place Test");
      Framework.add_test_Routine (T, first_Place_Test   'Access, "first Place Test");
      Framework.add_test_Routine (T, column_Place_Test  'Access, "column Place Test");
      Framework.add_test_Routine (T, no_Place_Test      'Access, "no Place Test");
      Framework.add_test_Routine (T, Progress_Test      'Access, "Progress Test");
      Framework.add_test_Routine (T, Key_Test           'Access, "Key Test");
      Framework.add_test_Routine (T, compared_Test      'Access, "compared Test");
      Framework.add_test_Routine (T, first_compared_Test'Access, "first compared Test");
      Framework.add_test_Routine (T, same_compared_Test 'Access, "same compared Test");
      Framework.add_test_Routine (T, Note_Test          'Access, "Note Test");
      Framework.add_test_Routine (T, Image_Test         'Access, "Image Test");
   end initialize;


end swig4ada_GUI_Tests.Message;
