with
     swig4ada_GUI.Message,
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



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Message Tests");

      Framework.add_test_Routine (T, Place_Test       'Access, "Place Test");
      Framework.add_test_Routine (T, first_Place_Test 'Access, "first Place Test");
      Framework.add_test_Routine (T, column_Place_Test'Access, "column Place Test");
      Framework.add_test_Routine (T, no_Place_Test    'Access, "no Place Test");
      Framework.add_test_Routine (T, Progress_Test    'Access, "Progress Test");
   end initialize;


end swig4ada_GUI_Tests.Message;
